#!/usr/bin/env python3
"""Build Rise of Gun 6.5.2 (UE 4.27) packages from the local Steam installation."""

import argparse
import hashlib
import os
import shutil
import struct
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

import instant

ROOT = Path(__file__).resolve().parent
GAME = Path.home() / ".local/share/Steam/steamapps/common/RiseOfGun"
BP = Path("RiseOfGun/Content/Blueprints")
PATCH = "pakchunk0-WindowsNoEditor_0_P.pak"
SOURCE_SHA = "630439d2732b1f9011e7ee025327ca87069923cd55de1f3be83190af7d3f22ec"
PACKS = {
    "instant": instant.ASSETS,
    "economy": ["CH_Hero", "Manager/Manager_Difficulty"],
    "status": ["Component/StatHumen"],
    "water": ["InteractItem/WaterCooler"],
    "production": [
        "InteractItem/Craft/TableCraft",
        "InteractItem/CreatorAmmo/StanokAmmo",
        "InteractItem/CrafBP/Craf_Bp",
    ],
}
# Apply minimum balances when loading a save. Keep higher balances.
MONEY, SCRAP, CANDY = 999999, 9999, 999


def check(ok, message):
    if not ok:
        raise ValueError(message)


def replace(data, offset, old, new):
    check(data[offset : offset + len(old)] == old, f"Unexpected data at {offset:#x}")
    data[offset : offset + len(old)] = new


def integer(n):
    return struct.pack("<i", n)


def field(name, owner, number=0):
    # FFieldPath with one FName and a package index.
    return struct.pack("<iiii", 1, name, number, owner)


def instance(name, owner):
    return b"\x01" + field(name, owner)


def extend_export(header, data, position, addition):
    """Grow one UE 4.27 export. Offsets in the table include the header."""
    count, table = struct.unpack_from("<ii", header, 57)
    delta = len(addition)
    found = 0
    for index in range(count):
        pos = table + 104 * index + 28
        size, offset = struct.unpack_from("<qq", header, pos)
        start = offset - len(header)
        if start <= position < start + size:
            struct.pack_into("<q", header, pos, size + delta)
            found += 1
        elif start > position:
            struct.pack_into("<q", header, pos + 8, offset + delta)
    check(found == 1, "Unexpected export bounds")
    bulk = len(header) + len(data) - 4
    replace(header, 169, struct.pack("<q", bulk), struct.pack("<q", bulk + delta))
    data[position:position] = addition


def hero(header, data):
    # In CE_MinusMany / CE_MinusCandy / CE_MinusScrap use the previous balance
    # on the RHS. Leave inventory, animations and quest calls in place.
    for pos, name, suffix in [
        (0x246F0, 1582, 0),
        (0x287A1, 602, 2),
        (0x29A5C, 1811, 4),
    ]:
        var = instance(name, 221)
        replace(data, pos, var + b"\x00" + field(582, 5, suffix), var + var)

    # Scrap originally has no serialized default (zero). Add an IntProperty
    # before 'None'. Starting money is also set by Manager_Difficulty.
    replace(data, 0x3F501, integer(600), integer(MONEY))
    replace(data, 0x3F91C, integer(10), integer(CANDY))
    tag = struct.pack("<iiiiiiBi", 1811, 0, 1319, 0, 4, 0, 0, SCRAP)
    check(
        data[261990:261998] == integer(1637) + integer(0),
        "Unexpected class default object",
    )
    extend_export(header, data, 261990, tag)

    # Redirect the jump just after ActorLoaded's three balance assignments.
    # Keep all existing entry points intact. Serialized FFieldPath and object
    # indexes become 8-byte pointers in the VM, so sizes differ on disk.
    size_pos = 0x11DF5
    memory, disk = 90057, 127581
    end = size_pos + 8 + disk - 1
    check(data[end] == 0x53, "Unexpected end of script")
    start = memory - 1
    extra = bytearray()
    for step, (name, floor) in enumerate([(1582, MONEY), (1811, SCRAP), (602, CANDY)]):
        value = b"\x1d" + integer(floor)
        current = instance(name, 221)
        # JumpIfNot Greater_IntInt(floor, current), then Let current = floor.
        # The conditional takes 29 VM bytes and the assignment takes 23.
        extra += b"\x07" + integer(start + (step + 1) * 52)
        extra += b"\x68" + integer(-398) + value + current + b"\x16"
        extra += b"\x0f" + field(name, 221) + current + value
    resume = b"\x06" + integer(0x34B2)
    extra += resume
    replace(data, 0x26803, resume, b"\x06" + integer(start))
    replace(
        data,
        size_pos,
        struct.pack("<ii", memory, disk),
        struct.pack("<ii", memory + 3 * 52 + 5, disk + len(extra)),
    )
    extend_export(header, data, end, extra)


