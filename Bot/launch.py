#!/usr/bin/env python3
"""Quietly bootstrap and launch the independent official Discord bot."""

from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
BOT_DIR = Path(__file__).resolve().parent
LIB_DIR = ROOT / "lib"

sys.path.insert(0, str(LIB_DIR))

try:
    import auto_install
except ImportError as exc:
    raise SystemExit(
        "BadgeMaxxer dependency bootstrap is missing. Restore lib/auto_install.py."
    ) from exc


def main() -> int:
    if not os.environ.get("BADGEMAXXER_BOT_TOKEN", "").strip():
        print("Set BADGEMAXXER_BOT_TOKEN to the bot token from the Discord Developer Portal.", file=sys.stderr)
        return 2
    if not os.environ.get("BADGEMAXXER_BOT_CLIENT_ID", "").strip():
        print("Set BADGEMAXXER_BOT_CLIENT_ID to the Discord application's numeric Client ID.", file=sys.stderr)
        return 2

    try:
        # The root requirements file contains only core Python dependencies.
        # Optional legacy Watcher libraries are deliberately not installed here.
        auto_install.install_python_requirements(ROOT / "requirements.txt")
        runtime = auto_install.ensure_official_bot_runtime(
            BOT_DIR,
            include_ffmpeg=os.environ.get("BADGEMAXXER_SKIP_FFMPEG", "").strip().lower()
            not in ("1", "true", "yes"),
        )
    except Exception as exc:
        log_dir = auto_install.runtime_temp_paths()["logs"]
        log_dir.mkdir(parents=True, exist_ok=True)
        error_log = log_dir / "bootstrap-error.log"
        with error_log.open("a", encoding="utf-8", errors="replace") as output:
            output.write(f"{type(exc).__name__}: {exc}\n")
        print(
            f"Official bot bootstrap failed. Details: {error_log}",
            file=sys.stderr,
        )
        return 1

    command = [runtime["node"], str(BOT_DIR / "bot.mjs"), *sys.argv[1:]]
    runtime_log = Path(runtime["logs"]) / "official-bot-runtime.log"
    runtime_log.parent.mkdir(parents=True, exist_ok=True)
    try:
        # Keep the bot's normal logs out of the terminal and under TEMP.
        with runtime_log.open("a", encoding="utf-8", errors="replace") as output:
            result = subprocess.run(
                command, cwd=str(BOT_DIR), env=os.environ.copy(),
                stdout=output, stderr=subprocess.STDOUT, check=False,
            )
        return result.returncode
    except OSError as exc:
        print(f"Could not start the official bot: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
