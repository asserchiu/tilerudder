"""Release controls tested in temporary checkouts, with GitHub publishing mocked."""
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="tilerudder release ")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "scripts").mkdir()
        (self.root / "Resources").mkdir()
        for name in ("release-version.sh", "publish-release.sh"):
            shutil.copy2(ROOT / "scripts" / name, self.root / "scripts" / name)
        self.plist = self.root / "Resources" / "Info.plist"
        self.write_version()

    def write_version(self, version="0.1.0", build="1"):
        with self.plist.open("wb") as stream:
            plistlib.dump({"CFBundleShortVersionString": version, "CFBundleVersion": build,
                          "CFBundleIdentifier": "com.asserchiu.tilerudder"}, stream)

    def run_script(self, name, *args, env=None):
        return subprocess.run(["bash", str(self.root / "scripts" / name), *args],
                              cwd=self.root, env=env, text=True, capture_output=True)

    def test_tag_must_match_stable_version(self):
        self.assertEqual(self.run_script("release-version.sh", "check", "v0.1.0").returncode, 0)
        for tag in ("v0.2.0", "0.1.0", "v0.1.0-rc.1", "v00.1.0", "v0.1.0; echo wrong"):
            with self.subTest(tag=tag):
                self.assertNotEqual(self.run_script("release-version.sh", "check", tag).returncode, 0)

    def test_bumps_increment_build_and_preserve_identity(self):
        for kind, expected in (("patch", "0.1.10"), ("minor", "0.2.0"), ("major", "1.0.0")):
            with self.subTest(kind=kind):
                self.write_version("0.1.9", "7")
                self.plist.chmod(0o644)
                result = self.run_script("release-version.sh", "bump", kind)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(self.plist.stat().st_mode & 0o777, 0o644)
                with self.plist.open("rb") as stream:
                    info = plistlib.load(stream)
                self.assertEqual(info, {"CFBundleShortVersionString": expected, "CFBundleVersion": "8",
                                        "CFBundleIdentifier": "com.asserchiu.tilerudder"})
                self.assertEqual(self.run_script("release-version.sh", "check", "v" + expected).returncode, 0)

    def test_invalid_bump_does_not_change_plist(self):
        before = self.plist.read_bytes()
        self.assertNotEqual(self.run_script("release-version.sh", "bump", "automatic").returncode, 0)
        self.assertEqual(self.plist.read_bytes(), before)
        for version, build in (("01.2.3", "1"), ("1.2", "1"), ("1.2.3", "0")):
            self.write_version(version, build)
            before = self.plist.read_bytes()
            self.assertNotEqual(self.run_script("release-version.sh", "bump", "patch").returncode, 0)
            self.assertEqual(self.plist.read_bytes(), before)

    def prepare_publish(self):
        artifacts = self.root / "downloaded artifacts"
        for arch in ("arm64", "x86_64"):
            directory = artifacts / ("package-" + arch)
            directory.mkdir(parents=True)
            archive = "TileRudder-" + arch + ".zip"
            (directory / archive).write_bytes(b"fixture package " + arch.encode())
            checksum = subprocess.check_output(["shasum", "-a", "256", archive], cwd=directory)
            (directory / (archive + ".sha256")).write_bytes(checksum)
        mock_bin = self.root / "bin"
        mock_bin.mkdir()
        mock = mock_bin / "gh"
        mock.write_text('#!/bin/bash\nprintf "%s\\n" "$@" > "$GH_CAPTURE"\n')
        mock.chmod(0o755)
        self.capture = self.root / "gh-arguments.txt"
        env = dict(os.environ, PATH=str(mock_bin) + os.pathsep + os.environ["PATH"],
                   GH_CAPTURE=str(self.capture))
        return artifacts, env

    def test_publish_passes_exact_packages_and_verify_tag(self):
        artifacts, env = self.prepare_publish()
        result = self.run_script("publish-release.sh", "v0.1.0", str(artifacts), env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        args = self.capture.read_text().splitlines()
        self.assertEqual(args[:3], ["release", "create", "v0.1.0"])
        for arch in ("arm64", "x86_64"):
            archive = artifacts / ("package-" + arch) / ("TileRudder-" + arch + ".zip")
            self.assertIn(str(archive), args)
            self.assertIn(str(archive) + ".sha256", args)
        self.assertIn("--verify-tag", args)
        self.assertIn("--generate-notes", args)
        self.assertNotIn("--clobber", args)

    def test_missing_architecture_blocks_publish(self):
        artifacts, env = self.prepare_publish()
        shutil.rmtree(artifacts / "package-x86_64")
        self.assertNotEqual(self.run_script("publish-release.sh", "v0.1.0", str(artifacts), env=env).returncode, 0)
        self.assertFalse(self.capture.exists())

    def test_corrupt_package_blocks_publish(self):
        artifacts, env = self.prepare_publish()
        (artifacts / "package-arm64" / "TileRudder-arm64.zip").write_bytes(b"corrupted")
        self.assertNotEqual(self.run_script("publish-release.sh", "v0.1.0", str(artifacts), env=env).returncode, 0)
        self.assertFalse(self.capture.exists())

    def test_invalid_tag_blocks_publish(self):
        artifacts, env = self.prepare_publish()
        self.assertNotEqual(self.run_script("publish-release.sh", "v0.1.0-rc.1", str(artifacts), env=env).returncode, 0)
        self.assertFalse(self.capture.exists())


if __name__ == "__main__":
    unittest.main()
