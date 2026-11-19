import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


SCRIPT = Path(__file__).resolve().parents[2] / "scripts" / "link_addons.py"
PROJECTS = {
    "FoxFrames": "FoxFrames.toc",
    "FoxBar": "FoxBar.toc",
    "FoxAuras": "FoxAuras.toc",
}
LINKS = (
    ("_retail_", "FoxFramesDev", "FoxFrames"),
    ("_retail_", "FoxBar", "FoxBar"),
    ("_retail_", "FoxAuras", "FoxAuras"),
    ("_forever_", "FoxFrames", "FoxFrames"),
    ("_forever_", "FoxBar", "FoxBar"),
    ("_forever_", "FoxAuras", "FoxAuras"),
)


class LinkAddonsTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name).resolve()
        self.developer = self.root / "Developer"
        self.wow = self.root / "World of Warcraft"
        for project, manifest in PROJECTS.items():
            folder = self.developer / "wow_addons" / project
            folder.mkdir(parents=True)
            (folder / manifest).touch()
        for client, name, project in LINKS:
            addon_dir = self.wow / client / "Interface" / "AddOns"
            addon_dir.mkdir(parents=True, exist_ok=True)
            (addon_dir / name).symlink_to(self.developer / project)

    def run_script(self):
        return subprocess.run(
            [sys.executable, str(SCRIPT), "--developer-dir", str(self.developer),
             "--wow-dir", str(self.wow)],
            capture_output=True, text=True,
        )

    def test_update_and_repeat(self):
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        for client, name, project in LINKS:
            link = self.wow / client / "Interface" / "AddOns" / name
            self.assertTrue(link.is_symlink())
            self.assertEqual(link.resolve(), self.developer / "wow_addons" / project)
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_unrelated_link_stops_before_changes(self):
        link = self.wow / "_retail_" / "Interface" / "AddOns" / "FoxFramesDev"
        link.unlink()
        link.symlink_to(self.root / "other")
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("unexpected location", result.stderr)
        self.assertEqual(link.resolve(), self.root / "other")

    def test_non_symlink_stops_before_changes(self):
        link = self.wow / "_forever_" / "Interface" / "AddOns" / "FoxFrames"
        link.unlink()
        link.mkdir()
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("non-symlink", result.stderr)
        self.assertTrue(link.is_dir())
        first_link = self.wow / "_retail_" / "Interface" / "AddOns" / "FoxFramesDev"
        self.assertEqual(first_link.resolve(), self.developer / "FoxFrames")

    def test_missing_link_is_created(self):
        link = self.wow / "_retail_" / "Interface" / "AddOns" / "FoxFramesDev"
        link.unlink()
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(link.resolve(), self.developer / "wow_addons" / "FoxFrames")

    def test_dev_source_links_are_retargeted_without_removing_alias(self):
        for client, name in (("_retail_", "FoxFramesDev"), ("_forever_", "FoxFrames")):
            link = self.wow / client / "Interface" / "AddOns" / name
            link.unlink()
            link.symlink_to(self.developer / "wow_addons" / "FoxFramesDev")
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        for client, name in (("_retail_", "FoxFramesDev"), ("_forever_", "FoxFrames")):
            link = self.wow / client / "Interface" / "AddOns" / name
            self.assertTrue(link.is_symlink())
            self.assertEqual(link.resolve(), self.developer / "wow_addons" / "FoxFrames")

    def test_old_addon_links_are_removed(self):
        addon_dir = self.wow / "_forever_" / "Interface" / "AddOns"
        old_link = addon_dir / "FoxFramesDots"
        old_link.symlink_to(self.developer / "wow_addons" / "FoxFramesDots")
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(old_link.is_symlink())
        self.assertTrue((addon_dir / "FoxAuras").is_symlink())

    def test_quickbar_links_are_replaced(self):
        for client in ("_retail_", "_forever_"):
            addon_dir = self.wow / client / "Interface" / "AddOns"
            (addon_dir / "FoxQuickbar").symlink_to(
                self.developer / "wow_addons" / "FoxQuickbar"
            )
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        for client in ("_retail_", "_forever_"):
            addon_dir = self.wow / client / "Interface" / "AddOns"
            self.assertFalse((addon_dir / "FoxQuickbar").is_symlink())
            self.assertEqual(
                (addon_dir / "FoxBar").resolve(),
                self.developer / "wow_addons" / "FoxBar",
            )

    def test_unrelated_old_link_is_not_removed(self):
        addon_dir = self.wow / "_forever_" / "Interface" / "AddOns"
        old_link = addon_dir / "FoxFramesQuickbar"
        old_link.symlink_to(self.root / "other")
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertTrue(old_link.is_symlink())

    def test_missing_project_stops_before_changes(self):
        manifest = self.developer / "wow_addons" / "FoxFrames" / "FoxFrames.toc"
        manifest.unlink()
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not found", result.stderr)
        link = self.wow / "_retail_" / "Interface" / "AddOns" / "FoxFramesDev"
        self.assertEqual(link.resolve(), self.developer / "FoxFrames")


if __name__ == "__main__":
    unittest.main()
