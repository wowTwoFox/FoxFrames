import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ADDON = "FoxFrames"
SCRIPT = ROOT / "scripts" / "link_dev.py"


class LinkDevTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name).resolve()
        self.project = self.root / "projects" / ADDON
        self.project.mkdir(parents=True)
        self.wow = self.root / "WoW"
        self.source = self.project / f"{ADDON}.toc"
        self.source.write_text(
            f"## Title: {ADDON}\n## Version: 1.0\n"
            f"## IconTexture: Interface\\AddOns\\{ADDON}\\icon.png\n"
            "## OptionalDeps: Ace3, FoxBar\n"
            "## X-Curse-Project-ID: 123\n\nCore.lua\n", encoding="utf-8"
        )
        for client in ("_retail_", "_forever_"):
            (self.wow / client / "Interface" / "AddOns").mkdir(parents=True)

    def run_script(self, *args):
        return subprocess.run(
            [sys.executable, str(SCRIPT), "--project-dir", str(self.project),
             "--wow-dir", str(self.wow), *args],
            capture_output=True, text=True,
        )

    def addon_dir(self, client):
        return self.wow / client / "Interface" / "AddOns"

    def test_generate_link_and_refresh(self):
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        dev_toc = self.project / f"{ADDON}Dev.toc"
        self.assertEqual(dev_toc.read_text(encoding="utf-8"),
                         f"## Title: {ADDON} |cffff5555[Dev]|r\n## Version: 1.0-dev\n"
                         f"## IconTexture: Interface\\AddOns\\{ADDON}Dev\\icon.png\n"
                         "## OptionalDeps: Ace3, FoxBar, FoxBarDev\n\nCore.lua\n")
        for client in ("_retail_", "_forever_"):
            link = self.addon_dir(client) / f"{ADDON}Dev"
            self.assertTrue(link.is_symlink())
            self.assertEqual(link.resolve(), self.project)
        self.source.write_text(self.source.read_text(encoding="utf-8") + "New.lua\n", encoding="utf-8")
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(dev_toc.read_text(encoding="utf-8").endswith("New.lua\n"))

    def test_conflict_and_invalid_toc_do_not_change_anything(self):
        link = self.addon_dir("_forever_") / f"{ADDON}Dev"
        link.symlink_to(self.root / "other")
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("unexpected location", result.stderr)
        self.assertEqual(link.resolve(), self.root / "other")
        self.assertFalse((self.project / f"{ADDON}Dev.toc").exists())
        self.assertFalse((self.addon_dir("_retail_") / f"{ADDON}Dev").exists())
        link.unlink()
        self.source.write_text("Core.lua\n", encoding="utf-8")
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("title and version", result.stderr)
        self.assertFalse((self.project / f"{ADDON}Dev.toc").exists())

    def test_existing_install_preserved_and_local_link_removed(self):
        installed = self.addon_dir("_retail_") / ADDON
        installed.mkdir()
        old_link = self.addon_dir("_forever_") / ADDON
        old_link.symlink_to(self.project)
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(installed.is_dir())
        self.assertFalse(old_link.is_symlink())

    def test_check_does_not_make_changes(self):
        result = self.run_script("--check")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((self.project / f"{ADDON}Dev.toc").exists())
        self.assertFalse((self.addon_dir("_retail_") / f"{ADDON}Dev").exists())

    def test_dev_toc_symlink_is_not_overwritten(self):
        dev_toc = self.project / f"{ADDON}Dev.toc"
        dev_toc.symlink_to(self.source)
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("non-file Dev TOC", result.stderr)
        self.assertTrue(dev_toc.is_symlink())


if __name__ == "__main__":
    unittest.main()
