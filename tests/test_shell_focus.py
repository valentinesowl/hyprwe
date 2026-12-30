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
