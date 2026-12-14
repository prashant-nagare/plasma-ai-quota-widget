"""Unit tests for contents/scripts/fetch_quota.py."""

from __future__ import annotations

import importlib.util
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPT_PATH = Path(__file__).resolve().parents[1] / "contents" / "scripts" / "fetch_quota.py"
SPEC = importlib.util.spec_from_file_location("fetch_quota", SCRIPT_PATH)
assert SPEC and SPEC.loader
fetch_quota = importlib.util.module_from_spec(SPEC)
sys.modules["fetch_quota"] = fetch_quota
SPEC.loader.exec_module(fetch_quota)


class FetchQuotaTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = tempfile.TemporaryDirectory()
        self.env_patch = mock.patch.dict(
            os.environ, {"PLASMA_AI_QUOTA_CACHE_DIR": self.tmp_dir.name}
        )
        self.env_patch.start()

    def tearDown(self) -> None:
        self.env_patch.stop()
        self.tmp_dir.cleanup()

    def test_normalize_antigravity(self) -> None:
        raw = {
            "status": "SUCCESS",
            "command": {
                "data": {
                    "groups": [
                        {
                            "name": "Gemini Models",
                            "description": "Models within this group: Gemini 4 Neon, Gemini 4 Carbon",
                            "buckets": [
                                {
                                    "id": "gemini-5h",
                                    "name": "Five Hour Limit Remaining",
                                    "window": "5h",
                                    "remaining_fraction": 0.916,
                                    "reset_time": "2026-12-20T16:15:11Z",
                                }
                            ],
                        }
                    ]
                }
            },
        }
        groups = fetch_quota.normalize_antigravity(raw)
        self.assertEqual(len(groups), 1)
        self.assertEqual(groups[0]["short_name"], "Gemini")
        self.assertEqual(groups[0]["models_summary"], "Gemini 4 Neon, Gemini 4 Carbon")
        self.assertEqual(groups[0]["buckets"][0]["percent"], 92)

    def test_normalize_openrouter(self) -> None:
        raw = {"data": {"limit": 20.0, "usage": 5.0, "limit_remaining": 15.0}}
        groups = fetch_quota.normalize_openrouter(raw)
        self.assertEqual(groups[0]["name"], "OpenRouter")
        self.assertEqual(groups[0]["buckets"][0]["window"], "credit")
        self.assertEqual(groups[0]["buckets"][0]["percent"], 75)
        self.assertIn("$15.00 / $20.00", groups[0]["models_summary"])

    def test_normalize_custom_shorthand_and_groups(self) -> None:
        shorthand = {"percent": 42.4, "window": "daily", "reset_time": "2026-12-15T00:00:00Z"}
        groups = fetch_quota.normalize_custom_payload(shorthand, "Claude Code")
        self.assertEqual(groups[0]["name"], "Claude Code")
        self.assertEqual(groups[0]["buckets"][0]["percent"], 42)
        self.assertEqual(groups[0]["buckets"][0]["window"], "daily")

        full = {
            "groups": [
                {
                    "name": "Codex",
                    "models_summary": "GPT-5.2-Codex",
                    "buckets": [{"id": "codex-5h", "window": "5h", "percent": 88}],
                }
            ]
        }
        groups_full = fetch_quota.normalize_custom_payload(full, "Ignored")
        self.assertEqual(groups_full[0]["name"], "Codex")
        self.assertEqual(groups_full[0]["buckets"][0]["percent"], 88)

    def test_history_and_pace_states(self) -> None:
        now = 1_800_000_000_000
        reset_iso = "2027-01-15T08:00:00Z"  # far after now? compute exact iso
        reset_ms = now + 3 * 3600 * 1000
        import datetime as dt

        reset_iso = dt.datetime.fromtimestamp(reset_ms / 1000.0, tz=dt.timezone.utc).isoformat()

        # Fast burn: dropped 40% in 30 minutes -> 60% left => ~45m at pace (< 3h reset)
        fast_pts = [
            {"t": now - 30 * 60 * 1000, "p": 100},
            {"t": now, "p": 60},
        ]
        pace_fast = fetch_quota.compute_pace(
            fast_pts, {"window": "5h", "percent": 60, "reset_time": reset_iso}, now
        )
        self.assertEqual(pace_fast["status"], "fast")
        self.assertIn("at pace", pace_fast["label"])

        # Slow burn: dropped 5% in 2 hours -> 95% left => ~38h (> 3h reset) -> On pace
        ok_pts = [
            {"t": now - 2 * 3600 * 1000, "p": 100},
            {"t": now, "p": 95},
        ]
        pace_ok = fetch_quota.compute_pace(
            ok_pts, {"window": "5h", "percent": 95, "reset_time": reset_iso}, now
        )
        self.assertEqual(pace_ok["status"], "ok")
        self.assertEqual(pace_ok["label"], "On pace")

        # Exhausted
        pace_zero = fetch_quota.compute_pace(
            ok_pts, {"window": "5h", "percent": 0, "reset_time": reset_iso}, now
        )
        self.assertEqual(pace_zero["status"], "exhausted")

        # Upward reset jump resets burn baseline
        reset_jump_pts = [
            {"t": now - 3600 * 1000, "p": 20},
            {"t": now - 1800 * 1000, "p": 98},
            {"t": now, "p": 96},
        ]
        pace_reset = fetch_quota.compute_pace(
            reset_jump_pts, {"window": "5h", "percent": 96, "reset_time": reset_iso}, now
        )
        self.assertEqual(pace_reset["status"], "ok")

    def test_notifications_deduplicate_and_reset(self) -> None:
        groups_warn = [
            {
                "short_name": "Gemini",
                "buckets": [
                    {
                        "id": "g-5h",
                        "name": "5-Hour",
                        "percent": 20,
                        "reset_time": "2026-12-15T00:00:00Z",
                        "pace": {"status": "fast", "label": "~45m at pace"},
                    }
                ],
            }
        ]

        with mock.patch.object(fetch_quota.shutil, "which", return_value="/usr/bin/notify-send"), mock.patch.object(
            fetch_quota.subprocess, "run"
        ) as mock_run:
            # First crossing into warning -> notifies once
            fetch_quota.maybe_send_notifications(groups_warn, 25, 10, True, True)
            self.assertEqual(mock_run.call_count, 1)

            # Second poll still at warning -> suppressed
            fetch_quota.maybe_send_notifications(groups_warn, 25, 10, True, True)
            self.assertEqual(mock_run.call_count, 1)

            # Escalate to critical -> notifies once with critical urgency
            groups_warn[0]["buckets"][0]["percent"] = 8
            fetch_quota.maybe_send_notifications(groups_warn, 25, 10, True, True)
            self.assertEqual(mock_run.call_count, 2)
            self.assertIn("--urgency=critical", mock_run.call_args[0][0])

            # New reset_time -> clears state, then notifies again on fresh drop
            groups_warn[0]["buckets"][0]["reset_time"] = "2026-12-15T05:00:00Z"
            groups_warn[0]["buckets"][0]["percent"] = 22
            fetch_quota.maybe_send_notifications(groups_warn, 25, 10, True, True)
            self.assertEqual(mock_run.call_count, 3)

    def test_update_history_persists_points(self) -> None:
        groups = [{"name": "Gemini Models", "buckets": [{"id": "g-5h", "window": "5h", "percent": 85}]}]
        fetch_quota.update_history_and_pace(groups, 1_800_000_000_000)
        fetch_quota.update_history_and_pace(
            [{"name": "Gemini Models", "buckets": [{"id": "g-5h", "window": "5h", "percent": 80}]}],
            1_800_000_300_000,
        )
        history_file = Path(self.tmp_dir.name) / "history.json"
        self.assertTrue(history_file.exists())
        saved = json.loads(history_file.read_text(encoding="utf-8"))
        self.assertEqual([pt["p"] for pt in saved["buckets"]["g-5h"]], [85, 80])


if __name__ == "__main__":
    unittest.main()
