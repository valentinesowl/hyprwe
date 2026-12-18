"""The launcher's calculator ("=expr", Picker.qml): its own parser, run as written."""
import json
import re
import shutil
import subprocess

import pytest

CASES = {
    "2+2*3": "8",
    "(2+2)*3": "12",
    "2^3^2": "512",          # right-associative
    "-2^2": "-4",
    "2**10": "1024",
    "0xff+1": "256",
    "0b1010": "10",
    "1e3/4": "250",
    "10 % 3": "1",
    "1,5*2": "3",            # a comma reads as the decimal point
    "0.1+0.2": "0.3",
    "1/3": "0.333333333333",
    "2^53-1": "9007199254740991",
    "2^64": "1.84467440737e+19",   # no invented zeros past exact integers
}
REJECTED = ["", "2+", "(1+2", "abc", "1/0", "alert(1)", "this.constructor"]


def _calc_source(repo):
    picker = (repo / "config/quickshell/hwe/Picker.qml").read_text()
    match = re.search(r"\n    function calc\(src\).*?\n    function move", picker, re.S)
    assert match, "calc()/fmt() not found in Picker.qml"
    return match.group(0).rsplit("\n    function move", 1)[0]


def test_calculator_never_evaluates_the_query_as_code(repo):
    source = _calc_source(repo)
    assert "eval(" not in source and "Function(" not in source


@pytest.mark.skipif(not shutil.which("node"), reason="node is not installed")
def test_calculator_parses_arithmetic_and_rejects_the_rest(repo, tmp_path):
    script = tmp_path / "calc.js"
    script.write_text(_calc_source(repo) + f"""
const out = {{}};
for (const q of {json.dumps(list(CASES) + REJECTED)}) {{ const v = calc(q); out[q] = v === null ? null : fmt(v) }}
console.log(JSON.stringify(out));
""")
    result = json.loads(subprocess.run(["node", str(script)], capture_output=True, text=True, check=True).stdout)
    assert {q: result[q] for q in CASES} == CASES
    assert all(result[q] is None for q in REJECTED)
