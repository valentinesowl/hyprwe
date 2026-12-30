"""Exercise the CLI in a real pseudo-terminal, without a desktop session."""

import os
import pty
import select
import signal
import subprocess
import termios
import time

import pytest


def test_demo_help(repo):
    result = subprocess.run([repo / "bin/hwe", "demo", "--help"], capture_output=True, check=True)
    assert b"hwe demo" in result.stderr
    assert b"Ctrl+C" in result.stderr


def test_demo_requires_terminal(repo):
    result = subprocess.run([repo / "bin/hwe", "demo"], input=b"", capture_output=True)
    assert result.returncode != 0
    assert b"interactive terminal" in result.stderr
    assert not result.stdout


def read_until(fd, marker, count=1):
    data = bytearray()
    deadline = time.monotonic() + 5
    while data.count(marker) < count:
        remaining = deadline - time.monotonic()
        if remaining <= 0 or not select.select([fd], [], [], remaining)[0]:
            pytest.fail(f"missing {marker!r} in terminal output starting with {data[:200]!r}")
        data.extend(os.read(fd, 8192))
    return data


@pytest.mark.parametrize("interrupt", [False, True])
def test_demo_animation_and_exit(repo, tmp_path, interrupt):
    marker = tmp_path / "current"
    marker.write_text("neon\n")
    env = {"HOME": str(tmp_path), "PATH": os.environ["PATH"], "HWE_THEME_CURRENT": str(marker)}
    master, slave = pty.openpty()
    try:
        termios.tcsetwinsize(slave, (30, 80))
        before = termios.tcgetattr(slave)
        with subprocess.Popen(
            [repo / "bin/hwe", "demo"], env=env, stdin=slave, stdout=slave, stderr=slave
        ) as process:
            try:
                # The start of row 12 marks each new frame at this size.
                frame = b"\033[12;2H"
                data = read_until(master, frame, count=3)
                header, first, second, *_ = data.split(frame)
                assert b"\033[?1049h" in header
                assert "Neon  ·  #ff2975  ·  #00e5ff".encode() in header
                assert first != second
                termios.tcsetwinsize(slave, (9, 25))
                read_until(master, b"hyprwe")
                if interrupt:
                    process.send_signal(signal.SIGINT)
                else:
                    os.write(master, b"q")
                output = read_until(master, b"\033[?1049l")
                assert b"\033[?25h" in output
                assert process.wait(timeout=5) == 0
                assert termios.tcgetattr(slave) == before
            finally:
                if process.poll() is None:
                    process.kill()
    finally:
        os.close(slave)
        os.close(master)
