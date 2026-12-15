"""Regression tests for the multi-account registry in BadgeMaxxer."""

import base64
import io
import json
import unittest
from pathlib import Path
from unittest.mock import patch

import BadgeMaxxer as app


def make_token(account_id: str) -> str:
    prefix = base64.b64encode(account_id.encode("ascii")).decode("ascii").rstrip("=")
    return f"{prefix}.test.signature"


class AccountRegistryTests(unittest.TestCase):
    def test_fetch_account_name_handles_non_object_json_response(self) -> None:
        response = io.BytesIO(b"[]")
        with patch.object(app.urllib.request, "urlopen", return_value=response):
            result = app.fetch_account_name("placeholder-token", "properties")

        self.assertEqual(result, ("", "unexpected Discord response"))

    def test_fetch_account_name_formats_valid_account(self) -> None:
        payload = {"username": "flash", "discriminator": "0"}
        response = io.BytesIO(json.dumps(payload).encode("utf-8"))
        with patch.object(app.urllib.request, "urlopen", return_value=response):
            result = app.fetch_account_name("placeholder-token", "properties")

        self.assertEqual(result, ("flash", ""))

    def test_request_analytics_credential_handles_non_object_json_response(self) -> None:
        response = io.BytesIO(b"[]")
        with patch.object(app.urllib.request, "urlopen", return_value=response):
            with self.assertRaisesRegex(RuntimeError, "unexpected account response"):
                app.request_analytics_credential("placeholder-token", "properties")

    def test_one_failed_account_lookup_does_not_abort_account_listing(self) -> None:
        first_token = make_token("100000000000000001")
        second_token = make_token("100000000000000002")

        def lookup(token: str, _props: str) -> tuple[str, str]:
            if token == first_token:
                raise RuntimeError("simulated malformed API response")
            return "second-account", ""

        with patch.object(app, "account_slots", return_value=[Path("one.json"), Path("two.json")]), \
                patch.object(app, "read_slot_token", side_effect=[first_token, second_token]), \
                patch.object(app, "fetch_account_name", side_effect=lookup):
            accounts = app.list_accounts("properties")

        by_id = {account["id"]: account for account in accounts}
        self.assertEqual(len(accounts), 2)
        self.assertEqual(by_id["100000000000000001"]["problem"], "lookup failed")
        self.assertEqual(by_id["100000000000000002"]["name"], "second-account")


if __name__ == "__main__":
    unittest.main()
