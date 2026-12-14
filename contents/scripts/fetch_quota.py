#!/usr/bin/env python3
"""Fetch and normalize AI agent quota data with history, pace, and notifications."""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import shutil
import subprocess
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

MAX_HISTORY_AGE_MS = 7 * 24 * 3600 * 1000
MAX_HISTORY_POINTS = 200
HISTORY_DEDUPE_MS = 120 * 1000
MAX_DISPLAY_POINTS = 16


def get_cache_dir() -> Path:
    """Return cache directory, honoring PLASMA_AI_QUOTA_CACHE_DIR for tests."""
    override = os.environ.get("PLASMA_AI_QUOTA_CACHE_DIR", "").strip()
    if override:
        return Path(override)
    return Path.home() / ".cache" / "plasma-ai-quota"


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


def read_json_file(path: Path) -> dict[str, Any] | None:
    """Safely load a JSON object from disk."""
    if not path.exists():
        return None
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        if isinstance(data, dict):
            return data
    except (OSError, ValueError):
        return None
    return None


def write_json_atomic(path: Path, payload: dict[str, Any]) -> None:
    """Atomically write JSON object to disk."""
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = path.with_suffix(".json.tmp")
    tmp_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
    os.replace(tmp_path, path)


def read_cache() -> dict[str, Any] | None:
    """Load the last valid cached quota snapshot if present."""
    data = read_json_file(get_cache_dir() / "state.json")
    if data and isinstance(data.get("groups"), list):
        return data
    return None


def write_cache(payload: dict[str, Any]) -> None:
    """Write normalized quota payload to cache."""
    write_json_atomic(get_cache_dir() / "state.json", payload)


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


def parse_iso_ms(iso_str: str) -> int | None:
    """Parse ISO-8601 timestamp into epoch milliseconds."""
    if not iso_str:
        return None
    try:
        text = iso_str.strip()
        if text.endswith("Z"):
            text = text[:-1] + "+00:00"
        parsed = dt.datetime.fromisoformat(text)
        if parsed.tzinfo is None:
            parsed = parsed.replace(tzinfo=dt.timezone.utc)
        return int(parsed.timestamp() * 1000)
    except ValueError:
        return None


def format_duration_short(seconds: float) -> str:
    """Format seconds into concise '~Xh Ym' or '~Xm' duration."""
    total_mins = max(1, int(round(seconds / 60.0)))
    days = total_mins // (24 * 60)
    hours = (total_mins % (24 * 60)) // 60
    mins = total_mins % 60
    if days > 0:
        return f"~{days}d {hours}h"
    if hours > 0:
        return f"~{hours}h {mins}m" if mins > 0 else f"~{hours}h"
    return f"~{mins}m"


def compute_pace(points: list[dict[str, int]], bucket: dict[str, Any], now_ms: int) -> dict[str, str]:
    """Estimate burn-rate pace relative to the bucket reset window."""
    percent = int(bucket.get("percent", 0))
    if percent <= 0:
        return {"status": "exhausted", "label": "Depleted"}

    if len(points) < 2:
        return {"status": "idle", "label": ""}

    window = str(bucket.get("window") or "")
    lookback_ms = 4 * 3600 * 1000 if window == "5h" else 48 * 3600 * 1000
    cutoff = now_ms - lookback_ms
    recent = [pt for pt in points if pt["t"] >= cutoff]
    if len(recent) < 2:
        recent = points[-2:]

    # Trim to the segment after the most recent upward quota reset jump (>= 8%).
    start_idx = 0
    for idx in range(1, len(recent)):
        if recent[idx]["p"] - recent[idx - 1]["p"] >= 8:
            start_idx = idx
    segment = recent[start_idx:]
    if len(segment) < 2:
        return {"status": "idle", "label": ""}

    first = segment[0]
    last = segment[-1]
    elapsed_sec = (last["t"] - first["t"]) / 1000.0
    drop_pct = first["p"] - last["p"]

    if elapsed_sec < 60.0 or drop_pct <= 0:
        return {"status": "ok", "label": "On pace"}

    rate_per_sec = drop_pct / elapsed_sec
    if rate_per_sec <= 0:
        return {"status": "ok", "label": "On pace"}

    sec_to_zero = percent / rate_per_sec
    reset_ms = parse_iso_ms(str(bucket.get("reset_time") or ""))
    if reset_ms is not None:
        sec_to_reset = (reset_ms - now_ms) / 1000.0
        if sec_to_reset > 0 and sec_to_zero < sec_to_reset * 0.9:
            return {"status": "fast", "label": f"{format_duration_short(sec_to_zero)} at pace"}
        return {"status": "ok", "label": "On pace"}

    if sec_to_zero < 24 * 3600:
        return {"status": "fast", "label": f"{format_duration_short(sec_to_zero)} at pace"}
    return {"status": "ok", "label": "On pace"}


