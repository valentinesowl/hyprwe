import re
import shutil
import subprocess

import pytest


@pytest.mark.skipif(not shutil.which("node"), reason="node is not installed")
def test_answer_only_reaches_the_focused_field(repo):
    source = (repo / "config/quickshell/hwe/shell.qml").read_text()
    field = re.search(r"function fieldNow\(\) \{.*?\n    \}", source, re.S)
    answer = re.search(r"function answer\(\): void \{.*?\}", source)
    assert field and answer
    script = """
        const calls = [];
        const fields = {instances: ["left", "right"].map(name =>
            ({screen: {name}, answer: () => calls.push(name)}))};
        const Hyprland = {focusedMonitor: {name:"right"}};
        const root = {fieldNow};
    """ + field[0] + "\n" + answer[0].replace(": void", "") + """
        answer();
        require("assert").deepStrictEqual(calls, ["right"]);
    """
    subprocess.run(["node", "-e", script], check=True)


@pytest.mark.skipif(not shutil.which("node"), reason="node is not installed")
def test_focus_light_moves_only_for_the_six_opted_in_profiles(repo):
    root = repo / "config/quickshell/hwe"
    air = (root / "Atmosphere.js").read_text().removeprefix(".pragma library")
    field = (root / "Field.qml").read_text()
    period = re.search(r"readonly property int flowPeriod: (.+)", field)
    assert period
    script = air + """
        const assert = require("node:assert/strict");
        const expected = {void: 42000, garden: 26000, ember: 16000,
                          amethyst: 24000, default: 32000, neon: 21000};
        const duration = (name, motion, hazeUrgent) => {
            const air = {profile: profile(name)}, theme = {motion};
            return """ + period[1] + """;
        };
        for (const name of new Set([...Object.keys(profiles), ...Object.keys(expected), "unknown"])) {
            assert.equal(duration(name, true, false), expected[name] ?? 0, name);
            assert.equal(duration(name, false, false), 0);
            assert.equal(duration(name, true, true), 0);
        }
    """
    subprocess.run(["node", "-e", script], check=True)
