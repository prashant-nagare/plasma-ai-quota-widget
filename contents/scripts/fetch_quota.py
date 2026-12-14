#!/usr/bin/env python3
"""Fetch and normalize Antigravity AI quota data with local caching."""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import time
from pathlib import Path
from typing import Any

CACHE_PATH = Path.home() / ".cache" / "plasma-ai-quota" / "state.json"


def build_env() -> dict[str, str]:
    """Return process environment with user-local binary paths prepended."""
    env = os.environ.copy()
    home = str(Path.home())
    extra_paths = [
        os.path.join(home, ".local", "bin"),
        "/usr/local/bin",
    ]
    current_path = env.get("PATH", "")
    parts = [p for p in current_path.split(os.pathsep) if p]
    merged = extra_paths + [p for p in parts if p not in extra_paths]
    env["PATH"] = os.pathsep.join(merged)
    return env


def read_cache() -> dict[str, Any] | None:
    """Load the last valid cached quota snapshot if present."""
    if not CACHE_PATH.exists():
        return None
    try:
        data = json.loads(CACHE_PATH.read_text(encoding="utf-8"))
        if isinstance(data, dict) and isinstance(data.get("groups"), list):
            return data
    except (OSError, ValueError):
        return None
    return None


def write_cache(payload: dict[str, Any]) -> None:
    """Atomically write normalized quota payload to cache."""
    CACHE_PATH.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = CACHE_PATH.with_suffix(".json.tmp")
    tmp_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
    os.replace(tmp_path, CACHE_PATH)


def extract_json_object(raw_stdout: str) -> dict[str, Any]:
    """Parse JSON from stdout, scanning lines if non-JSON prefix lines appear."""
    text = raw_stdout.strip()
    if not text:
        raise ValueError("Empty output from CLI")
    try:
        parsed = json.loads(text)
        if isinstance(parsed, dict):
            return parsed
    except ValueError:
        pass

    for line in reversed(text.splitlines()):
        candidate = line.strip()
        if candidate.startswith("{") and candidate.endswith("}"):
            try:
                parsed = json.loads(candidate)
                if isinstance(parsed, dict):
                    return parsed
            except ValueError:
                continue
    raise ValueError("Invalid JSON output from CLI")


def shorten_group_name(name: str) -> str:
    """Produce a concise macOS-friendly group label."""
    lower = name.lower()
    if lower.startswith("gemini"):
        return "Gemini"
    if lower.startswith("claude"):
        return "Claude & GPT"
    return name


def strip_models_prefix(description: str) -> str:
    """Strip verbose boilerplate prefix from model list description."""
    prefix = "Models within this group:"
    if description.startswith(prefix):
        return description[len(prefix) :].strip()
    return description.strip()


def normalize_payload(raw: dict[str, Any]) -> dict[str, Any]:
    """Transform `agy usage --json` output into a provider-agnostic schema."""
    if raw.get("status") not in (None, "SUCCESS"):
        raise ValueError(str(raw.get("error") or f"CLI status: {raw.get('status')}"))

    command_data = raw.get("command", {}).get("data", {})
    raw_groups = command_data.get("groups")
    if not isinstance(raw_groups, list):
        raise ValueError("Missing quota groups in CLI response")

    groups: list[dict[str, Any]] = []
    for raw_group in raw_groups:
        if not isinstance(raw_group, dict):
            continue
        name = str(raw_group.get("name") or "Unknown Group")
        description = str(raw_group.get("description") or "")
        buckets_out: list[dict[str, Any]] = []

        for raw_bucket in raw_group.get("buckets") or []:
            if not isinstance(raw_bucket, dict):
                continue
            fraction = raw_bucket.get("remaining_fraction")
            try:
                fraction_val = max(0.0, min(1.0, float(fraction)))
            except (TypeError, ValueError):
                fraction_val = 0.0
            percent = int(round(fraction_val * 100.0))
            window = str(raw_bucket.get("window") or "")
            buckets_out.append(
                {
                    "id": str(raw_bucket.get("id") or ""),
                    "name": str(raw_bucket.get("name") or ""),
                    "window": window,
                    "percent": percent,
                    "remaining_fraction": fraction_val,
                    "reset_time": str(raw_bucket.get("reset_time") or ""),
                    "description": str(raw_bucket.get("description") or ""),
                }
            )

        groups.append(
            {
                "name": name,
                "short_name": shorten_group_name(name),
                "models_summary": strip_models_prefix(description),
                "buckets": buckets_out,
            }
        )

    return {
        "ok": True,
        "stale": False,
        "from_cache": False,
        "error": "",
        "provider": "antigravity",
        "fetched_at": int(time.time() * 1000),
        "groups": groups,
    }


def error_response(reason: str) -> dict[str, Any]:
    """Return cached data marked stale on error, or an empty error payload."""
    cached = read_cache()
    if cached is not None:
        cached["ok"] = False
        cached["stale"] = True
        cached["from_cache"] = True
        cached["error"] = reason
        return cached
    return {
        "ok": False,
        "stale": False,
        "from_cache": False,
        "error": reason,
        "provider": "antigravity",
        "fetched_at": 0,
        "groups": [],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch AI quota for Plasma widget")
    parser.add_argument("--mode", choices=("fetch", "cache"), default="fetch")
    parser.add_argument("--cmd", default="agy")
    parser.add_argument("--nonce", default="")
    args = parser.parse_args()

    if args.mode == "cache":
        cached = read_cache()
        if cached is not None:
            cached["stale"] = True
            cached["from_cache"] = True
            print(json.dumps(cached, ensure_ascii=False))
        else:
            print(
                json.dumps(
                    {
                        "ok": False,
                        "empty": True,
                        "stale": False,
                        "from_cache": False,
                        "error": "",
                        "provider": "antigravity",
                        "fetched_at": 0,
                        "groups": [],
                    }
                )
            )
        return 0

    env = build_env()
    cmd_input = args.cmd.strip() or "agy"
    cmd_path = (
        cmd_input
        if os.path.sep in cmd_input and os.access(cmd_input, os.X_OK)
        else shutil.which(cmd_input, path=env["PATH"])
    )
    if not cmd_path:
        print(json.dumps(error_response(f"CLI not found: {cmd_input}"), ensure_ascii=False))
        return 0

    try:
        proc = subprocess.run(
            [cmd_path, "usage", "--json"],
            capture_output=True,
            text=True,
            timeout=25,
            env=env,
            check=False,
        )
    except subprocess.TimeoutExpired:
        print(json.dumps(error_response("Quota request timed out"), ensure_ascii=False))
        return 0
    except OSError as exc:
        print(json.dumps(error_response(f"Failed to run {cmd_input}: {exc}"), ensure_ascii=False))
        return 0

    if proc.returncode != 0:
        err_msg = (proc.stderr or proc.stdout or f"Exit code {proc.returncode}").strip().splitlines()
        short_err = err_msg[-1][:140] if err_msg else f"Exit code {proc.returncode}"
        print(json.dumps(error_response(short_err), ensure_ascii=False))
        return 0

    try:
        raw = extract_json_object(proc.stdout)
        normalized = normalize_payload(raw)
        write_cache(normalized)
        print(json.dumps(normalized, ensure_ascii=False))
    except (ValueError, OSError) as exc:
        print(json.dumps(error_response(str(exc)[:140]), ensure_ascii=False))

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
