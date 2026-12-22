"""Regression tests for restoring saved Discord and GitHub credentials."""

import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch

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

        # A restored, valid GitHub authorization must be used instead of prompting again.
        controller = app.ApplicationController.__new__(app.ApplicationController)
        controller.state = state
        controller.terminal = MagicMock()
        with patch.object(app, "check_star", return_value=(True, 204)), \
                patch.object(app, "check_follow", return_value=(True, "saved-github-user", 204)), \
                patch.object(app, "github_device_login") as device_login:
            self.assertTrue(controller._star_gate(quiet=True))
            device_login.assert_not_called()


if __name__ == "__main__":
    unittest.main()