def update_history_and_pace(groups: list[dict[str, Any]], now_ms: int) -> None:
    """Persist bucket history and attach `history` + `pace` fields in place."""
    history_path = get_cache_dir() / "history.json"
    raw_history = read_json_file(history_path) or {}
    buckets_store = raw_history.get("buckets")
    if not isinstance(buckets_store, dict):
        buckets_store = {}

    min_ts = now_ms - MAX_HISTORY_AGE_MS
    dirty = False

    for group in groups:
        for bucket in group.get("buckets") or []:
            bid = str(bucket.get("id") or "")
            if not bid:
                bucket["history"] = []
                bucket["pace"] = {"status": "idle", "label": ""}
                continue

            pct = max(0, min(100, int(bucket.get("percent", 0))))
            existing = buckets_store.get(bid)
            pts: list[dict[str, int]] = []
            if isinstance(existing, list):
                for item in existing:
                    if (
                        isinstance(item, dict)
                        and isinstance(item.get("t"), (int, float))
                        and isinstance(item.get("p"), (int, float))
                        and item["t"] >= min_ts
                    ):
                        pts.append({"t": int(item["t"]), "p": int(item["p"])})

            if not pts:
                pts.append({"t": now_ms, "p": pct})
                dirty = True
            else:
                prev = pts[-1]
                if prev["p"] != pct or (now_ms - prev["t"]) >= HISTORY_DEDUPE_MS:
                    pts.append({"t": now_ms, "p": pct})
                    dirty = True

            if len(pts) > MAX_HISTORY_POINTS:
                pts = pts[-MAX_HISTORY_POINTS:]
                dirty = True

            buckets_store[bid] = pts
            bucket["history"] = [pt["p"] for pt in pts[-MAX_DISPLAY_POINTS:]]
            bucket["pace"] = compute_pace(pts, bucket, now_ms)

    if dirty:
        try:
            write_json_atomic(history_path, {"buckets": buckets_store})
        except OSError:
            pass


def attach_cached_history(groups: list[dict[str, Any]], now_ms: int) -> None:
    """Attach stored history/pace when reading from cache without mutating history."""
    raw_history = read_json_file(get_cache_dir() / "history.json") or {}
    buckets_store = raw_history.get("buckets")
    if not isinstance(buckets_store, dict):
        return
    for group in groups:
        for bucket in group.get("buckets") or []:
            bid = str(bucket.get("id") or "")
            pts = buckets_store.get(bid)
            if isinstance(pts, list) and pts:
                valid = [
                    {"t": int(item["t"]), "p": int(item["p"])}
                    for item in pts
                    if isinstance(item, dict)
                    and isinstance(item.get("t"), (int, float))
                    and isinstance(item.get("p"), (int, float))
                ]
                bucket["history"] = [pt["p"] for pt in valid[-MAX_DISPLAY_POINTS:]]
                bucket["pace"] = compute_pace(valid, bucket, now_ms)


