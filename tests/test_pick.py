"""scripts/pick.py — how every hwe picker asks the desktop shell to choose."""
import json
import os
import stat
import subprocess
import sys

import pytest


def test_rows_are_lines_and_a_picture_follows_a_unit_separator(pick):
    rows = pick.parse_rows("Lock\nNeon\x1f/tmp/neon.png\n")
    assert rows == [{"text": "Lock"}, {"text": "Neon", "icon": "/tmp/neon.png"}]


def test_no_input_means_no_rows(pick):
    assert pick.parse_rows("") == []


def test_a_last_line_without_newline_is_still_a_row(pick):
    assert pick.parse_rows("a\nb") == [{"text": "a"}, {"text": "b"}]


def test_tabs_inside_a_row_survive(pick):
    # cliphist rows are "<id>\t<text>"; the shell hides the id but answers with it
    assert pick.parse_rows("42\thello\n") == [{"text": "42\thello"}]


def test_the_spec_carries_every_choice_explicitly(pick):
    args = pick.parse_args(["--prompt", "Theme", "--mesg", "m", "--look", "themes",
                            "--index", "--current", "1", "--warn"])
    spec = pick.build_spec(args, [{"text": "a"}, {"text": "b"}])
    assert spec["prompt"] == "Theme" and spec["mesg"] == "m" and spec["warn"] is True
    assert spec["look"] == "themes" and spec["index"] is True
    assert spec["input"] is True and spec["list"] is True and spec["custom"] is False
    assert spec["items"][1] == {"text": "b", "current": True}
    assert "current" not in spec["items"][0]


def test_a_current_row_out_of_range_marks_nothing(pick):
    spec = pick.build_spec(pick.parse_args(["--current", "5"]), [{"text": "a"}])
    assert spec["items"] == [{"text": "a"}]


def test_an_unknown_look_is_refused(pick):
    with pytest.raises(SystemExit):
        pick.parse_args(["--look", "rasi"])


def test_the_shell_is_found_by_name_unless_a_path_is_given(pick, monkeypatch):
    monkeypatch.delenv("QS_CONFIG_PATH", raising=False)
    monkeypatch.delenv("QS_CONFIG_NAME", raising=False)
    assert pick.shell_env()["QS_CONFIG_NAME"] == "hwe"
    monkeypatch.setenv("QS_CONFIG_PATH", "/dev/shell")
    assert "QS_CONFIG_NAME" not in pick.shell_env()


# ── the round trip, against a stand-in quickshell ─────────────────────────
# The stand-in answers `ping`, and on `open <spec>` writes the reply the test
# chose into the FIFO the spec names — what the shell's Picker does.
FAKE = """#!/bin/sh
[ "$1 $2 $3" = "ipc call picker" ] || exit 9
case "$4" in
    ping) [ -z "$FAKE_DOWN" ] || exit 1 ;;
    pending) [ -z "$DROP_REPLY" ] && echo true || echo false ;;
    open) if [ -n "$DROP_REPLY" ]; then exit 0; fi
          cp "$5" "$FAKE_SPEC"; stat -c %a "$5" > "$FAKE_SPEC.mode"; reply=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["reply"])' "$5")
          printf '%s' "$FAKE_REPLY" > "$reply" & ;;
    close) ;;
esac
"""


@pytest.fixture
def fake_shell(tmp_path, monkeypatch):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    qs = bin_dir / "quickshell"
    qs.write_text(FAKE)
    qs.chmod(qs.stat().st_mode | stat.S_IEXEC)
    env = dict(os.environ, PATH=f"{bin_dir}:{os.environ['PATH']}",
               XDG_RUNTIME_DIR=str(tmp_path), FAKE_SPEC=str(tmp_path / "seen.json"))
    return env


def run_pick(repo, env, args, stdin="", reply="0\n"):
    env = dict(env, FAKE_REPLY=reply)
    return subprocess.run([sys.executable, "-I", str(repo / "scripts/pick.py"), *args],
                          input=stdin, capture_output=True, text=True, env=env, timeout=20)


