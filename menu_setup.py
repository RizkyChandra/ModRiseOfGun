"""Install UE4SS and the Workshop menu for Rise of Gun under Proton."""

import hashlib
import json
import os
import subprocess
from pathlib import Path
from zipfile import ZipFile

from build import ROOT

BINARY = Path("RiseOfGun/Binaries/Win64")
SCRIPTS = Path("ue4ss/Mods/Workshop/Scripts")
MARKER = Path("ue4ss/Workshop-install.json")
VENDOR = ROOT / "vendor/UE4SS_v4.0.0.zip"
SHA256 = "251ad0d1381a241750e036f5918cbf2b5d7ec58ebc608cb2dd09d459d0c81e45"
REG_KEY = r"HKCU\Software\Wine\AppDefaults\RiseOfGun-Win64-Shipping.exe\DllOverrides"
REG_VALUE = "native,builtin"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def assets():
    if digest(VENDOR.read_bytes()) != SHA256:
        raise ValueError("The UE4SS 4.0.0 archive differs from the tested release.")
    with ZipFile(VENDOR) as bundle:
        result = {
            Path(k): bundle.read(k)
            for k in ("dwmapi.dll", "ue4ss/UE4SS.dll", "ue4ss/LICENSE")
        }
        settings = bundle.read("ue4ss/UE4SS-settings.ini")
        for name, value in [(b"MajorVersion", b"4"), (b"MinorVersion", b"27")]:
            settings = settings.replace(
                name + b" = \r\n", name + b" = " + value + b"\r\n"
            )
        result[Path("ue4ss/UE4SS-settings.ini")] = settings
    result[Path("ue4ss/Mods/mods.txt")] = b"Workshop : 1\r\n"
    for name in ("main.lua", "stats.lua", "spawn.lua", "glow.lua"):
        result[SCRIPTS / name] = (ROOT / "menu" / name).read_bytes()
    return result


class Override:
    """Use Wine's reg utility to manage only the game-specific override."""

    def __init__(self, game, saved):
        self.prefix = next(
            (p.parent for p in saved.resolve().parents if p.name == "drive_c"), None
        )
        if not self.prefix or not (self.prefix / "user.reg").is_file():
            raise ValueError("No Proton prefix found for the Saved folder.")
        self.bin = game.parent / "Proton - Experimental/files/bin"
        if not (self.bin / "wine").is_file():
            self.bin = (
                Path.home()
                / ".local/share/Steam/steamapps/common/Proton - Experimental/files/bin"
            )
        self.env = dict(os.environ, WINEPREFIX=str(self.prefix), WINEDEBUG="-all")
        self.env["PATH"] = str(self.bin) + os.pathsep + self.env["PATH"]
        for key in ("DISPLAY", "WAYLAND_DISPLAY", "WINEDLLOVERRIDES"):
            self.env.pop(key, None)

    def call(self, action, *params):
        cmd = [self.bin / "wine", "reg", action, REG_KEY, "/v", "dwmapi", *params]
        return subprocess.run(
            cmd, check=False, env=self.env, capture_output=True, text=True, timeout=25
        )

    def current(self):
        result = self.call("query")
        if result.returncode == 1 and "Unable to find" in result.stdout + result.stderr:
            return None
        if result.returncode == 0 and "REG_SZ" in result.stdout:
            return result.stdout.split("REG_SZ", 1)[1].strip()
        raise ValueError("Could not check the dwmapi override for Rise of Gun.")

    def set(self, enabled):
        result = (
            self.call("add", "/t", "REG_SZ", "/d", REG_VALUE, "/f")
            if enabled
            else self.call("delete", "/f")
        )
        if result.returncode:
            raise ValueError("Could not configure UE4SS in the Proton prefix.")


def state(game):
    file = game / BINARY / MARKER
    if not file.exists():
        return None
    data = json.loads(file.read_bytes())
    if data.get("product") != "Workshop" or not isinstance(data.get("files"), dict):
        raise ValueError("Invalid Workshop installation record.")
    return data


def status(game):
    data = state(game)
    if not data:
        return "disabled"
    for name, checksum in data["files"].items():
        rel = Path(name)
        if rel.is_absolute() or ".." in rel.parts:
            raise ValueError("Invalid menu file name.")
        file = game / BINARY / rel
        if not file.is_file() or digest(file.read_bytes()) != checksum:
            return "files differ"
    return "installed (F8)"


def plan(game, saved, install):
    base = game / BINARY
    marker = base / MARKER
    old = state(game)
    if not install and not old:
        return {}, None
    files = assets()
    if not base.is_dir() or not (base / "RiseOfGun-Win64-Shipping.exe").is_file():
        raise ValueError("Win64 game files not found.")
    if not old and any((base / "ue4ss/Mods").rglob("*.lua")):
        raise ValueError(
            "Another UE4SS installation was found. Its files were left unchanged."
        )
    expected = {str(key) for key in files}
    before_glow = expected - {str(SCRIPTS / "glow.lua")}
    before_spawn = before_glow - {str(SCRIPTS / "spawn.lua")}
    if old and set(old["files"]) not in (expected, before_glow, before_spawn):
        raise ValueError("The menu file list does not match a supported version.")
    changes = {}
    for rel, data in files.items():
        file = base / rel
        if not install and str(rel) not in old["files"]:
            continue
        if file.is_symlink() or not file.resolve().is_relative_to(base.resolve()):
            raise ValueError(f"Refusing to modify a symbolic link at {file}")
        if file.exists() and (
            not old or digest(file.read_bytes()) != old["files"].get(str(rel))
        ):
            raise ValueError(
                f"A different file already exists at {file}. It was left unchanged."
            )
        changes[file] = data if install else None
    registry = Override(game, saved)
    current = registry.current()
    operation = None
    if install:
        if current not in (None, REG_VALUE):
            raise ValueError(
                "A different dwmapi override already exists for this game."
            )
        if current is None:
            operation = registry
        changes[marker] = json.dumps(
            {
                "product": "Workshop",
                "files": {str(k): digest(v) for k, v in files.items()},
                "owns_override": current is None or bool(old and old["owns_override"]),
            },
            indent=2,
        ).encode()
    else:
        if old["owns_override"] and current == REG_VALUE:
            operation = registry
        changes[marker] = None
    return changes, operation
