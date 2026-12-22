"""Regression tests for restoring saved Discord and GitHub credentials."""

import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import BadgeMaxxer as app


class SessionRestoreTests(unittest.TestCase):
    def test_restore_loads_saved_discord_and_github_credentials(self) -> None:
        payload = {
            "token": "saved-discord-token",
            "github_user": "saved-github-user",
            "github_token": "saved-github-token",
            "cookie": "saved-cookie",
        }

        with tempfile.TemporaryDirectory() as directory:
            session_file = Path(directory) / "session.json"
            session_file.write_text(json.dumps(payload), encoding="utf-8")

            with patch.object(app, "STATE_STORAGE_PATH", session_file), \
                    patch.object(app.secret_store, "available", return_value=False), \
                    patch.object(app.secret_store, "reveal", side_effect=lambda _name, value: value):
                state = app.AccountSessionState.restore()

        self.assertEqual(state.token, "saved-discord-token")
        self.assertEqual(state.github_user, "saved-github-user")
        self.assertEqual(state.github_token, "saved-github-token")
        self.assertEqual(state.cookie, "saved-cookie")


if __name__ == "__main__":
    unittest.main()
