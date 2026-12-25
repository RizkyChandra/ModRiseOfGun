"""Run installer tests in temporary folders with python3 -m unittest."""

import json
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase, mock
from zipfile import ZipFile

import mod


class InstallerFixture(TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.mods = self.root / "RiseOfGun/Content/Paks/~mods"
        self.mods.mkdir(parents=True)
        self.saved = self.root / "Saved"
        self.ini = self.saved / mod.INI
        self.ini.parent.mkdir(parents=True)
        self.original = b"[Core.System]\r\nPaths=first\r\nPaths=second\r\n\r\n"
        self.ini.write_bytes(self.original)
        self.player = self.saved / "SaveGames/TestSlot/Player.sav"
        self.player.parent.mkdir(parents=True)
        self.player.write_bytes(b"unchanged")
        self.backups = self.root / "backups"

    def apply(self, action, *features):
        with (
            mock.patch.object(mod, "check_version"),
            mock.patch.object(mod, "ensure_closed"),
            redirect_stdout(StringIO()),
        ):
            mod.manage(
                self.root,
                self.saved,
                action,
                features or (*mod.PACKAGES, "graphics"),
                self.backups,
            )


class InstallerTests(InstallerFixture):
    def test_roundtrip_and_backup(self):
        self.apply("install")
        self.apply("install")
        self.assertEqual(len(list(self.mods.glob("*.pak"))), 4)
        self.assertEqual(self.ini.read_bytes().count(b"[SystemSettings]"), 1)
        (archive,) = self.backups.glob("*.zip")
        with ZipFile(archive) as backup:
            self.assertEqual(backup.read("SaveGames/TestSlot/Player.sav"), b"unchanged")
            self.assertEqual(backup.read(str(mod.INI)), self.original)
        self.apply("remove", "water")
        self.assertEqual(len(list(self.mods.glob("*.pak"))), 3)
        self.apply("remove")
        self.assertFalse(list(self.mods.iterdir()))
        self.assertEqual(self.ini.read_bytes(), self.original)
        self.assertEqual(self.player.read_bytes(), b"unchanged")

    def test_preserve_custom_settings(self):
        ini = self.original + b"[SystemSettings]\r\nr.SSR.Quality=3\r\n"
        self.ini.write_bytes(ini)
        self.apply("install", "graphics")
        self.assertNotIn(b"r.SSR.Quality=1", self.ini.read_bytes())
        other = b"[Other]\r\ncustom=2\r\n"
        self.ini.write_bytes(self.ini.read_bytes() + other)
        self.apply("remove")
        self.assertEqual(self.ini.read_bytes(), ini + other)

    def test_modified_package_blocks_changes(self):
        package = self.mods / mod.PACKAGES["water"][0]
        package.write_bytes(b"custom")
        for action in ("install", "remove"):
            with self.assertRaises(ValueError):
                self.apply(action)
            self.assertEqual(package.read_bytes(), b"custom")
            self.assertEqual(list(self.mods.iterdir()), [package])
            self.assertEqual(self.ini.read_bytes(), self.original)

    def test_roll_back_write_failure(self):
        write = mod.write_file

        def fail_once(path, data):
            if path == self.ini and data != self.original:
                raise OSError("Simulated failure")
            write(path, data)

        with (
            mock.patch.object(mod, "write_file", side_effect=fail_once),
            self.assertRaises(OSError),
        ):
            self.apply("install")
        self.assertEqual(self.ini.read_bytes(), self.original)
        self.assertFalse(list(self.mods.iterdir()))

    def test_require_matching_version(self):
        (self.mods.parent / mod.BASE).write_bytes(b"different build")
        with self.assertRaises(ValueError):
            mod.check_version(self.mods.parent)


class MenuTests(InstallerFixture):
    def setUp(self):
        super().setUp()
        self.binary = self.root / mod.menu_setup.BINARY
        self.binary.mkdir(parents=True)
        (self.binary / "RiseOfGun-Win64-Shipping.exe").touch()
        registry = mock.patch.object(mod.menu_setup, "Override")
        self.reg = registry.start().return_value
        self.addCleanup(registry.stop)
        self.reg.current.return_value = None

    def test_upgrade_menu_before_spawn(self):
        self.check_upgrade("spawn.lua", "glow.lua")

    def test_upgrade_menu_before_glow(self):
        self.check_upgrade("glow.lua")

    def check_upgrade(self, name, *absent):
        self.apply("install", "menu")
        self.reg.current.return_value = mod.menu_setup.REG_VALUE
        rel = mod.menu_setup.SCRIPTS / name
        marker = self.binary / mod.menu_setup.MARKER
        old = mod.menu_setup.state(self.root)
        del old["files"][str(rel)]
        for other in absent:
            path = mod.menu_setup.SCRIPTS / other
            del old["files"][str(path)]
            (self.binary / path).unlink()
        marker.write_text(json.dumps(old))
        script = self.binary / rel
        script.write_bytes(b"other script")
        with self.assertRaises(ValueError):
            self.apply("install", "menu")
        self.assertEqual(script.read_bytes(), b"other script")
        script.unlink()
        self.apply("install", "menu")
        self.assertEqual(script.read_bytes(), mod.menu_setup.assets()[rel])
        self.assertEqual(mod.menu_setup.status(self.root), "installed (F8)")
        self.apply("remove", "menu")
        self.assertFalse(script.exists())

    def test_menu_replaces_fixed_values_only(self):
        self.apply("install")
        self.apply("install", "menu")
        self.reg.set.assert_called_once_with(True)
        self.assertEqual(mod.menu_setup.status(self.root), "installed (F8)")
        for key in mod.PACKAGES:
            self.assertEqual(
                (self.mods / mod.PACKAGES[key][0]).exists(),
                key in ("water", "production"),
            )
        self.reg.current.return_value = "native,builtin"
        self.apply("install", "menu")
        self.reg.set.assert_called_once_with(True)
        with self.assertRaises(ValueError):
            self.apply("install", "economy")
        self.apply("remove", "menu")
        self.reg.set.assert_called_with(False)
        self.assertFalse((self.binary / "dwmapi.dll").exists())
        self.assertEqual(self.player.read_bytes(), b"unchanged")

    def test_menu_preserves_other_loader(self):
        dll = self.binary / "dwmapi.dll"
        dll.write_bytes(b"preexisting")
        with self.assertRaises(ValueError):
            self.apply("install", "menu")
        self.assertEqual(dll.read_bytes(), b"preexisting")
        self.reg.set.assert_not_called()

    def test_timing_follows_menu_and_production(self):
        pak = self.mods / mod.TIMING[0]
        self.apply("install", "menu")
        self.assertFalse(pak.exists())
        self.reg.current.return_value = "native,builtin"
        self.apply("install", "production")
        mod.verify(pak, mod.TIMING[1])
        self.apply("remove", "production")
        self.assertFalse(pak.exists())
        self.apply("install", "production")
        self.apply("remove", "menu")
        self.assertFalse(pak.exists())
        self.assertTrue((self.mods / mod.PACKAGES["production"][0]).exists())

    def test_keep_unknown_timing_layer(self):
        pak = self.mods / mod.TIMING[0]
        pak.write_bytes(b"unknown")
        with self.assertRaises(ValueError):
            self.apply("install", "menu", "production")
        self.assertEqual(pak.read_bytes(), b"unknown")
        self.assertIsNone(mod.menu_setup.state(self.root))

    def test_menu_preserves_existing_override(self):
        self.reg.current.return_value = "native,builtin"
        self.apply("install", "menu")
        self.apply("remove", "menu")
        self.reg.set.assert_not_called()

    def test_registry_failure_restores_packages(self):
        self.apply("install", "economy", "energy")
        self.reg.set.side_effect = ValueError("Simulated registry failure")
        with self.assertRaises(ValueError):
            self.apply("install", "menu")
        self.assertEqual(len(list(self.mods.glob("*.pak"))), 2)
        self.assertFalse((self.binary / "dwmapi.dll").exists())
        self.assertIsNone(mod.menu_setup.state(self.root))
