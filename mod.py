#!/usr/bin/env python3
"""Manage Rise of Gun mods for Steam and Proton."""

import argparse
import hashlib
import json
import os
import subprocess
import sys
from datetime import datetime
from pathlib import Path
from tempfile import NamedTemporaryFile
from zipfile import ZIP_DEFLATED, ZipFile

import menu_setup
from build import GAME, PATCH, ROOT, SOURCE_SHA

SAVED = (
    GAME.parents[1]
    / "compatdata/2319640/pfx/drive_c/users/steamuser"
    / "AppData/Local/RiseOfGun/Saved"
)
DIST = ROOT / "dist"
ARCHIVES = ROOT / "backups"
BASE = "pakchunk0-WindowsNoEditor.pak"
BASE_SHA = "ddee6087fa31d2123d0dc72870958953ad3f619971a132840ff7733c316710e1"
PACKAGES = {
    "economy": (
        "ROG_economy_99_P.pak",
        "ecf62621f32301f1b442b6d9b6ca1c39b8cd0e0a5f0f1d03f9de5c57660a0255",
    ),
    "energy": (
        "ROG_status_99_P.pak",
        "b128eefc9a04e482670882903ad134a7725319310b55ef3a900f7b54838c10d5",
    ),
    "water": (
        "ROG_water_99_P.pak",
        "3fec8dad0d23fbf1c520e46ee04b96033367bbe000c6ff8d1d140f3ddd6e4a40",
    ),
    "production": (
        "ROG_production_99_P.pak",
        "17a02f92b2a3f4a94f4ccfb1961743b9a835aa50625681456dee58006008df09",
    ),
}
FEATURES = (*PACKAGES, "graphics", "menu")
DEFAULT = ("menu", "water", "production", "graphics")
TIMING = (
    "ROG_instant_100_P.pak",
    "e962068a2d16b486df129c9d9b8f55c8a11a6de9e723cabcff112abaafda23a7",
)
SETTINGS = {
    "r.MotionBlurQuality": "0",
    "r.DepthOfFieldQuality": "0",
    "r.SceneColorFringeQuality": "0",
    "r.LensFlareQuality": "0",
    "r.VolumetricFog": "0",
    "r.Shadow.MaxResolution": "1024",
    "r.SSR.Quality": "1",
    "r.BloomQuality": "3",
}
INI = Path("Config/WindowsNoEditor/Engine.ini")
RECORD = INI.with_name("ROG_Graphics.json")


def verify(path, expected):
    with path.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    if digest != expected:
        raise ValueError(f"Unexpected file version or contents. Left {path} unchanged.")


def check_version(paks):
    verify(paks / BASE, BASE_SHA)
    verify(paks / PATCH, SOURCE_SHA)
    other = sorted(
        f.name for f in paks.glob("pakchunk*.pak") if f.name not in (BASE, PATCH)
    )
    if other:
        raise ValueError(
            f"This game version has not been tested with {', '.join(other)}"
        )


def ensure_closed():
    for process in Path("/proc").glob("[0-9]*/comm"):
        try:
            name = process.read_text(errors="replace").strip().lower()
        except OSError:
            continue
        if name.startswith(("riseofgun-win", "riseofgun.exe")):
            raise ValueError("Close Rise of Gun before changing mods.")


def backup(saved, directory):
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    target = directory / datetime.now().strftime("RiseOfGun-%Y%m%d-%H%M%S-%f.zip")
    with ZipFile(target, "x", compression=ZIP_DEFLATED) as archive:
        for path in [
            saved / INI,
            saved / RECORD,
            *sorted((saved / "SaveGames").rglob("*")),
        ]:
            if path.is_file() and not path.is_symlink():
                archive.write(path, path.relative_to(saved))
    with ZipFile(target) as archive:
        if archive.testzip() is not None:
            raise ValueError("Backup verification failed.")
    print(f"Backup saved to {target}")
    return target


def read_file(path):
    if path.is_symlink():
        raise ValueError(f"Refusing to modify a symbolic link at {path}")
    return path.read_bytes() if path.exists() else None


def section(lines):
    headers = [i for i, line in enumerate(lines) if line.strip().startswith("[")]
    found = [i for i in headers if lines[i].strip().lower() == "[systemsettings]"]
    if len(found) > 1:
        raise ValueError("Engine.ini contains multiple SystemSettings sections.")
    if not found:
        return None, len(lines)
    return found[0], next((i for i in headers if i > found[0]), len(lines))


def graphics(saved, install):
    ini, record = saved / INI, saved / RECORD
    state = read_file(record)
    if not install and not state:
        return {}
    raw = read_file(ini)
    if raw is None:
        raise ValueError(f"Could not find Engine.ini at {ini}")
    # latin1 round-trips all bytes, including non-ASCII folder names.
    if b"\0" in raw:
        raise ValueError("Unsupported Engine.ini format.")
    lines = raw.decode("latin1").splitlines(keepends=True)
    nl = "\r\n" if b"\r\n" in raw else "\n"
    first, end = section(lines)
    if install:
        if state:
            return {}
        created = first is None
        if created:
            if lines and not lines[-1].endswith("\n"):
                lines[-1] += nl
            first = len(lines)
            lines.append("[SystemSettings]" + nl)
        existing = {
            line.partition("=")[0].strip().lower() for line in lines[first + 1 : end]
        }
        keys = [k for k in SETTINGS if k.lower() not in existing]
        if len(keys) < len(SETTINGS):
            print("Preserving existing graphics settings.")
        if not keys:
            return {}
        if not lines[first].endswith("\n"):
            lines[first] += nl
        lines[first + 1 : first + 1] = [f"{key}={SETTINGS[key]}{nl}" for key in keys]
        if created:
            lines.append(nl)
        metadata = json.dumps({"keys": keys, "created": created}).encode()
    else:
        info = json.loads(state)
        if first is not None:
            managed = {f"{k}={SETTINGS[k]}" for k in info["keys"] if k in SETTINGS}
            rest = [s for s in lines[first + 1 : end] if s.strip() not in managed]
            if info["created"] and not any(s.strip() for s in rest):
                del lines[first:end]
            else:
                lines[first + 1 : end] = rest
        metadata = None
    return {ini: "".join(lines).encode("latin1"), record: metadata}


