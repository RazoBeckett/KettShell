#!/usr/bin/env python3
"""Exercise the Wallpaper scan interface in Quickshell with isolated preferences."""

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


@unittest.skipUnless(QS, "Quickshell is required")
class WallpaperScanTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="wallpaper-scan-test-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        services = self.root / "services"
        services.mkdir()
        for name in ("Wallpapers.qml", "PathUtil.js"):
            shutil.copy(ROOT / "services" / name, services / name)
        (self.root / "qmldir").write_text(
            "singleton Settings 1.0 Settings.qml\n"
            "singleton Wallpapers 1.0 services/Wallpapers.qml\n"
        )
        (self.root / "Settings.qml").write_text('''pragma Singleton
import QtQuick
import Quickshell
Singleton {
  property QtObject wallpaper: QtObject {
    property string directory: ""
    property string current: ""
  }
}
''')
        (self.root / "shell.qml").write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import "."
Scope {
  property var publications: []
  Connections {
    target: Wallpapers
    function onAllChanged() {
      if (Wallpapers.all.length > 0) publications.push(Array.from(Wallpapers.all))
    }
  }
  Component.onCompleted: Wallpapers.refresh()
  IpcHandler {
    target: "test"
    function directory(path: string): void { Settings.wallpaper.directory = path }
    function current(path: string): void { Settings.wallpaper.current = path }
    function refresh(): void { Wallpapers.refresh() }
    function snapshot(): string {
      return JSON.stringify({ state: Wallpapers.directoryState, files: Wallpapers.all,
        current: Wallpapers.current, publications: publications, matches: Wallpapers.query("space") })
    }
  }
}
''')
        bindir = self.root / "bin"
        bindir.mkdir()
        find = bindir / "find"
        find.write_text('''#!/usr/bin/python3
import json, os, pathlib, subprocess, sys, time
root = pathlib.Path(os.environ["SCAN_TEST_ROOT"])
folder = pathlib.Path(sys.argv[2])
result = subprocess.run(["/usr/bin/find", *sys.argv[1:]], capture_output=True)
with (root / "started").open("a") as log:
    log.write(json.dumps(str(folder)) + "\\n")
while (root / (folder.name + ".gate")).exists():
    time.sleep(.01)
if folder.name == "partial":
    print(str(folder / "partial.png"), flush=True)
    sys.exit(1)
