"""Builds the release files Cartouche installs from, into dist/:

- <id>-<version>.zip: the mod folder, under one top folder named after the id;
- mod.json: the release manifest, the mod's mod.json plus `download` (the
  ZIP's address in this repository's GitHub release tagged <version>) and
  `sha256` (the ZIP's SHA-256).

Attach both to a GitHub release tagged with the version. The ZIP is the same
bytes for the same files and Python build, so a rebuild can match the
published sha256. Attach the two files from one build.

    python tools/release.py
"""
import hashlib
import json
import re
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ID = re.compile(r"^[a-z0-9][a-z0-9-]{1,39}$")
VERSION = re.compile(r"^\d+\.\d+\.\d+$")
REPO = re.compile(r"^[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9._-]{1,100}$")
SKIP = {"__pycache__"}
# A fixed time for every entry, so the ZIP depends only on the files.
STAMP = (1980, 1, 1, 0, 0, 0)


class ReleaseError(Exception):
    pass


def _ships(rel):
    return not any(part.startswith(".") or part in SKIP for part in rel.parts)


def _files(mod_dir):
    rels = (p.relative_to(mod_dir) for p in mod_dir.rglob("*") if p.is_file())
    return sorted(filter(_ships, rels), key=Path.as_posix)


def find_mod(root):
    """The mod folder: the one folder directly under root with a mod.json."""
    found = sorted(p.parent for p in Path(root).glob("*/mod.json") if p.parent.name != "dist")
    if len(found) != 1:
        names = ", ".join(p.name for p in found) or "none"
        raise ReleaseError(f"expected one mod folder in {root}, found: {names}")
    return found[0]


def _git(repo_root, mod_dir, *args):
    """Runs git on mod_dir; returns (mod_dir relative to the repo, output)."""
    rel = Path(mod_dir).resolve().relative_to(Path(repo_root).resolve()).as_posix()
    out = subprocess.run(["git", *args, "--", rel], cwd=repo_root,
                         check=True, capture_output=True).stdout.decode("utf-8")
    return rel, out


def tracked_files(repo_root, mod_dir):
    """The mod's files that git tracks and that ship, relative to mod_dir."""
    rel, out = _git(repo_root, mod_dir, "ls-files", "-z")
    rels = (Path(p).relative_to(rel) for p in out.split("\0") if p)
    return sorted(filter(_ships, rels), key=Path.as_posix)


def uncommitted(repo_root, mod_dir):
    """git's list of uncommitted changes under mod_dir ("" when clean)."""
    return _git(repo_root, mod_dir, "status", "--porcelain")[1].strip()


def build(mod_dir, out_dir, files=None):
    """Writes the ZIP and the release mod.json; returns their paths. files:
    the paths to ship, relative to mod_dir (default: every file not in a dot
    folder or cache)."""
    mod_dir = Path(mod_dir)
    raw = (mod_dir / "mod.json").read_bytes()
    manifest = json.loads(raw)
    mod_id = manifest.get("id")
    version = manifest.get("version")
    repo = manifest.get("repo")
    if not isinstance(mod_id, str) or not ID.fullmatch(mod_id):
        raise ReleaseError(f"id must match {ID.pattern}, not {mod_id!r}")
    if not isinstance(version, str) or not VERSION.fullmatch(version):
        raise ReleaseError(f"version must be X.Y.Z for a release, not {version!r}")
    if not isinstance(repo, str) or not REPO.fullmatch(repo):
        raise ReleaseError(f"mod.json needs repo as a GitHub owner/name, not {repo!r}")

    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    zip_name = f"{mod_id}-{version}.zip"
    zip_path = out_dir / zip_name
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        for rel in (_files(mod_dir) if files is None else files):
            info = zipfile.ZipInfo(f"{mod_id}/{rel.as_posix()}", STAMP)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.create_system = 3  # the same on Windows and Unix
            info.external_attr = 0o644 << 16
            z.writestr(info, (mod_dir / rel).read_bytes())

    release = dict(manifest)
    release["download"] = f"https://github.com/{repo}/releases/download/{version}/{zip_name}"
    release["sha256"] = hashlib.sha256(zip_path.read_bytes()).hexdigest()
    manifest_path = out_dir / "mod.json"
    manifest_path.write_bytes((json.dumps(release, indent=2) + "\n").encode("utf-8"))
    return zip_path, manifest_path


def main():
    try:
        mod_dir = find_mod(ROOT)
        dirty = uncommitted(ROOT, mod_dir)
        if dirty:
            raise ReleaseError("commit the mod first; a release ships committed files only:\n" + dirty)
        zip_path, manifest_path = build(mod_dir, ROOT / "dist",
                                        files=tracked_files(ROOT, mod_dir))
    except ReleaseError as e:
        print(f"release: {e}")
        return 1
    release = json.loads(manifest_path.read_text(encoding="utf-8"))
    print(f"wrote {zip_path}")
    print(f"wrote {manifest_path}")
    print(f"tag {release['version']}, sha256 {release['sha256']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
