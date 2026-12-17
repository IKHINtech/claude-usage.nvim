#!/usr/bin/env python3
"""An opt-in Claude Code statusLine bridge. No network or credentials."""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import sys
import tempfile
import time

def number(value, maximum=None):
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    if not math.isfinite(value) or value < 0 or (maximum is not None and value > maximum):
        return None
    return value

def obj(value):
    return value if isinstance(value, dict) else {}

def snapshot(data, now=None):
    rates = obj(data.get("rate_limits"))
    result = {"schema": 1, "updated_at": time.time() if now is None else now}
    for key in ("five_hour", "seven_day"):
        rate = obj(rates.get(key))
        pct = number(rate.get("used_percentage"), 100)
        if pct is not None:
            result[key] = {"used_percentage": pct, "resets_at": number(rate.get("resets_at"))}
    context = obj(data.get("context_window"))
    pct = number(context.get("used_percentage"), 100)
    if pct is not None:
        result["context"] = {"used_percentage": pct,
                             "size": number(context.get("context_window_size"))}
    workspace = obj(data.get("workspace"))
    path = workspace.get("project_dir") or workspace.get("current_dir") or data.get("cwd")
    if isinstance(path, str) and path:
        result["workspace"] = os.path.realpath(os.path.expanduser(path))
    model = obj(data.get("model")).get("display_name")
    if isinstance(model, str):
        result["model"] = "".join(c for c in model if c.isprintable())[:100]
    return result

def write_snapshot(directory, data, key):
    directory = Path(directory).expanduser()
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    name = hashlib.sha256(key.encode("utf-8")).hexdigest() + ".json"
    fd, temporary = tempfile.mkstemp(dir=directory, prefix=".snapshot-")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump(data, stream, allow_nan=False)
        os.replace(temporary, directory / name)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cache-dir", required=True)
    parser.add_argument("--profile-id")
    parser.add_argument("--config-dir")
    args = parser.parse_args()
    try:
        raw = sys.stdin.buffer.read(8 * 1024 * 1024 + 1)
        if len(raw) > 8 * 1024 * 1024:
            raise ValueError("payload too large")
        data = json.loads(raw)
        if not isinstance(data, dict):
            raise ValueError("expected object")
        if args.profile_id or args.config_dir:
            if not args.profile_id or not args.config_dir:
                raise ValueError("incomplete profile binding")
            actual = os.path.normcase(os.path.realpath(os.path.expanduser(os.environ.get("CLAUDE_CONFIG_DIR") or "~/.claude")))
            expected = os.path.normcase(os.path.realpath(os.path.expanduser(args.config_dir)))
            if actual != expected:
                print("Claude usage: profile directory mismatch")
                return
        snap = snapshot(data)
        if args.profile_id:
            snap["profile_id"] = args.profile_id
        key = data.get("session_id")
        if not isinstance(key, str) or not key:
            key = snap.get("workspace", "default")
        write_snapshot(args.cache_dir, snap, key)
        parts = []
        for key, label in (("five_hour", "5h"), ("seven_day", "7d"), ("context", "ctx")):
            if key in snap:
                parts.append(f"{label} {snap[key]['used_percentage']:.0f}%")
        print(" | ".join(parts) or "Claude usage: waiting")
    except (ValueError, OSError, TypeError, OverflowError, RecursionError):
        print("Claude usage: unavailable")

if __name__ == "__main__":
    main()