def write_file(path, data):
    if data is None:
        path.unlink(missing_ok=True)
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=path.parent, delete=False) as temp:
        tmp = Path(temp.name)
        try:
            temp.write(data)
            temp.flush()
            if path.exists():
                tmp.chmod(path.stat().st_mode & 0o777)
            os.replace(tmp, path)
        finally:
            tmp.unlink(missing_ok=True)


def show_status(mods, saved):
    menu = menu_setup.status(mods.parents[3])
    for feature, (filename, digest) in PACKAGES.items():
        path = mods / filename
        status = "disabled"
        if path.exists():
            try:
                verify(path, digest)
                status = "installed"
            except ValueError:
                status = "files differ"
        if (
            menu == "installed (F8)"
            and feature in ("economy", "energy")
            and not path.exists()
        ):
            status = "managed through the F8 menu"
        print(f"{feature:10} {status}")
    print(f"menu       {menu}")
    if (mods / TIMING[0]).exists():
        verify(mods / TIMING[0], TIMING[1])
        print("instant    installed (F8)")
    else:
        print("instant    machine package disabled")
    if (saved / RECORD).is_file():
        keys = json.loads((saved / RECORD).read_bytes())["keys"]
        raw = (saved / INI).read_bytes().decode("latin1").splitlines()
        first, end = section(raw)
        applied = (
            sum(f"{k}={SETTINGS[k]}" in raw[first + 1 : end] for k in keys)
            if first is not None
            else 0
        )
        print(f"graphics   {applied}/{len(SETTINGS)} mod settings active")
    else:
        print("graphics   disabled")


def manage(game, saved, action, selected, archives=ARCHIVES):
    paks = game / "RiseOfGun/Content/Paks"
    mods = paks / "~mods"
    if not paks.is_dir() or not saved.is_dir():
        raise ValueError("Check the game installation and Saved folder paths.")
    if action == "status":
        show_status(mods, saved)
        return
    ensure_closed()
    install = action == "install"
    if install:
        check_version(paks)
    changes = {}
    registry = None
    targets = dict.fromkeys(selected, install)
    if (
        install
        and {"economy", "energy"}.intersection(selected)
        and ("menu" in selected or menu_setup.state(game))
    ):
        raise ValueError(
            "Remove the F8 menu before installing the classic economy or energy packages."
        )
    if "menu" in selected:
        changes, registry = menu_setup.plan(game, saved, install)
        if install:
            targets.update(economy=False, energy=False)
        del targets["menu"]
    if "menu" in selected or "production" in selected:
        # The timing layer contains the same machine defaults as production.
        # Always remove it when either parent is removed.
        active = install and ("menu" in selected or bool(menu_setup.state(game)))
        if active and "production" not in selected:
            name, digest = PACKAGES["production"]
            active = (mods / name).is_file()
            if active:
                verify(mods / name, digest)
        targets["instant"] = active
    for feature, enable in targets.items():
        if feature == "graphics":
            changes.update(graphics(saved, install))
            continue
        filename, digest = TIMING if feature == "instant" else PACKAGES[feature]
        path = mods / filename
        if read_file(path) is not None:
            verify(path, digest)
        if enable:
            verify(DIST / filename, digest)
            changes[path] = (DIST / filename).read_bytes()
        else:
            changes[path] = None
    changes = {p: data for p, data in changes.items() if read_file(p) != data}
    if changes or registry:
        before = {p: read_file(p) for p in changes}
        backup(saved, archives)
        written = []
        try:
            for path, data in changes.items():
                write_file(path, data)
                written.append(path)
                if read_file(path) != data:
                    raise OSError(f"Verification failed for {path}")
            if registry:
                registry.set(install)
        except BaseException:
            for path in reversed(written):
                write_file(path, before[path])
            raise
    show_status(mods, saved)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["install", "remove", "status"])
    parser.add_argument(
        "features", nargs="*", help="Available features include " + ", ".join(FEATURES)
    )
    parser.add_argument("--game", type=Path, default=GAME)
    parser.add_argument("--saved", type=Path, default=SAVED)
    args = parser.parse_args()
    if (args.action == "status" and args.features) or set(args.features) - set(
        FEATURES
    ):
        parser.error(
            "Use status without features, or install/remove with any of "
            + ", ".join(FEATURES)
        )
    try:
        selected = args.features or (DEFAULT if args.action == "install" else FEATURES)
        manage(args.game, args.saved, args.action, selected)
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        sys.exit(f"Error. {error}")


if __name__ == "__main__":
    main()
