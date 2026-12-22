"""Tests for the isolated Node.js/FFmpeg runtime-tool bootstrap."""

from __future__ import annotations

import os
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "lib"))

import auto_install  # noqa: E402


class RuntimeToolBootstrapTests(unittest.TestCase):
    def test_temp_paths_are_isolated_under_temp_root(self):
        with tempfile.TemporaryDirectory() as temp:
            paths = auto_install.runtime_temp_paths(temp)
            self.assertEqual(paths["root"], Path(temp) / "BadgeMaxxer" / "runtime-tools")
            for name in ("downloads", "cache", "logs"):
                self.assertEqual(paths[name].parent, paths["root"])

    def test_prepare_temp_environment_does_not_nest_temp_root(self):
        import tempfile as tempfile_module
        from unittest.mock import patch

        original_tempdir = tempfile_module.tempdir
        try:
            with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ, {}, clear=False):
                os.environ.pop("BADGEMAXXER_TEMP_ROOT", None)
                paths = auto_install.prepare_runtime_temp_environment(temp)
                self.assertEqual(os.environ["TEMP"], str(paths["root"]))
                self.assertEqual(os.environ["BADGEMAXXER_TEMP_ROOT"], str(paths["root"]))
                self.assertEqual(auto_install.runtime_temp_paths()["root"], paths["root"])
                self.assertTrue(
                    Path(os.environ["PIP_CACHE_DIR"]).is_relative_to(paths["root"])
                )
        finally:
            tempfile_module.tempdir = original_tempdir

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

    def test_pinned_runtime_archives_have_expected_integrity_metadata(self):
        self.assertEqual(auto_install.RUNTIME_NODE_VERSION, "24.24.0")
        self.assertEqual(set(auto_install.RUNTIME_NODE_SHA256), {"x64", "arm64"})
        self.assertEqual(len(auto_install.RUNTIME_FFMPEG_SHA256), 64)
        self.assertGreaterEqual(auto_install.RUNTIME_NODE_MIN, (24, 17))

    def test_generic_bootstrap_has_no_discord_or_bot_runtime_dependencies(self):
        source = (ROOT / "lib" / "auto_install.py").read_text(encoding="utf-8").lower()
        self.assertNotIn("discord.js", source)
        self.assertNotIn("official-bot", source)
        self.assertNotIn("ensure_official_bot_runtime", source)
        self.assertIn("def ensure_runtime_tools(", source)


if __name__ == "__main__":
    unittest.main()
