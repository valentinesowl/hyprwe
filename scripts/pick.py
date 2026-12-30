#!/usr/bin/env python3
"""pick.py — ask the user to choose, in the desktop shell's picker (config/quickshell/hwe).

Every hwe picker (center, power, keys, clip, wall pick, theme pick) asks through
this: the rows come on stdin, one per line; a row may carry a picture after a unit
separator (``text\\x1fpath``). The spec goes to the shell over IPC, and the answer
comes back through a FIFO the shell writes once the user has chosen.

    pick.py [--prompt P] [--mesg M] [--warn] [--look LOOK] [--index]
            [--selected N] [--current N] [--custom] [--no-input] [--no-list] [--deletable]

    --look      list (default) · report (wide, read-only) · keys (wide, no query)
                · clip (wider; cliphist ids hidden) · themes / walls (pictures)
    --scene     directory and wallpapers per theme, answer with row:wallpaper indices
    --index     print the chosen row's number instead of its text
    --selected  the row the choice starts on
    --current   the row that is the current one (a quiet dot; the choice starts there)
    --custom    Enter on typed text that matches no row returns that text
    --no-input  no query on the line (the keys are still taken)
    --no-list   a question: only the typed text is returned
    --deletable Del asks to forget the chosen row, Shift+Del to clear them all

Exit: 0 chosen (the answer on stdout), 1 cancelled, 2 the shell is not running;
with --deletable also 10 forget this row (the row on stdout), 11 clear them all.
A second hwe picker opened while one is up closes it (the shell does that): the key
that opened a menu, pressed again, closes it — and the second call exits 1.
"""
import argparse
import contextlib
import json
import os
import re
import select
import signal
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path

SEP = "\x1f"
LOOKS = ("list", "report", "keys", "clip", "themes", "walls")


def shell_env() -> dict:
    """quickshell resolves the config from the environment: -c hwe unless a test or a
    developer points QS_CONFIG_PATH at another copy of the shell."""
    env = dict(os.environ)
    if not env.get("QS_CONFIG_PATH"):
        env.setdefault("QS_CONFIG_NAME", "hwe")
    return env


def ipc(*args: str) -> int:
    try:
        return subprocess.run(
            ["quickshell", "ipc", "call", "picker", *args],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=shell_env(), check=False, timeout=5,
        ).returncode
    except (OSError, subprocess.TimeoutExpired):
        return 127


def pending(fifo: str) -> bool:
    """The same picker must still own our request, even after a shell reload."""
    try:
        result = subprocess.run(
            ["quickshell", "ipc", "call", "picker", "pending", fifo],
            capture_output=True, env=shell_env(), timeout=3, check=False,
        )
    except (OSError, subprocess.TimeoutExpired):
        return False
    if result.returncode:
        # A shell started before this update may only have ping(). Keep its
        # open menu usable until it reloads, while still detecting shutdown.
        return ipc("ping") == 0
    return result.stdout.strip() == b"true"


def read_reply(fifo: str) -> str | None:
    # Linux poll waits for a first writer without blocking the liveness check.
    with open(os.open(fifo, os.O_RDONLY | os.O_NONBLOCK), "rb", buffering=0) as reader:
        poller = select.poll()
        poller.register(reader, select.POLLIN)
        chunks = []
        while True:
            if not poller.poll(2000):
                if pending(fifo):
                    continue
                # A detached writer can still be delivering the answer.
                if not poller.poll(500):
                    return None
            chunk = reader.read(65536)
            if chunk is None:
                continue
            if not chunk:
                return b"".join(chunks).decode("utf-8", "replace")
            chunks.append(chunk)


def parse_rows(raw: str) -> list[dict]:
    if raw == "":
        return []
    lines = raw.split("\n")
    if raw.endswith("\n"):
        lines.pop()
    rows = []
    for line in lines:
        text, _, icon = line.partition(SEP)
        row = {"text": text}
        if icon:
            row["icon"] = icon
        rows.append(row)
    return rows


