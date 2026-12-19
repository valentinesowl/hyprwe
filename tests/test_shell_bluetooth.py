"""The band's Bluetooth menu (Status.qml): its entries, run as written."""
import re
import shutil
import subprocess

import pytest

HARNESS = """
const assert = require("assert");
const BluetoothDeviceState = { Connecting: 2, Disconnecting: 3 };
const Quickshell = { execDetached() {} };
const calls = [];
const dev = (name, paired, bonded, connected) => ({ name, paired, bonded, connected, trusted: false,
    forget: () => calls.push("forget " + name), connect: () => calls.push("connect " + name),
    disconnect: () => calls.push("disconnect " + name), pair: () => calls.push("pair " + name) });
const st = { bt: { enabled: true, discovering: false, devices: { values: [] } }, btWantLink: {}, btForgetting: false };
%s
Object.assign(st, { btName, btBare, btItems, btSearch });
const item = (text) => st.btItems().find(x => x.text === text);
"""

CASES = {
    "half paired: pair again forgets it and searches": """
        st.bt.devices.values = [dev("Pad", true, false, true)];
        item("Pad  ·  pair again").act();
        assert.deepEqual(calls, ["forget Pad"]); assert(st.bt.discovering && st.btScanStarted)""",
    "a bonded device connects and disconnects": """
        st.bt.devices.values = [dev("Pad", true, true, false), dev("Buds", true, true, true)];
        item("Pad").act(); item("Buds").act();
        assert.deepEqual(calls, ["connect Pad", "disconnect Buds"])""",
    "forgetting takes one device and ends": """
        st.bt.devices.values = [dev("Pad", true, true, false), dev("Buds", true, true, true)];
        item("Forget a device").act(); item("Pad  ·  forget").act();
        assert.deepEqual(calls, ["forget Pad"]); assert(!st.btForgetting && !st.bt.discovering)""",
    "a new device is trusted and paired, never just connected": """
        const pad = dev("Pad", false, false, false); st.bt.devices.values = [pad]; st.bt.discovering = true;
        assert(!item("Forget a device")); item("Pad  +").act();
        assert.deepEqual(calls, ["pair Pad"]); assert(pad.trusted)""",
}


@pytest.mark.skipif(not shutil.which("node"), reason="node is not installed")
@pytest.mark.parametrize("name", CASES)
def test_bluetooth_menu(repo, tmp_path, name):
    status = (repo / "config/quickshell/hwe/Status.qml").read_text()
    functions = re.findall(r"^    function (?:btSearch|btName|btBare)\(.*$", status, re.M)
    items = re.search(r"^    function btItems\(\).*?^    }$", status, re.M | re.S)
    assert len(functions) == 3 and items
    script = tmp_path / "case.js"
    script.write_text(HARNESS % "\n".join([*functions, items.group(0)]) + CASES[name])
    done = subprocess.run(["node", str(script)], capture_output=True, text=True)
    assert done.returncode == 0, done.stderr