def maybe_send_notifications(
    groups: list[dict[str, Any]],
    warn_threshold: int,
    crit_threshold: int,
    notify_warn: bool,
    notify_crit: bool,
) -> None:
    """Send desktop notifications once per threshold crossing until quota resets."""
    state_path = get_cache_dir() / "notify_state.json"
    state = read_json_file(state_path) or {}
    notify_bin = shutil.which("notify-send")
    changed = False

    for group in groups:
        group_name = str(group.get("short_name") or group.get("name") or "AI Quota")
        for bucket in group.get("buckets") or []:
            bid = str(bucket.get("id") or "")
            if not bid:
                continue
            pct = int(bucket.get("percent", 100))
            reset_time = str(bucket.get("reset_time") or "")
            bucket_label = str(bucket.get("name") or bucket.get("window") or "Quota")

            prev_entry = state.get(bid)
            prev_level = "ok"
            prev_reset = ""
            if isinstance(prev_entry, dict):
                prev_level = str(prev_entry.get("level") or "ok")
                prev_reset = str(prev_entry.get("reset_time") or "")

            # Reset notification memory on quota reset or healthy recovery
            if (reset_time and prev_reset and reset_time != prev_reset) or pct > warn_threshold + 2:
                if prev_level != "ok" or prev_reset != reset_time:
                    state[bid] = {"level": "ok", "reset_time": reset_time}
                    changed = True
                prev_level = "ok"

            if pct <= crit_threshold:
                target_level = "critical"
            elif pct <= warn_threshold:
                target_level = "warning"
            else:
                target_level = "ok"

            should_notify = False
            urgency = "normal"
            if target_level == "critical" and prev_level != "critical":
                should_notify = notify_crit
                urgency = "critical"
            elif target_level == "warning" and prev_level == "ok":
                should_notify = notify_warn
                urgency = "normal"

            if target_level != prev_level or prev_reset != reset_time:
                state[bid] = {"level": target_level, "reset_time": reset_time}
                changed = True

            if should_notify and notify_bin:
                title = f"AI Quota Low: {group_name} ({pct}%)"
                pace_label = str((bucket.get("pace") or {}).get("label") or "")
                body_parts = [f"{bucket_label}: {pct}% remaining"]
                if pace_label and pace_label != "On pace":
                    body_parts.append(pace_label)
                try:
                    subprocess.run(
                        [
                            notify_bin,
                            "--app-name=AI Quota",
                            "--icon=view-statistics",
                            f"--urgency={urgency}",
                            title,
                            " · ".join(body_parts),
                        ],
                        capture_output=True,
                        timeout=5,
                        check=False,
                    )
                except OSError:
                    pass

    if changed:
        try:
            write_json_atomic(state_path, state)
        except OSError:
            pass