sys.stdout.buffer.write(result.stdout)
sys.exit(result.returncode)
''')
        find.chmod(0o755)
        self.log = (self.root / "runtime.log").open("w+")
        self.addCleanup(self.log.close)
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen",
                   PATH=str(bindir) + os.pathsep + os.environ["PATH"],
                   SCAN_TEST_ROOT=str(self.root))
        self.process = subprocess.Popen(
            [QS, "-p", str(self.root / "shell.qml")], env=env,
            stdout=self.log, stderr=subprocess.STDOUT,
        )
        self.addCleanup(self.stop)
        self.wait_for(lambda: self.call("snapshot", check=False).returncode == 0)
        self.wait_state("empty")

    def stop(self):
        self.process.terminate()
        try:
            self.process.wait(timeout=3)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.wait()

    def call(self, method, *args, check=True):
        return subprocess.run(
            [QS, "ipc", "-p", str(self.root / "shell.qml"),
             "call", "test", method, *map(str, args)],
            capture_output=True, text=True, check=check, timeout=3,
        )

    def snapshot(self):
        return json.loads(self.call("snapshot").stdout)

    def wait_for(self, predicate):
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            if predicate():
                return
            time.sleep(.02)
        self.log.flush()
        self.fail("Timed out waiting for scan\n" + (self.root / "runtime.log").read_text())

    def wait_state(self, state):
        self.wait_for(lambda: self.snapshot()["state"] == state)
        return self.snapshot()

    def folder(self, name, *files):
        folder = self.root / name
        folder.mkdir()
        for name in files:
            (folder / name).touch()
        return folder

    def hold(self, folder):
        gate = self.root / (folder.name + ".gate")
        gate.touch()
        return gate

    def started(self, folder):
        log = self.root / "started"
        return log.exists() and json.dumps(str(folder)) in log.read_text().splitlines()

    def test_latest_directory_and_queued_refresh(self):
        a = self.folder("a", "old.png")
        b = self.folder("b", "new.png")
        gate = self.hold(a)
        self.call("directory", a)
        self.wait_for(lambda: self.started(a))
        self.call("directory", b)
        self.assertEqual(self.snapshot()["files"], [])
        self.assertEqual(self.snapshot()["state"], "scanning")
        for _ in range(3):
            self.call("refresh")
        gate.unlink()
        result = self.wait_state("ok")
        self.assertEqual(result["files"], [str(b / "new.png")])
        self.assertEqual(result["current"], str(b / "new.png"))

    def test_return_to_same_path_rejects_older_generation(self):
        a = self.folder("a", "stale.png")
        b = self.folder("b")
        gate = self.hold(a)
        self.call("directory", a)
        self.wait_for(lambda: self.started(a))
        self.call("directory", b)
        self.call("directory", a)
        self.call("refresh")
        (a / "stale.png").unlink()
        (a / "fresh.png").touch()
        gate.unlink()
        result = self.wait_state("ok")
        self.assertEqual(result["files"], [str(a / "fresh.png")])
        self.assertEqual(result["current"], str(a / "fresh.png"))
        self.assertEqual(result["publications"], [[str(a / "fresh.png")]])
        started = (self.root / "started").read_text().splitlines()
        self.assertEqual(started.count(json.dumps(str(a))), 2)
        self.assertNotIn(json.dumps(str(b)), started)

    def test_failed_partial_scan_preserves_wallpaper(self):
        folder = self.folder("partial", "partial.png")
        self.call("current", "keep-current-wallpaper")
        self.call("directory", folder)
        result = self.wait_state("scanError")
        self.assertEqual(result["files"], [])
        self.assertEqual(result["current"], "keep-current-wallpaper")

    def test_paths_search_and_empty_success(self):
        folder = self.folder("folder ' with spaces", "space image.PNG", "z.webp", "skip.txt", "line\nbreak.png")
        nested = folder / "nested"
        nested.mkdir()
        (nested / "a.jpg").touch()
        self.call("directory", folder)
        result = self.wait_state("ok")
        self.assertEqual(result["files"], sorted(map(str, [nested / "a.jpg", folder / "space image.PNG", folder / "z.webp"])))
        self.assertEqual(result["matches"], [str(folder / "space image.PNG")])
        selected = result["current"]
        self.call("directory", self.folder("empty"))
        result = self.wait_state("ok")
        self.assertEqual(result["files"], [])
        self.assertEqual(result["current"], selected)

    def test_refresh_replaces_pending_scan_of_same_folder(self):
        folder = self.folder("refresh", "before.png")
        gate = self.hold(folder)
        self.call("directory", folder)
        self.wait_for(lambda: self.started(folder))
        (folder / "before.png").unlink()
        (folder / "after.png").touch()
        for _ in range(3):
            self.call("refresh")
        gate.unlink()
        result = self.wait_state("ok")
        self.assertEqual(result["publications"], [[str(folder / "after.png")]])

    def test_failed_process_start_reports_error_and_recovers(self):
        # QProcess has no exited signal when it cannot launch the shell.
        shell = self.root / "bin" / "sh"
        shell.write_text("#!/nonexistent-test-interpreter\n")
        shell.chmod(0o755)
        self.call("directory", self.folder("start-failure"))
        result = self.wait_state("scanError")
        self.assertEqual(result["files"], [])
        shell.unlink()
        self.call("refresh")
        self.wait_state("ok")

    def test_validation_states(self):
        self.call("directory", self.root / "missing")
        self.wait_state("missing")
        file = self.root / "file"
        file.touch()
        self.call("directory", file)
        self.wait_state("notADir")
        self.call("directory", "")
        self.wait_state("empty")


if __name__ == "__main__":
    unittest.main()
