"""Regression tests for the isolated official-bot dependency bootstrap."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "lib"))

import auto_install  # noqa: E402


class OfficialBotBootstrapTests(unittest.TestCase):
    def test_temp_paths_keep_download_cache_and_logs_under_temp(self):
        with tempfile.TemporaryDirectory() as temp:
            paths = auto_install.runtime_temp_paths(temp)
            for name in ("downloads", "cache", "logs"):
                self.assertEqual(paths[name].parent, paths["root"])
                self.assertTrue(str(paths[name]).startswith(str(Path(temp))))

    def test_prepare_temp_environment_does_not_nest_temp_root(self):
        import os
        import tempfile
        from unittest.mock import patch

        original_tempdir = tempfile.tempdir
        try:
            with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ, {}, clear=False):
                os.environ.pop("BADGEMAXXER_TEMP_ROOT", None)
                paths = auto_install.prepare_runtime_temp_environment(temp)
                self.assertEqual(os.environ["TEMP"], str(paths["root"]))
                self.assertEqual(os.environ["BADGEMAXXER_TEMP_ROOT"], str(paths["root"]))
                self.assertEqual(
                    auto_install.runtime_temp_paths()["root"],
                    paths["root"],
                )
                self.assertTrue(str(Path(os.environ["PIP_CACHE_DIR"])).startswith(str(paths["root"])))
                self.assertTrue(str(Path(os.environ["npm_config_cache"])).startswith(str(paths["root"])))
        finally:
            tempfile.tempdir = original_tempdir

    def test_path_merge_is_case_insensitive_and_deduplicates(self):
        merged = auto_install.merge_path_entries(
            r"C:\Windows\System32;C:\Tools",
            [r"c:\tools", r"C:\BadgeMaxxer\node", r"C:\Windows\System32"],
            pathsep=";",
            case_insensitive=True,
        )
        self.assertEqual(
            merged,
            r"C:\Windows\System32;C:\Tools;C:\BadgeMaxxer\node",
        )

    def test_path_merge_preserves_existing_entries(self):
        merged = auto_install.merge_path_entries(
            "/usr/bin:/bin",
            ["/opt/node/bin", "/usr/bin"],
            pathsep=":",
            case_insensitive=False,
        )
        self.assertEqual(merged, "/usr/bin:/bin:/opt/node/bin")

    def test_zip_member_validation_rejects_traversal_and_absolute_paths(self):
        for value in ("../escape.exe", "/rooted/file", "C:/Windows/file.exe", "folder/../../escape"):
            with self.subTest(value=value):
                with self.assertRaises(ValueError):
                    auto_install._safe_zip_member(value)

    def test_zip_member_validation_accepts_normal_relative_path(self):
        member = auto_install._safe_zip_member("node-v24.24.0-win-x64/node.exe")
        self.assertEqual(member.as_posix(), "node-v24.24.0-win-x64/node.exe")

    def test_official_bot_runtime_versions_are_pinned_to_verified_archives(self):
        self.assertEqual(auto_install.OFFICIAL_BOT_NODE_VERSION, "24.24.0")
        self.assertEqual(set(auto_install.OFFICIAL_BOT_NODE_SHA256), {"x64", "arm64"})
        self.assertEqual(len(auto_install.OFFICIAL_BOT_FFMPEG_SHA256), 64)
        self.assertGreaterEqual(auto_install.OFFICIAL_BOT_NODE_MIN, (24, 17))


if __name__ == "__main__":
    unittest.main()