def normalize_antigravity(raw: dict[str, Any]) -> list[dict[str, Any]]:
    """Transform `agy usage --json` output into normalized group list."""
    if raw.get("status") not in (None, "SUCCESS"):
        raise ValueError(str(raw.get("error") or f"CLI status: {raw.get('status')}"))

    command_data = raw.get("command", {}).get("data", {})
    raw_groups = command_data.get("groups")
    if not isinstance(raw_groups, list):
        raise ValueError("Missing quota groups in agy response")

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
            buckets_out.append(
                {
                    "id": str(raw_bucket.get("id") or ""),
                    "name": str(raw_bucket.get("name") or ""),
                    "window": str(raw_bucket.get("window") or ""),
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
    return groups


def fetch_antigravity(cmd_input: str, env: dict[str, str]) -> list[dict[str, Any]]:
    """Run `agy usage --json` and return normalized groups."""
    cmd_name = cmd_input.strip() or "agy"
    cmd_path = (
        cmd_name
        if os.path.sep in cmd_name and os.access(cmd_name, os.X_OK)
        else shutil.which(cmd_name, path=env["PATH"])
    )
    if not cmd_path:
        raise RuntimeError(f"CLI not found: {cmd_name}")

    try:
        proc = subprocess.run(
            [cmd_path, "usage", "--json"],
            capture_output=True,
            text=True,
            timeout=25,
            env=env,
            check=False,
        )
    except subprocess.TimeoutExpired as exc:
        raise RuntimeError("agy quota request timed out") from exc
    except OSError as exc:
        raise RuntimeError(f"Failed to run {cmd_name}: {exc}") from exc

    if proc.returncode != 0:
        err_lines = (proc.stderr or proc.stdout or f"Exit code {proc.returncode}").strip().splitlines()
        short_err = err_lines[-1][:140] if err_lines else f"Exit code {proc.returncode}"
        raise RuntimeError(short_err)

    raw = extract_json_object(proc.stdout)
    return normalize_antigravity(raw)


def normalize_openrouter(raw: dict[str, Any]) -> list[dict[str, Any]]:
    """Normalize OpenRouter `/api/v1/key` JSON into a group."""
    data = raw.get("data")
    if not isinstance(data, dict):
        raise ValueError("Invalid OpenRouter response")

    limit = data.get("limit")
    usage = float(data.get("usage") or 0.0)
    limit_remaining = data.get("limit_remaining")

    if limit is None:
        summary = f"${usage:.2f} used (no credit cap)"
        percent = 100
        fraction = 1.0
    else:
        limit_val = max(0.0, float(limit))
        if limit_remaining is not None:
            rem_val = max(0.0, float(limit_remaining))
        else:
            rem_val = max(0.0, limit_val - usage)
        fraction = max(0.0, min(1.0, rem_val / limit_val)) if limit_val > 0 else 0.0
        percent = int(round(fraction * 100.0))
        summary = f"${rem_val:.2f} / ${limit_val:.2f} credit remaining"

    return [
        {
            "name": "OpenRouter",
            "short_name": "OpenRouter",
            "models_summary": summary,
            "buckets": [
                {
                    "id": "openrouter-credit",
                    "name": "Credits Remaining",
                    "window": "credit",
                    "percent": percent,
                    "remaining_fraction": fraction,
                    "reset_time": "",
                    "description": summary,
                }
            ],
        }
    ]


def fetch_openrouter(api_key: str) -> list[dict[str, Any]]:
    """Query OpenRouter key quota endpoint."""
    key = api_key.strip() or os.environ.get("OPENROUTER_API_KEY", "").strip()
    if not key:
        raise RuntimeError("OpenRouter API key not configured")

    req = urllib.request.Request(
        "https://openrouter.ai/api/v1/key",
        headers={
            "Authorization": f"Bearer {key}",
            "Accept": "application/json",
            "User-Agent": "plasma-ai-quota-widget/1.1",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            raw = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        raise RuntimeError(f"OpenRouter HTTP {exc.code}") from exc
    except (urllib.error.URLError, TimeoutError, ValueError) as exc:
        raise RuntimeError(f"OpenRouter error: {exc}") from exc

    return normalize_openrouter(raw)


def normalize_custom_payload(raw: dict[str, Any], default_name: str) -> list[dict[str, Any]]:
    """Normalize custom command JSON (`groups` array or single-bucket shorthand)."""
    if isinstance(raw.get("groups"), list):
        out: list[dict[str, Any]] = []
        for idx, group in enumerate(raw["groups"]):
            if not isinstance(group, dict):
                continue
            name = str(group.get("name") or default_name or f"Custom {idx + 1}")
            buckets_out: list[dict[str, Any]] = []
            for b_idx, bucket in enumerate(group.get("buckets") or []):
                if not isinstance(bucket, dict):
                    continue
                pct = max(0, min(100, int(round(float(bucket.get("percent", 0))))))
                window = str(bucket.get("window") or "custom")
                bid = str(bucket.get("id") or f"custom-{idx}-{b_idx}-{window}")
                buckets_out.append(
                    {
                        "id": bid,
                        "name": str(bucket.get("name") or window),
                        "window": window,
                        "percent": pct,
                        "remaining_fraction": pct / 100.0,
                        "reset_time": str(bucket.get("reset_time") or ""),
                        "description": str(bucket.get("description") or ""),
                    }
                )
            out.append(
                {
                    "name": name,
                    "short_name": str(group.get("short_name") or name),
                    "models_summary": str(group.get("models_summary") or ""),
                    "buckets": buckets_out,
                }
            )
        return out

    if "percent" in raw:
        pct = max(0, min(100, int(round(float(raw.get("percent", 0))))))
        window = str(raw.get("window") or "custom")
        name = str(raw.get("name") or default_name or "Custom Agent")
        slug = "".join(ch.lower() if ch.isalnum() else "-" for ch in name).strip("-") or "custom"
        return [
            {
                "name": name,
                "short_name": str(raw.get("short_name") or name),
                "models_summary": str(raw.get("models_summary") or ""),
                "buckets": [
                    {
                        "id": str(raw.get("id") or f"{slug}-{window}"),
                        "name": str(raw.get("bucket_name") or "Remaining"),
                        "window": window,
                        "percent": pct,
                        "remaining_fraction": pct / 100.0,
                        "reset_time": str(raw.get("reset_time") or ""),
                        "description": "",
                    }
                ],
            }
        ]

    raise ValueError("Custom provider JSON must include 'groups' or 'percent'")


def fetch_custom(name: str, shell_cmd: str, env: dict[str, str]) -> list[dict[str, Any]]:
    """Run user-defined shell command returning JSON quota data."""
    cmd_str = shell_cmd.strip()
    if not cmd_str:
        raise RuntimeError("Custom provider command is empty")

    try:
        proc = subprocess.run(
            ["sh", "-c", cmd_str],
            capture_output=True,
            text=True,
            timeout=20,
            env=env,
            check=False,
        )
    except subprocess.TimeoutExpired as exc:
        raise RuntimeError("Custom provider timed out") from exc
    except OSError as exc:
        raise RuntimeError(f"Custom provider failed: {exc}") from exc

    if proc.returncode != 0:
        err_lines = (proc.stderr or proc.stdout or f"Exit code {proc.returncode}").strip().splitlines()
        short_err = err_lines[-1][:120] if err_lines else f"Exit code {proc.returncode}"
        raise RuntimeError(f"Custom: {short_err}")

    raw = extract_json_object(proc.stdout)
    return normalize_custom_payload(raw, name)


def error_response(reason: str) -> dict[str, Any]:
    """Return cached data marked stale on error, or an empty error payload."""
    cached = read_cache()
    if cached is not None:
        cached["ok"] = False
        cached["stale"] = True
        cached["from_cache"] = True
        cached["error"] = reason
        attach_cached_history(cached.get("groups") or [], int(time.time() * 1000))
        return cached
    return {
        "ok": False,
        "stale": False,
        "from_cache": False,
        "error": reason,
        "provider": "multi",
        "fetched_at": 0,
        "groups": [],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch AI quota for Plasma widget")
    parser.add_argument("--mode", choices=("fetch", "cache"), default="fetch")
    parser.add_argument("--cmd", default="agy")
    parser.add_argument("--enable-antigravity", default="1")
    parser.add_argument("--enable-openrouter", default="0")
    parser.add_argument("--openrouter-key", default="")
    parser.add_argument("--enable-custom", default="0")
    parser.add_argument("--custom-name", default="Custom Agent")
    parser.add_argument("--custom-cmd", default="")
    parser.add_argument("--notify", default="0")
    parser.add_argument("--notify-warn", default="1")
    parser.add_argument("--notify-crit", default="1")
    parser.add_argument("--warn", type=int, default=25)
    parser.add_argument("--crit", type=int, default=10)
    parser.add_argument("--nonce", default="")
    args = parser.parse_args()

    now_ms = int(time.time() * 1000)

    if args.mode == "cache":
        cached = read_cache()
        if cached is not None:
            cached["stale"] = True
            cached["from_cache"] = True
            attach_cached_history(cached.get("groups") or [], now_ms)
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
                        "provider": "multi",
                        "fetched_at": 0,
                        "groups": [],
                    }
                )
            )
        return 0

    env = build_env()
    groups: list[dict[str, Any]] = []
    errors: list[str] = []
    providers_used: list[str] = []

    if args.enable_antigravity == "1":
        providers_used.append("antigravity")
        try:
            groups.extend(fetch_antigravity(args.cmd, env))
        except Exception as exc:
            errors.append(str(exc))

    if args.enable_openrouter == "1":
        providers_used.append("openrouter")
        try:
            groups.extend(fetch_openrouter(args.openrouter_key))
        except Exception as exc:
            errors.append(str(exc))

    if args.enable_custom == "1":
        providers_used.append("custom")
        try:
            groups.extend(fetch_custom(args.custom_name, args.custom_cmd, env))
        except Exception as exc:
            errors.append(str(exc))

    if not providers_used:
        print(json.dumps(error_response("No quota providers enabled in settings"), ensure_ascii=False))
        return 0

    if not groups:
        reason = " | ".join(errors) if errors else "No quota data returned"
        print(json.dumps(error_response(reason[:160]), ensure_ascii=False))
        return 0

    update_history_and_pace(groups, now_ms)

    if args.notify == "1":
        maybe_send_notifications(
            groups,
            warn_threshold=args.warn,
            crit_threshold=args.crit,
            notify_warn=(args.notify_warn == "1"),
            notify_crit=(args.notify_crit == "1"),
        )

    payload = {
        "ok": len(errors) == 0,
        "stale": False,
        "from_cache": False,
        "error": ("Partial: " + " | ".join(errors))[:160] if errors else "",
        "provider": "+".join(providers_used),
        "fetched_at": now_ms,
        "groups": groups,
    }
    try:
        write_cache(payload)
    except OSError:
        pass
    print(json.dumps(payload, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
