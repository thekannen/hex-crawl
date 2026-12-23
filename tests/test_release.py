"""Tests for tools/release.py: python -m unittest discover -s tests -p "test_*.py" """
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

import release  # noqa: E402


def make_mod(root, version="1.2.3", extra=None):
    mod = Path(root) / "mod"
    (mod / "sub").mkdir(parents=True)
    manifest = {
        "app": "wonderdraft",
        "id": "some-mod",
        "name": "Some Mod",
        "version": version,
        "entry": "main.gd",
        "supported_wonderdraft": ["1.1.8.2"],
        "repo": "someone/some-mod",
    }
    manifest.update(extra or {})
    (mod / "mod.json").write_text(json.dumps(manifest), encoding="utf-8")
    (mod / "main.gd").write_text("extends Node\n", encoding="utf-8")
    (mod / "sub" / "x.gd").write_text("extends Reference\n", encoding="utf-8")
    return mod, manifest


class ReleaseTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()  # its cleanup copes with git's read-only files
        self.addCleanup(tmp.cleanup)
        self.tmp = tmp.name
        self.out = Path(self.tmp) / "dist"

    def test_zip_holds_the_mod_under_its_id(self):
        mod, _ = make_mod(self.tmp)
        zip_path, _ = release.build(mod, self.out)
        self.assertEqual(zip_path.name, "some-mod-1.2.3.zip")
        with zipfile.ZipFile(zip_path) as z:
            self.assertEqual(sorted(z.namelist()),
                             ["some-mod/main.gd", "some-mod/mod.json", "some-mod/sub/x.gd"])

    def test_release_manifest_adds_download_and_sha256(self):
        mod, manifest = make_mod(self.tmp)
        zip_path, manifest_path = release.build(mod, self.out)
        self.assertEqual(manifest_path.name, "mod.json")
        got = json.loads(manifest_path.read_text(encoding="utf-8"))
        want = dict(manifest)
        want["download"] = "https://github.com/someone/some-mod/releases/download/1.2.3/some-mod-1.2.3.zip"
        want["sha256"] = hashlib.sha256(zip_path.read_bytes()).hexdigest()
        self.assertEqual(got, want)

    def test_zip_mod_json_is_the_mod_json(self):
        mod, manifest = make_mod(self.tmp)
        zip_path, _ = release.build(mod, self.out)
        with zipfile.ZipFile(zip_path) as z:
            self.assertEqual(json.loads(z.read("some-mod/mod.json")), manifest)

    def test_same_files_give_the_same_zip(self):
        mod, _ = make_mod(self.tmp)
        first = release.build(mod, self.out)[0].read_bytes()
        (mod / "main.gd").touch()
        second = release.build(mod, self.out)[0].read_bytes()
        self.assertEqual(first, second)

    def test_skips_dot_folders_and_caches(self):
        mod, _ = make_mod(self.tmp)
        (mod / ".import").mkdir()
        (mod / ".import" / "icon.stex").write_bytes(b"x")
        (mod / "__pycache__").mkdir()
        (mod / "__pycache__" / "a.pyc").write_bytes(b"x")
        zip_path, _ = release.build(mod, self.out)
        with zipfile.ZipFile(zip_path) as z:
            self.assertFalse([n for n in z.namelist() if ".import" in n or "__pycache__" in n])

    def test_tracked_dot_files_do_not_ship(self):
        mod, _ = make_mod(self.tmp)
        (mod / ".hidden").write_text("x", encoding="utf-8")
        for args in (["init", "-q"], ["add", "-A", "-f"]):
            subprocess.run(["git", *args], cwd=self.tmp, check=True, capture_output=True)
        self.assertEqual([p.as_posix() for p in release.tracked_files(self.tmp, mod)],
                         ["main.gd", "mod.json", "sub/x.gd"])

    def test_nothing_depends_on_the_system(self):
        mod, _ = make_mod(self.tmp)
        zip_path, manifest_path = release.build(mod, self.out)
        with zipfile.ZipFile(zip_path) as z:
            self.assertEqual({i.create_system for i in z.infolist()}, {3})
        self.assertNotIn(b"\r", manifest_path.read_bytes())

    def test_refuses_a_version_that_is_not_x_y_z(self):
        for bad in ("0.1", "0.1.0\n"):
            mod, _ = make_mod(self.tmp, version=bad)
            with self.assertRaises(release.ReleaseError, msg=bad):
                release.build(mod, self.out)
            shutil.rmtree(mod)

    def test_skips_dot_files(self):
        mod, _ = make_mod(self.tmp)
        (mod / ".hidden").write_text("x", encoding="utf-8")
        (mod / "sub" / ".DS_Store").write_bytes(b"x")
        zip_path, _ = release.build(mod, self.out)
        with zipfile.ZipFile(zip_path) as z:
            self.assertEqual(sorted(z.namelist()),
                             ["some-mod/main.gd", "some-mod/mod.json", "some-mod/sub/x.gd"])

    def test_same_files_give_the_same_sha256(self):
        mod, _ = make_mod(self.tmp)
        _, first = release.build(mod, self.out)
        a = json.loads(first.read_text(encoding="utf-8"))["sha256"]
        _, second = release.build(mod, Path(self.tmp) / "dist2")
        b = json.loads(second.read_text(encoding="utf-8"))["sha256"]
        self.assertEqual(a, b)

    def test_refuses_a_repo_that_is_not_owner_name(self):
        for bad in ("no-slash", "a/b/c", "https://github.com/a/b", "a b/c"):
            mod, _ = make_mod(self.tmp, extra={"repo": bad})
            with self.assertRaises(release.ReleaseError, msg=bad):
                release.build(mod, self.out)
            shutil.rmtree(mod)

    def test_refuses_a_mod_without_repo(self):
        mod, _ = make_mod(self.tmp, extra={"repo": None})
        with self.assertRaises(release.ReleaseError):
            release.build(mod, self.out)

    def test_refuses_a_bad_id(self):
        mod, _ = make_mod(self.tmp, extra={"id": "Bad Id"})
        with self.assertRaises(release.ReleaseError):
            release.build(mod, self.out)

    def test_find_mod_wants_exactly_one(self):
        with self.assertRaises(release.ReleaseError):
            release.find_mod(self.tmp)
        mod, _ = make_mod(self.tmp)
        self.assertEqual(release.find_mod(self.tmp), mod)
        (Path(self.tmp) / "second").mkdir()
        (Path(self.tmp) / "second" / "mod.json").write_text("{}", encoding="utf-8")
        with self.assertRaises(release.ReleaseError):
            release.find_mod(self.tmp)

    def test_the_real_mod_builds(self):
        real = release.find_mod(ROOT)
        manifest = json.loads((real / "mod.json").read_text(encoding="utf-8"))
        zip_path, _ = release.build(real, self.out)
        with zipfile.ZipFile(zip_path) as z:
            names = z.namelist()
        top = manifest["id"] + "/"
        for name in ("mod.json", manifest["entry"], manifest["icon"]):
            self.assertIn(top + name, names)
        self.assertTrue(all(n.startswith(top) for n in names))
        self.assertFalse([n for n in names if not n.endswith((".gd", ".json", ".png"))])


if __name__ == "__main__":
    unittest.main()