def build_spec(args: argparse.Namespace, rows: list[dict]) -> dict:
    if args.scene:
        # Older callers have only a preview icon. Keep that protocol usable
        # during an upgrade and for ordinary, non-theme menus.
        if args.look != "themes" or not args.index or len(args.scene) != len(rows):
            raise ValueError("theme scenes require one catalogue entry per indexed theme")
        for row, (directory, *walls) in zip(rows, args.scene, strict=True):
            try:
                with (Path(directory) / "theme.toml").open("rb") as handle:
                    theme = tomllib.load(handle)
            except (OSError, ValueError):
                continue
            params = theme.get("params", {})
            if not isinstance(params, dict) or not isinstance(theme.get("sem"), dict):
                continue
            mood = params.get("atmosphere")
            row["scene"] = {
                "sem": {k: v for k, v in theme["sem"].items() if isinstance(v, str)
                        and re.fullmatch(r"#[a-fA-F0-9]{6}", v)},
                "atmosphere": mood if isinstance(mood, str) else "off",
                "motion": params.get("anim_speed", 1) != 0,
                "walls": walls,
            }
    if args.current is not None and 0 <= args.current < len(rows):
        rows[args.current]["current"] = True
    return {
        "mode": "dmenu",
        "prompt": args.prompt,
        "mesg": args.mesg,
        "warn": args.warn,
        "look": args.look,
        "input": not args.no_input,
        "list": not args.no_list,
        "custom": args.custom,
        "index": args.index,
        "selected": args.selected,
        "deletable": args.deletable,
        "items": rows,
    }


def parse_args(argv: list[str]) -> argparse.Namespace:
    ap = argparse.ArgumentParser(prog="pick.py", add_help=True)
    ap.add_argument("--prompt", default="")
    ap.add_argument("--mesg", default="")
    ap.add_argument("--warn", action="store_true")
    ap.add_argument("--look", choices=LOOKS, default="list")
    ap.add_argument("--scene", action="append", nargs="+", metavar="PATH",
                    help="theme directory followed by its wallpapers, initial choice first")
    ap.add_argument("--index", action="store_true")
    ap.add_argument("--selected", type=int)
    ap.add_argument("--current", type=int)
    ap.add_argument("--custom", action="store_true")
    ap.add_argument("--no-input", action="store_true")
    ap.add_argument("--no-list", action="store_true")
    ap.add_argument("--deletable", action="store_true")
    return ap.parse_args(argv)


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    rows = [] if args.no_list else parse_rows(sys.stdin.buffer.read().decode("utf-8", "replace"))
    try:
        spec = build_spec(args, rows)
    except ValueError as exc:
        sys.stderr.write(f"hwe: {exc}\n")
        return 2

    if ipc("ping") != 0:
        sys.stderr.write("hwe: the desktop shell is not running — start it: hwe shell start\n")
        return 2

    run = os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()
    base = os.path.join(run, f"hwe-pick-{os.getpid()}")
    fifo, path = base + ".fifo", base + ".json"

    def cleanup() -> None:
        for p in (fifo, path):
            with contextlib.suppress(OSError):
                os.unlink(p)

    def gone(*_) -> None:
        ipc("close")
        cleanup()
        sys.exit(1)

    os.mkfifo(fifo, 0o600)
    spec["reply"] = fifo
    with open(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as f:
        json.dump(spec, f, ensure_ascii=False)

    signal.signal(signal.SIGTERM, gone)
    signal.signal(signal.SIGINT, gone)
    try:
        if ipc("open", path) != 0:
            sys.stderr.write("hwe: the desktop shell did not take the picker\n")
            return 2
        reply = read_reply(fifo)
        if reply is None:
            sys.stderr.write("hwe: the desktop shell dropped the picker request\n")
            return 2
    finally:
        cleanup()
    code, _, text = reply.partition("\n")
    code = code.strip()
    if args.deletable and code == "11":
        return 11
    if args.deletable and code == "10":
        sys.stdout.write(text + "\n")
        return 10
    if code != "0":
        return 1
    if text != "":
        sys.stdout.write(text + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
