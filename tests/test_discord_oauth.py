""""Tests for the documented Discord OAuth2 read-only profile flow."""

import json
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit

import BadgeMaxxer as app


class DiscordOAuthProfileTests(unittest.TestCase):
    def test_authorization_url_requests_identify_with_pkce_and_state(self):
        url = app.build_discord_oauth_authorization_url(
            "123456789012345678",
            "http://127.0.0.1:8765/callback",
            "state-value",
            "verifier-value-that-is-long-enough-for-pkce",
        )
        params = parse_qs(urlsplit(url).query)
        self.assertEqual(params["response_type"], ["code"])
        self.assertEqual(params["client_id"], ["123456789012345678"])
        self.assertEqual(params["scope"], ["identify"])
        self.assertEqual(params["state"], ["state-value"])
        self.assertEqual(params["code_challenge_method"], ["S256"])
        self.assertEqual(len(params["code_challenge"][0]), 43)

    def test_profile_request_uses_bearer_and_documented_current_user_route(self):
        payload = {"id": "123", "username": "example", "global_name": "Example"}

        class Response:
            status = 200
            def __enter__(self): return self
            def __exit__(self, *_args): return False
            def read(self): return json.dumps(payload).encode("utf-8")

        with patch.object(app.urllib.request, "urlopen", return_value=Response()) as urlopen:
            result = app.fetch_discord_oauth_profile("oauth-access-token")

        self.assertEqual(result["id"], "123")
        request = urlopen.call_args.args[0]
        self.assertTrue(request.full_url.endswith("/api/v10/users/@me"))
        self.assertEqual(request.get_header("Authorization"), "Bearer oauth-access-token")

    def test_http_401_message_explains_oauth_reauthorization_without_echoing_credentials(self):
        message = app.discord_http_error_message(
            401, b'{"message":"Unauthorized"}', "profile lookup"
        )
        self.assertIn("401", message)
        self.assertIn("reauthorize", message.lower())
        self.assertNotIn("access-token", message)

    def test_refresh_response_requires_bearer_access_token_and_identify_scope(self):
        with self.assertRaises(app.DiscordOAuthError):
            app.validate_discord_oauth_token_response({
                "access_token": "abc", "token_type": "Bearer", "expires_in": 3600,
                "refresh_token": "refresh", "scope": "guilds",
            })

    def test_session_restore_includes_encrypted_oauth_fields(self):
        self.assertIn("discord_oauth_access_token", app.SECRET_FIELDS)
        self.assertIn("discord_oauth_refresh_token", app.SECRET_FIELDS)


if __name__ == "__main__":
    unittest.main()