def test_a_choice_prints_the_answer(repo, fake_shell, tmp_path):
    r = run_pick(repo, fake_shell, ["--prompt", "Session"], "Lock\nLogout\n", "0\nLogout")
    assert r.returncode == 0 and r.stdout == "Logout\n"
    seen = json.loads((tmp_path / "seen.json").read_text())
    assert [i["text"] for i in seen["items"]] == ["Lock", "Logout"]
    # the FIFO and the spec are gone once answered
    assert not list(tmp_path.glob("hwe-pick-*"))


def test_cancel_exits_one_and_prints_nothing(repo, fake_shell):
    r = run_pick(repo, fake_shell, [], "a\n", "1\n")
    assert r.returncode == 1 and r.stdout == ""


def test_no_shell_exits_two_and_says_how_to_start_it(repo, fake_shell):
    r = run_pick(repo, dict(fake_shell, FAKE_DOWN="1"), [], "a\n")
    assert r.returncode == 2
    assert "hwe shell start" in r.stderr


def test_the_spec_file_is_private(repo, fake_shell, tmp_path):
    # the rows may be clipboard history: the spec must not be readable by others
    run_pick(repo, fake_shell, [], "secret\n", "1\n")
    assert (tmp_path / "seen.json.mode").read_text().strip() == "600"


def test_a_deletable_list_can_ask_to_forget_a_row_or_clear_all(repo, fake_shell):
    r = run_pick(repo, fake_shell, ["--deletable"], "1\ta\n2\tb\n", "10\n2\tb")
    assert r.returncode == 10 and r.stdout == "2\tb\n"
    r = run_pick(repo, fake_shell, ["--deletable"], "1\ta\n", "11\n")
    assert r.returncode == 11 and r.stdout == ""


def test_without_deletable_those_answers_are_a_cancel(repo, fake_shell):
    # only a caller that asked for Del / Shift+Del may be told about them
    for reply in ("10\n2\tb", "11\n"):
        r = run_pick(repo, fake_shell, [], "1\ta\n2\tb\n", reply)
        assert r.returncode == 1 and r.stdout == ""


def test_lost_picker_cleans_up_without_an_answer(repo, fake_shell, tmp_path):
    result = run_pick(repo, dict(fake_shell, DROP_REPLY="1"), [], "one\n")
    assert result.returncode == 2
    assert "dropped" in result.stderr
    assert not list(tmp_path.glob("hwe-pick-*"))


def test_pending_picker_can_wait_across_multiple_polls(pick, monkeypatch, tmp_path):
    fifo = str(tmp_path / "reply")
    os.mkfifo(fifo)
    calls = []

    def pending(path):
        calls.append(path)
        if len(calls) == 2:
            with open(path, "w") as writer:
                writer.write("0\nanswer")
        return True

    monkeypatch.setattr(pick, "pending", pending)
    assert pick.read_reply(fifo) == "0\nanswer"
    assert calls == [fifo, fifo]


def test_theme_scene_preserves_wall_order_and_palette(pick, tmp_path):
    (tmp_path / "theme.toml").write_text(
        '[params]\natmosphere = "neon"\nanim_speed = 0\n[sem]\naccent = "#ff2975"\n'
    )
    paths = ["/tmp/Синий #1.jpg", "/tmp/b%20.png"]
    args = pick.parse_args(["--look", "themes", "--index", "--scene", str(tmp_path), *paths])
    item = pick.build_spec(args, [{"text": "Night"}])["items"][0]
    assert item["scene"] == {
        "sem": {"accent": "#ff2975"}, "atmosphere": "neon", "motion": False, "walls": paths
    }


def test_theme_scene_must_have_one_entry_per_row(pick):
    args = pick.parse_args(["--look", "themes", "--index", "--scene", "/tmp"])
    with pytest.raises(ValueError):
        pick.build_spec(args, [{"text": "A"}, {"text": "B"}])
