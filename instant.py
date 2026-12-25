"""Optional UE 4.27 timing controls for Workshop on Rise of Gun 6.5.2."""

import struct

# Exclude UI refreshes, tutorial delays, worker navigation and save callbacks.
# Each entry points to a complete latent call in the original game build.
DELAYS = {
    "InteractItem/Craft/TableCraft": (
        0x2E2E,
        0x2E84,
        0x2FF3,
        0x43DF,
        0x4433,
        0x4775,
        0x48AF,
        0x4B74,
    ),
    "InteractItem/CreatorAmmo/StanokAmmo": (0x38B8, 0x3AFE, 0x4669, 0x4741, 0x82FC),
    "InteractItem/CrafBP/Craf_Bp": (0x23AE, 0x2705, 0x3683),
    "InteractItem/Drobilka/Drobilka": (0x16EC,),
}
HOLD = {
    "InteractItem/BIldItem/GrowBuild/BaseGrowBuild": 0x1891,
    "InteractItem/BIldItem/CrashBilds/BP_Musor": 0x170A,
    "InteractItem/BaseWerstack": 0x229D,
    "InteractItem/WaterGeneration/WaterCollector": 0x201A,
    "InteractItem/Tir/BaseTir": 0xE98,
    "InteractItem/Shelf/BaseShelf": 0x23AA,
    "InteractItem/BaseStorege/BaseStorage": 0x1C8D,
    "InteractItem/Bead_L1": 0x1A3B,
    "InteractItem/Box/BaseBox": 0x44AA,
}
ASSETS = [*DELAYS, *HOLD]
# Numbered FNames reuse the package's existing name table. Neither field has
# CPF_SaveGame. Access from Lua as BoolProperty_652 or FloatProperty_652.
NUMBER = 653


def require(yes, text):
    if not yes:
        raise ValueError(text)


def integer(n):
    return struct.pack("<i", n)


def read_package(header):
    count, pos = struct.unpack_from("<ii", header, 41)
    names = []
    for _ in range(count):
        size = struct.unpack_from("<i", header, pos)[0]
        pos += 4
        end = pos + (size if size >= 0 else -2 * size)
        names.append(
            header[pos:end].decode("utf8" if size >= 0 else "utf-16le").rstrip("\0")
        )
        pos = end + 4
    count, pos = struct.unpack_from("<ii", header, 57)
    exports = {}
    for index in range(1, count + 1):
        name = struct.unpack_from("<i", header, pos + 16)[0]
        size, offset = struct.unpack_from("<qq", header, pos + 28)
        start = offset - len(header)
        exports[names[name]] = (index, start, start + size)
        pos += 104
    return names, exports


def script_size_pos(data, start, end, first):
    # The two serialized script lengths precede the script. Keep every original
    # entry point and latent continuation address unchanged.
    stop = end - 12
    require(data[stop - 1] == 0x53, "Unexpected end of script")
    matches = [
        pos
        for pos in range(start, first - 7)
        if struct.unpack_from("<i", data, pos + 4)[0] == stop - pos - 8
    ]
    require(len(matches) == 1, "Unexpected script size")
    return matches[0]


def delay_program(header, data, start, end, offsets, flag, extend):
    size_pos = script_size_pos(data, start, end, offsets[0])
    stop = end - 12
    mem, disk = struct.unpack_from("<ii", data, size_pos)
    extra = bytearray()
    cursor = mem - 1
    for offset in reversed(offsets):
        require(
            data[offset] == 0x68 and data[offset + 5] == 0x17, "Unexpected Delay call"
        )
        kind = data[offset + 6]
        require(kind in (0x00, 0x1E), "Unexpected Delay arguments")
        variable = kind == 0x00
        size = 55 if variable else 43
        original = data[offset : offset + size]
        require(
            original[-4:] == b"\x17\x30\x16\x4d" and original[-32] == 0x2F,
            "Unexpected LatentInfo",
        )
        # VM references use 8-byte pointers and a 12-byte FScriptName.
        # A serialized 17-byte local variable becomes 9 VM bytes.
        width = 59 if variable else 55
        replacement = b"\x06" + integer(cursor) + b"\x0b" * (width - 5)
        data[offset : offset + size] = replacement[:size]
        extend(header, data, offset + size, replacement[size:])
        # JumpIfNot -> original. Both paths end in PopExecutionFlow. Keep a
        # one-tick latent boundary so loops cannot run inside the current frame.
        extra += b"\x07" + integer(cursor + 14 + 55) + flag
        extra += original[:6] + b"\x1e" + struct.pack("<f", 0.001) + original[-32:]
        extra += original
        cursor += 14 + 55 + width
        disk += width - size
        stop += width - size
    struct.pack_into("<ii", data, size_pos, cursor + 1, disk + len(extra))
    extend(header, data, stop - 1, extra)


def patch(path, header, data, extend):
    names, exports = read_package(header)
    name = path.name
    key = next(k for k in ASSETS if k.endswith("/" + name))
    owner, start, end = exports[name + "_C"]
    frame = struct.pack(
        "<iiii", names.index("StructProperty"), 0, names.index("UberGraphFrame"), 0
    )
    pos = data.index(frame, start, end)
    count = struct.unpack_from("<i", data, pos - 4)[0]
    require(0 < count < 512, "Unexpected property count")
    is_hold = key in HOLD
    prop = names.index("FloatProperty" if is_hold else "BoolProperty")
    none = names.index("None")
    field = struct.pack("<iiii", 1, prop, NUMBER, owner)
    # FProperty with no replication or SaveGame flag. No player stat is reused.
    info = struct.pack(
        "<iiiiiiiQHiiB",
        prop,
        0,
        prop,
        NUMBER,
        0x200001,
        1,
        4 if is_hold else 1,
        0x10005,
        0,
        none,
        0,
        0,
    )
    if is_hold:
        # K2_SetTimerDelegate(..., 0.5, false, 0, 0). Encode one zero as
        # EX_IntZero to preserve the VM width when adding the field lookup.
        timer = HOLD[key] + 22
        old = (
            b"\x1e"
            + struct.pack("<f", 0.5)
            + b"\x28"
            + (b"\x1e" + bytes(4)) * 2
            + b"\x16"
        )
        require(data[timer : timer + len(old)] == old, "Unexpected hold timer")
        new = b"\x01" + field + b"\x28\x25\x1e" + bytes(4) + b"\x16"
        _, _, cdo = exports["Default__" + name + "_C"]
        require(
            data[cdo - 8 : cdo] == integer(none) + bytes(4),
            "Unexpected class default object",
        )
        tag = struct.pack("<iiiiiiBf", prop, NUMBER, prop, 0, 4, 0, 0, 0.5)
        extend(header, data, cdo - 8, tag)
    else:
        info += bytes([1, 0, 1, 255, 1, 1])
    struct.pack_into("<i", data, pos - 4, count + 1)
    extend(header, data, pos, info)
    _, begin, finish = exports["ExecuteUbergraph_" + name]
    require(finish < start, "Unexpected export order")
    if is_hold:
        # Update on-disk script length and export size only.
        stop = finish - 12
        pos = script_size_pos(data, begin, finish, timer)
        struct.pack_into("<i", data, pos + 4, stop - pos - 8 + len(new) - len(old))
        data[timer : timer + len(old)] = new[: len(old)]
        extend(header, data, timer + len(old), new[len(old) :])
    else:
        delay_program(header, data, begin, finish, DELAYS[key], b"\x01" + field, extend)