def stats(data):
    # Restore each stat from the saved maximum and use its current maximum
    # in all four drain paths (time, actions). Retain the perk calculations.
    for offset, old, new in [(0x1827, 188, 191), (0x188D, 187, 190)]:
        replace(data, offset, instance(old, 26), instance(new, 26))
    for pos, stat, maximum, number in [
        (0xDC6, 128, 163, 5),
        (0xECB, 105, 162, 6),
        (0x160D, 105, 162, 0),
        (0x16DE, 128, 163, 2),
    ]:
        var = instance(stat, 26)
        replace(
            data, pos, var + b"\x00" + field(39, 6, number), var + instance(maximum, 26)
        )


def patch_asset(path, timing=False):
    header, data = (
        bytearray(path.with_suffix(".uasset").read_bytes()),
        bytearray(path.with_suffix(".uexp").read_bytes()),
    )
    if path.name == "CH_Hero":
        hero(header, data)
    elif path.name == "Manager_Difficulty":
        for pos, original in [(0x44F, 200), (0x476, 350), (0x49D, 500), (0x4C4, 600)]:
            replace(data, pos, b"\x1d" + integer(original), b"\x1d" + integer(MONEY))
    elif path.name == "StatHumen":
        stats(data)
    elif not timing or path.name in ("TableCraft", "StanokAmmo", "Craf_Bp"):
        # Both the parts delay and its perk percentage use the same base.
        changes = {
            "TableCraft": [(0x2D2C, 3, 0.3), (0x2E18, 3, 0.3)],
            "StanokAmmo": [(0xEF7C, 5, 0.5)],  # WorkCraft
            "Craf_Bp": [(0x23B5, 3, 0.3)],  # Delay following lid close
            "WaterCooler": [(0x10C3, 0.1, 0)],  # water used per drink
        }
        for pos, old, new in changes[path.name]:
            replace(data, pos, struct.pack("<f", old), struct.pack("<f", new))
    if timing:
        instant.patch(path, header, data, extend_export)
    path.with_suffix(".uasset").write_bytes(header)
    path.with_suffix(".uexp").write_bytes(data)


def copy_input(paks, target):
    """repak 0.2.3 cannot list UE's deleted entries. Normalize only a temp copy."""
    raw = bytearray((paks / PATCH).read_bytes())
    check(hashlib.sha256(raw).hexdigest() == SOURCE_SHA, "Unsupported game patch")
    index, size = struct.unpack_from("<QQ", raw, len(raw) - 196)
    directory = index + 4 + struct.unpack_from("<I", raw, index)[0] + 12 + 40
    offset, length = struct.unpack_from("<QQ", raw, directory + 4)
    pos = offset

    def read_int():
        nonlocal pos
        pos += 4
        return struct.unpack_from("<i", raw, pos - 4)[0]

    def read_string():
        nonlocal pos
        n = read_int()
        start = pos
        pos += n if n >= 0 else -2 * n
        return raw[start:pos].decode("utf8" if n >= 0 else "utf-16-le").rstrip("\0")

    for _ in range(read_int()):
        folder = read_string()
        for _ in range(read_int()):
            name = read_string()
            if read_int() == -(2**31):
                check(
                    not any(
                        folder + name == str(BP / (x + ext))
                        for group in PACKS.values()
                        for x in group
                        for ext in (".uasset", ".uexp")
                    ),
                    "The asset has been removed",
                )
                raw[pos - 4 : pos] = integer(0)
    check(pos == offset + length, "Unexpected index layout")
    raw[directory + 20 : directory + 40] = hashlib.sha1(raw[offset:pos]).digest()
    raw[-180:-160] = hashlib.sha1(raw[index : index + size]).digest()
    target.write_bytes(raw)


def build(game, repak, dest):
    # repak emits entries in worker order. Keep builds repeatable.
    env = dict(os.environ, RAYON_NUM_THREADS="1")
    with TemporaryDirectory(dir=ROOT) as tmp:
        temp = Path(tmp)
        source = temp / "source.pak"
        copy_input(game / "RiseOfGun/Content/Paks", source)
        for group, assets in PACKS.items():
            folder = temp / group
            filters = [
                v
                for name in assets
                for ext in (".uasset", ".uexp")
                for v in ("-i", str(BP / (name + ext)))
            ]
            subprocess.run(
                [repak, "unpack", source, "-o", folder, *filters], check=True, env=env
            )
            for name in assets:
                patch_asset(folder / BP / name, timing=group == "instant")
            priority = 100 if group == "instant" else 99
            package = temp / f"ROG_{group}_{priority}_P.pak"
            subprocess.run(
                [repak, "pack", "--version", "V11", folder, package],
                check=True,
                env=env,
            )
            verify = temp / ("verify-" + group)
            subprocess.run(
                [repak, "unpack", package, "-o", verify], check=True, env=env
            )
            for asset in folder.rglob("*.*"):
                check(
                    asset.read_bytes()
                    == (verify / asset.relative_to(folder)).read_bytes(),
                    "Package verification failed",
                )
        dest.mkdir(exist_ok=True, parents=True)
        for package in temp.glob("ROG_*.pak"):
            shutil.copyfile(package, dest / package.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=GAME)
    parser.add_argument("--repak", default="repak")
    parser.add_argument("--output", type=Path, default=ROOT / "dist")
    args = parser.parse_args()
    build(args.game, args.repak, args.output)
