#!/usr/bin/env python3
"""Check shared OSD animation reversal on a running Wayland compositor."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parent.parent
QS = shutil.which("qs")


@unittest.skipUnless(QS and os.environ.get("WAYLAND_DISPLAY"), "Quickshell and Wayland are required")
class OsdLifecycleTest(unittest.TestCase):
    def test_content_morph_dismissal_reversal_and_reopening(self):
        with tempfile.TemporaryDirectory(prefix="osd-lifecycle-test-") as directory:
            root = Path(directory)
            target = root / "components" / "osd"
            target.mkdir(parents=True)
            shutil.copy(ROOT / "components" / "osd" / "Osd.qml", target / "Osd.qml")
            (root / "qmldir").write_text('''Osd 1.0 components/osd/Osd.qml
singleton Colors 1.0 Colors.qml
singleton Settings 1.0 Settings.qml
singleton Sizing 1.0 Sizing.qml
''')
            (root / "Colors.qml").write_text('''pragma Singleton
import QtQuick
QtObject {
  property color surface: "#202020"
  property color border: "#808080"
  property color transparent: "transparent"
}
''')
            (root / "Settings.qml").write_text('''pragma Singleton
import QtQuick
QtObject { property QtObject rounding: QtObject { property int lg: 16 } }
''')
            shutil.copy(ROOT / "theme" / "Sizing.qml", root / "Sizing.qml")
            (root / "shell.qml").write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import "."
Scope {
  Osd {
    id: surface
    contentWidth: 300
    namespace: "kettshell-osd-lifecycle-test"
    Item { id: face; anchors.fill: parent }
  }
  IpcHandler {
    target: "test"
    function enter(): void { surface.show() }
    function dismiss(): void { surface.dismiss() }
    function width(value: int): void { surface.contentWidth = value }
    function snapshot(): string {
      return JSON.stringify({ active: surface.active, enabled: surface.enabled, shown: surface.shown, closing: surface.closing,
        expanded: surface.expanded, rise: surface.rise, fade: surface.fade, width: face.width })
    }
  }
}
''')
            log = (root / "runtime.log").open("w+")
            process = subprocess.Popen([QS, "-p", str(root / "shell.qml")],
                env=dict(os.environ, QT_QPA_PLATFORM="wayland"), stdout=log, stderr=subprocess.STDOUT)

            def call(method, *args, check=True):
                return subprocess.run([QS, "ipc", "-p", str(root / "shell.qml"),
                    "call", "test", method, *map(str, args)],
                    capture_output=True, text=True, check=check, timeout=3)

            def snapshot():
                output = call("snapshot").stdout
                self.assertTrue(output.strip(), (root / "runtime.log").read_text())
                return json.loads(output)

            def wait_for(predicate):
                deadline = time.monotonic() + 4
                while time.monotonic() < deadline:
                    if predicate():
                        return
                    time.sleep(.02)
                self.fail("OSD did not settle: " + str(snapshot()) + "\n" + (root / "runtime.log").read_text())

            try:
                wait_for(lambda: call("snapshot", check=False).returncode == 0)
                call("enter")
                wait_for(lambda: abs(snapshot()["rise"] - 1) < .001)
                self.assertAlmostEqual(snapshot()["width"], 300, delta=1)
                call("width", 180)
                time.sleep(.08)
                morph = snapshot()
                self.assertTrue(morph["shown"])
                self.assertGreater(morph["width"], 180)
                self.assertLess(morph["width"], 300)
                wait_for(lambda: abs(snapshot()["width"] - 180) < .001)
                call("dismiss")
                time.sleep(.08)
                closing = snapshot()
                self.assertTrue(closing["closing"])
                self.assertGreater(closing["fade"], 0)
                self.assertLess(closing["fade"], 1)
                call("enter")
                reopening = snapshot()
                self.assertTrue(reopening["shown"])
                self.assertFalse(reopening["closing"])
                self.assertGreater(reopening["fade"], 0)
                wait_for(lambda: abs(snapshot()["fade"] - 1) < .001)
                time.sleep(.55)
                self.assertTrue(snapshot()["shown"])
                call("dismiss")
                wait_for(lambda: not snapshot()["expanded"])
                self.assertAlmostEqual(snapshot()["fade"], 0, delta=.001)
                call("enter")
                wait_for(lambda: abs(snapshot()["fade"] - 1) < .001)
            finally:
                process.terminate()
                process.wait(timeout=3)
                log.close()


if __name__ == "__main__":
    unittest.main()
