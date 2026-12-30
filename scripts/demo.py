#!/usr/bin/env python3
"""The hyprwe terminal animation from the desktop gallery."""

import itertools
import os
import re
import select
import signal
import sys
import termios
import time
import tomllib
import tty
from math import cos, exp, sin
from pathlib import Path

LOGO = (
    "█",
    "█     █  █  █▀▀▄  █▀▀  █   █  ▄▀▀▄",
    "█▀▀▄  █  █  █  █  █    █ █ █  █▀▀▀",
    "█  █  ▀▄▄█  █▄▄▀  █    ▀▄▀▄▀  ▀▄▄▀",
    "       ▄▄▀  █",
)
TITLE = "H Y P R L A N D    /    W A Y L A N D"
SWATCHES = ("fg_white", "cyan", "blue", "magenta", "accent", "red", "orange", "yellow", "green")
DOTS = ((1, 2, 4, 64), (8, 16, 32, 128))  # Braille dot masks by column and row
FRAME = 0.042


def colour(rgb):
    r, g, b = rgb
    return f"\033[38;2;{r};{g};{b}m"


def palette(path):
    with path.open("rb") as source:
        theme = tomllib.load(source)
    name = theme["name"]
    sem = theme["sem"]
    if not isinstance(name, str) or not name.isprintable():
        raise ValueError("invalid theme name")
    rgb = {}
    for key in (*SWATCHES, "fg_normal", "fg_bright"):
        if not re.fullmatch(r"#[0-9a-fA-F]{6}", sem[key]):
            raise ValueError(f"invalid colour for {key}")
        rgb[key] = bytes.fromhex(sem[key][1:])

    stops = ("blue", "cyan", "green", "fg_white")
    params = theme.get("params", {})
    if isinstance(params, dict) and params.get("atmosphere") == "neon":
        stops = ("cyan", "blue", "magenta", "accent")
    gradient = []
    for left, right in itertools.pairwise(stops):
        for i in range(85):
            gradient.append(
                colour(
                    int(a + (b - a) * i / 85) for a, b in zip(rgb[left], rgb[right], strict=True)
                )
            )
    gradient.append(colour(rgb[stops[-1]]))
    caption = "  ·  ".join((name, sem["accent"], sem["cyan"]))
    return caption, {k: colour(v) for k, v in rgb.items()}, gradient


def layout(width, height, caption, colours, gradient):
    """Draw the stationary elements once per resize and return the wave area."""
    parts = ["\033[2J"]

    def center(row, text, length):
        parts.append(f"\033[{row};{1 + (width - length) // 2}H{text}")

    if width < 34 or height < 12:
        center(1, colours["accent"] + "hyprwe"[:width], min(6, width))
        top, bottom = 3, height
    else:
        full = height >= 22
        start = 4 if full else 1
        for y, line in enumerate(LOGO):
            text = "".join(gradient[255 * x // 34] + char for x, char in enumerate(line))
            center(start + y, text, 34)
        top = start + len(LOGO) + 1
        if full and width >= len(TITLE):
            center(top, colours["fg_normal"] + TITLE, len(TITLE))
            top += 2
        footer = height - (4 if full else 2)
        bottom = footer - (3 if full else 2)
        size = min(4, (width + 1) // len(SWATCHES) - 1)
        bars = " ".join(colours[key] + "█" * size for key in SWATCHES)
        center(footer, bars, (size + 1) * len(SWATCHES) - 1)
        if len(caption) <= width:
            center(footer + 2, colours["fg_bright"] + caption, len(caption))
    sys.stdout.write("".join(parts))
    return top, max(0, bottom - top + 1)


def wave(width, rows, phase):
    """Plot 18 moving curves at two by four dots per character cell."""
    bits = [bytearray(width) for _ in range(rows)]
    for i in range(18):
        angle = phase + i * 0.16
        peak = 3 + 0.7 * cos(angle)
        for j in range(2 * width):
            x = 3 * j / width
            level = (
                0.44
                + i * 0.025
                - 0.38 * exp(-((x - peak) ** 2))
                - 0.08 * sin(3 * x + angle)
                - 0.065 * cos(5.5 * x - angle)
            )
            y = round(4 * rows * level)
            if 0 <= y < 4 * rows:
                bits[y // 4][j // 2] |= DOTS[j % 2][y % 4]
    return bits


def animate(path):
    caption, colours, gradient = palette(path)
    fd = sys.stdin.fileno()
    saved = termios.tcgetattr(fd)
    size = None
    start = time.monotonic()
    try:
        tty.setcbreak(fd)
        sys.stdout.write("\033[?1049h\033[?25l")
        while True:
            now = time.monotonic()
            width, height = os.get_terminal_size()
            if size != (width, height):
                size = width, height
                top, rows = layout(width, height, caption, colours, gradient)
            if width > 2 and rows:
                bits = wave(width - 2, rows, (now - start) * 0.022 / FRAME)
                for y, line in enumerate(bits):
                    text = "".join(
                        gradient[int(255 * (0.69 * x / len(line) + 0.31 * y / rows))]
                        + chr(0x2800 + dots)
                        if dots
                        else " "
                        for x, dots in enumerate(line)
                    )
                    sys.stdout.write(f"\033[{top + y};2H{text}")
            sys.stdout.flush()
            if select.select([fd], [], [], max(0, now + FRAME - time.monotonic()))[0]:
                key = os.read(fd, 1)
                if key in (b"q", b"Q", b""):
                    return
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, saved)
        sys.stdout.write("\033[0m\033[?25h\033[?1049l")
        sys.stdout.flush()


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    try:
        animate(Path(sys.argv[1]))
    except KeyboardInterrupt:
        pass
    except (OSError, KeyError, TypeError, ValueError) as exc:
        sys.exit(f"hwe demo: {exc}")
