"""The band's pending-updates probe (config/quickshell/hwe/updates.py)."""
import json
from types import SimpleNamespace


def completed(stdout="", stderr="", code=0):
    return SimpleNamespace(stdout=stdout, stderr=stderr, returncode=code)


def test_parse_checkupdates_reads_only_update_rows(updates):
    text = "linux 6.1 -> 6.2\nnot an update\nfirefox 100.0 -> 101.0\n"
    assert updates.parse_checkupdates(text) == [
        ("linux", "6.1", "6.2"), ("firefox", "100.0", "101.0"),
    ]


def test_parse_apt_reads_upgrades_with_installed_versions(updates):
    text = (
        "Reading package lists...\n"
        "Inst linux-image [6.1] (6.2 Ubuntu:26.04/stable [amd64])\n"
        "Inst new-dependency (1.0 Ubuntu:26.04/stable [amd64])\n"
        "Conf linux-image (6.2 Ubuntu:26.04/stable [amd64])\n"
    )
    assert updates.parse_apt(text) == [("linux-image", "6.1", "6.2")]


def test_arch_collection_uses_checkupdates_without_sync_flags(updates):
    calls = []

    def run(cmd, **kwargs):
        calls.append((cmd, kwargs))
        return completed("hyprland 1.0 -> 1.1\n")

    updates = updates.collect(run=run, which=lambda name: "/usr/bin/checkupdates")
    assert updates == [("hyprland", "1.0", "1.1")]
    assert calls[0][0] == ["checkupdates", "--nocolor"]
    assert calls[0][1]["check"] is False


def test_checkupdates_exit_two_means_no_updates(updates):
    updates = updates.collect(
        run=lambda *args, **kwargs: completed(code=2),
        which=lambda name: "/usr/bin/checkupdates",
    )
    assert updates == []


def test_ubuntu_collection_is_a_read_only_simulation(updates):
    calls = []

    def run(cmd, **kwargs):
        calls.append(cmd)
        return completed("Inst bash [5.2] (5.3 Ubuntu:26.04 [amd64])\n")

    updates = updates.collect(
        run=run, which=lambda name: "/usr/bin/apt-get" if name == "apt-get" else None
    )
    assert updates == [("bash", "5.2", "5.3")]
    assert calls == [["apt-get", "-s", "upgrade"]]


def test_zero_updates_leave_the_band_quiet(updates):
    assert updates.payload([])["count"] == 0


def test_the_count_is_the_number_of_packages(updates):
    result = updates.payload([("a&b", "1", "2"), ("c<d", "3", "4")])
    assert result == {"count": 2, "packages": ["a&b", "c<d"]}


def test_a_failed_check_keeps_the_band_quiet_and_says_why(
    updates, monkeypatch, capsys, tmp_path,
):
    def fail():
        raise RuntimeError("mirror unavailable")

    monkeypatch.setattr(updates, "state_path", lambda: tmp_path / "updates.json")
    monkeypatch.setattr(updates, "collect", fail)
    assert updates.main() == 0
    result = json.loads(capsys.readouterr().out)
    assert result["count"] == 0
    assert "mirror unavailable" in result["error"]


def test_poll_reuses_the_cached_result_for_an_hour(updates, monkeypatch, capsys, tmp_path):
    checks = []

    monkeypatch.setattr(updates, "state_path", lambda: tmp_path / "updates.json")
    monkeypatch.setattr(updates, "package_database_stamp", lambda: (("db", 1),))
    monkeypatch.setattr(updates, "collect", lambda: checks.append("check") or [("a", "1", "2")])
    monkeypatch.setattr(updates.time, "time", lambda: 100.0)
    updates.main()
    monkeypatch.setattr(updates.time, "time", lambda: 100.0 + updates.CHECK_INTERVAL - 1)
    updates.main()
    assert checks == ["check"]
    assert len(capsys.readouterr().out.splitlines()) == 2

    monkeypatch.setattr(updates.time, "time", lambda: 100.0 + updates.CHECK_INTERVAL)
    updates.main()
    assert checks == ["check", "check"]


def test_poll_rechecks_as_soon_as_the_package_database_changes(
    updates, monkeypatch, capsys, tmp_path,
):
    checks = []
    stamp = {"value": ("db", 1)}

    monkeypatch.setattr(updates, "state_path", lambda: tmp_path / "updates.json")
    monkeypatch.setattr(updates, "package_database_stamp", lambda: (stamp["value"],))
    monkeypatch.setattr(updates, "collect", lambda: checks.append("check") or [])
    monkeypatch.setattr(updates.time, "time", lambda: 100.0)
    updates.main()
    updates.main()
    assert checks == ["check"]

    stamp["value"] = ("db", 2)
    updates.main()
    assert checks == ["check", "check"]
    assert len(capsys.readouterr().out.splitlines()) == 3


def test_package_database_stamp_uses_file_mtime(updates, tmp_path):
    database = tmp_path / "status"
    database.write_text("installed")
    assert updates.package_database_stamp((database,)) == (
        (str(database), database.stat().st_mtime_ns),
    )
