#!/usr/bin/env python3
"""Exercise Dictation with fake capture, recognition, typing, and clipboard commands."""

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
class DictationLifecycleTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="dictation-lifecycle-test-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        services = self.root / "services"
        services.mkdir()
        for name in ("Dictation.qml", "DictationAttempt.qml", "elevenlabs_stream.py"):
            shutil.copy(ROOT / "services" / name, services / name)
        (self.root / "qmldir").write_text(
            "singleton Settings 1.0 Settings.qml\n"
            "singleton Dictation 1.0 services/Dictation.qml\n"
            "DictationAttempt 1.0 services/DictationAttempt.qml\n"
        )
        (self.root / "Settings.qml").write_text('''pragma Singleton
import QtQuick
import Quickshell
Singleton {
  property QtObject ai: QtObject {
    property string provider: "deepgram"
    property string elevenlabsKey: "eleven-test-only"
    property string elevenlabsModel: "scribe_v3_live"
    property string deepgramKey: "test-only"
    property string model: "test-model"
    property string language: "en"
    property bool smartFormat: true
    property bool punctuate: true
    property bool autoCopy: false
    property int retentionDays: 0
  }
}
''')
        (self.root / "shell.qml").write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import "."
Scope {
  IpcHandler {
    target: "test"
    function selectElevenLabs(): void { Settings.ai.provider = "elevenlabs" }
    function selectDeepgram(): void { Settings.ai.provider = "deepgram" }
    function autoLanguage(): void { Settings.ai.language = "multi" }
    function begin(): void { Dictation.begin() }
    function stop(): void { Dictation.stop() }
    function rapidCancel(): void { Dictation.begin(); Dictation.cancel() }
    function rapidStop(): void { Dictation.begin(); Dictation.stop() }
    function cancel(): void { Dictation.cancel() }
    function toggle(): void { Dictation.toggle() }
    function snapshot(): string {
      return JSON.stringify({state: Dictation.state, text: Dictation.liveText,
        error: Dictation.errorMessage, action: Dictation.lastAction,
        start: Dictation.startMs, history: Dictation.historyPath})
    }
  }
}
''')
        bindir = self.root / "bin"
        bindir.mkdir()
        commands = {
            "pw-record": '''import ctypes, os, pathlib, signal, time
ctypes.CDLL(None).prctl(15, b"pw-record", 0, 0, 0)
signal.signal(signal.SIGTERM, lambda *_: exit(0))
signal.signal(signal.SIGPIPE, signal.SIG_DFL)
(pathlib.Path(os.environ["DICTATION_TEST_ROOT"]) / "recorder-started").touch()
while True:
    os.write(1, bytes(320))
    time.sleep(.02)
''',
            "websocat": '''import json, os, pathlib, sys, time
root = pathlib.Path(os.environ["DICTATION_TEST_ROOT"])
mode = (root / "mode").read_text()
def send(text, final=False, fragmented=False):
    message = json.dumps({"type":"Results", "is_final":final,
      "channel":{"alternatives":[{"transcript":text,"confidence":.8}]}}, ensure_ascii=False).encode()
    if fragmented:
        split = message.index("é".encode()) + 1
        os.write(1, message[:split]); time.sleep(.05); os.write(1, message[split:])
    else:
        os.write(1, message)
(root / "provider-started").touch()
if "-t" in sys.argv:
    (root / "stream-args").write_text(json.dumps(sys.argv[1:]))
    def emit(kind, text=""):
        print(json.dumps({"message_type": kind, "text": text}), flush=True)
    emit("session_started")
    emit("partial_transcript", "draft")
    for line in sys.stdin:
        chunk = json.loads(line)
        if chunk.get("commit"):
            (root / "final-commit").touch()
            while (root / "drain-gate").exists():
                time.sleep(.01)
            if mode == "failure":
                sys.exit(9)
            emit("committed_transcript", "" if mode == "empty" else "ElevenLabs words")
    sys.exit(0)
if mode == "fragments":
    send('café {"quoted"}', True, True)
    send("provisional")
elif mode != "empty":
    send("draft")
if mode == "unexpected":
    sys.exit(9)
if mode == "provider-error":
    os.write(1, b'{"type":"Error","description":"test failure"}')
sys.stdin.buffer.read()
while (root / "drain-gate").exists():
    time.sleep(.01)
if mode == "final":
    send("final words", True)
elif mode == "late":
    send("cancelled late words", True)
if mode == "failure":
    sys.exit(9)
''',
            "wtype": '''import json, os, pathlib, signal, sys, time
root = pathlib.Path(os.environ["DICTATION_TEST_ROOT"])
def log(event):
    with (root / "typing-events").open("a") as output:
        output.write(json.dumps([event, sys.argv[-1]]) + "\\n")
def cancelled(*_):
    log("cancelled")
    sys.exit(143)
signal.signal(signal.SIGTERM, cancelled)
log("started")
while (root / "typing-gate").exists():
    time.sleep(.01)
log("finished")
sys.exit(1 if (root / "typing-failure").exists() else 0)
''',
            "wl-copy": '''import os, pathlib, sys
root = pathlib.Path(os.environ["DICTATION_TEST_ROOT"])
(root / "clipboard").write_text(sys.argv[-1])
''',
            "notify-send": "pass\n",
        }
        for name, source in commands.items():
            command = bindir / name
            command.write_text("#!/usr/bin/python3\n" + source)
            command.chmod(0o755)
        (self.root / "mode").write_text("final")
        self.log = (self.root / "runtime.log").open("w+")
        self.addCleanup(self.log.close)
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen",
                   XDG_DATA_HOME=str(self.root / "data"),
                   PATH=str(bindir) + os.pathsep + os.environ["PATH"],
                   DICTATION_TEST_ROOT=str(self.root))
        self.process = subprocess.Popen(
            [QS, "-p", str(self.root / "shell.qml")], env=env,
            stdout=self.log, stderr=subprocess.STDOUT,
        )
        self.addCleanup(self.shutdown)
        self.wait_for(lambda: self.call("snapshot", check=False).returncode == 0)

    def shutdown(self):
        if self.process.poll() is None:
            self.call("cancel", check=False)
            for name in ("drain-gate", "typing-gate"):
                (self.root / name).unlink(missing_ok=True)
            time.sleep(.6)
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

    def wait_for(self, predicate, timeout=5):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if predicate():
                return
            time.sleep(.02)
        self.log.flush()
        self.fail("Timed out waiting for Dictation\n" + (self.root / "runtime.log").read_text())

    def wait_state(self, state):
        self.wait_for(lambda: self.snapshot()["state"] == state)
        return self.snapshot()

    def begin(self, mode):
        (self.root / "provider-started").unlink(missing_ok=True)
        (self.root / "recorder-started").unlink(missing_ok=True)
        (self.root / "mode").write_text(mode)
        self.call("begin")
        self.wait_for(lambda: (self.root / "provider-started").exists()
                      and (self.root / "recorder-started").exists())

    def history(self):
        path = Path(self.snapshot()["history"])
        return [json.loads(line) for line in path.read_text().splitlines()] if path.exists() else []

    def begin_elevenlabs(self, mode):
        self.call("selectElevenLabs")
        (self.root / "mode").write_text(mode)
        self.call("begin")
        self.wait_for(lambda: (self.root / "recorder-started").exists())

    def test_elevenlabs_stream_and_provider_snapshot(self):
        self.begin_elevenlabs("final")
        self.wait_for(lambda: self.snapshot()["text"] == "draft")
        self.assertFalse((self.root / "typing-events").exists())
        self.call("selectDeepgram")
        self.call("stop")
        self.wait_state("done")
        entry = self.history()[0]
        self.assertEqual(entry["provider"], "elevenlabs")
        self.assertEqual(entry["model"], "scribe_v3_live")
        self.assertEqual(entry["text"], "ElevenLabs words")
        self.assertIsNone(entry["confidence"])
        args = json.loads((self.root / "stream-args").read_text())
        self.assertTrue(any("language_code=en" in arg for arg in args))
        self.assertTrue(any("model_id=scribe_v3_live" in arg for arg in args))
        self.assertTrue((self.root / "final-commit").exists())

    def test_elevenlabs_auto_language_and_empty_audio(self):
        self.call("autoLanguage")
        self.begin_elevenlabs("empty")
        self.call("stop")
        self.assertEqual(self.wait_state("error")["error"], "No speech detected")
        args = json.loads((self.root / "stream-args").read_text())
        self.assertFalse(any("language_code=" in arg for arg in args))
        self.assertEqual(self.history()[0]["status"], "empty")
        self.assertFalse((self.root / "typing-events").exists())

    def test_elevenlabs_cancel_recording_skips_commit(self):
        self.begin_elevenlabs("final")
        self.call("cancel")
        time.sleep(.7)
        self.assertEqual(self.snapshot()["state"], "idle")
        self.assertFalse((self.root / "final-commit").exists())
        self.assertEqual(self.history(), [])

    def test_elevenlabs_failure_does_not_type(self):
        self.begin_elevenlabs("failure")
        self.call("stop")
        self.assertEqual(self.wait_state("error")["error"], "Dictation connection failed")
        self.assertEqual(self.history(), [])
        self.assertFalse((self.root / "typing-events").exists())

    def test_elevenlabs_cancel_during_commit_discards_results(self):
        gate = self.root / "drain-gate"
        gate.touch()
        self.begin_elevenlabs("final")
        self.call("stop")
        self.wait_for(lambda: (self.root / "provider-started").exists())
        self.call("cancel")
        gate.unlink()
        time.sleep(.7)
        self.assertEqual(self.snapshot()["state"], "idle")
        self.assertEqual(self.history(), [])
        self.assertFalse((self.root / "typing-events").exists())

    def test_empty_retry_cancels_old_feedback_timer(self):
        self.begin("empty")
        self.call("stop")
        self.assertEqual(self.wait_state("error")["error"], "No speech detected")
        # Exercise the toggle shortcut while terminal feedback is still visible.
        (self.root / "mode").write_text("final")
        self.call("toggle")
        self.assertEqual(self.snapshot()["state"], "recording")
        time.sleep(2.15)
        self.assertEqual(self.snapshot()["state"], "recording")

    def test_completion_can_restart_without_dismissal(self):
        self.begin("final")
        self.call("stop")
        self.wait_state("done")
        self.call("begin")
        self.assertEqual(self.snapshot()["state"], "recording")
        time.sleep(1.55)
        self.assertEqual(self.snapshot()["state"], "recording")

    def test_fragmented_unicode_and_provisional_words(self):
        self.begin("fragments")
        self.wait_for(lambda: self.snapshot()["text"] == 'café {"quoted"} provisional')
        self.call("stop")
        self.wait_state("done")
        entry = self.history()[0]
        self.assertEqual(entry["text"], 'café {"quoted"} provisional')
        self.assertAlmostEqual(entry["confidence"], .8)

    def test_final_output_delivered_once_and_parser_resets_between_runs(self):
        self.begin("fragments")
        self.call("stop")
        self.wait_state("done")
        self.begin("final")
        self.call("stop")
        self.wait_state("done")
        self.assertEqual([entry["text"] for entry in self.history()],
                         ['café {"quoted"} provisional', "final words"])
        events = [json.loads(line) for line in (self.root / "typing-events").read_text().splitlines()]
        self.assertEqual(len([event for event in events if event[0] == "started"]), 2)

    def test_cancel_discards_late_results_and_blocks_restart_until_drained(self):
        gate = self.root / "drain-gate"
        gate.touch()
        self.begin("late")
        self.wait_for(lambda: self.snapshot()["text"] == "draft")
        self.call("cancel")
        self.call("begin")
        self.assertEqual(self.snapshot()["state"], "idle")
        gate.unlink()
        time.sleep(.7)
        self.assertEqual(self.snapshot()["text"], "")
        self.assertEqual(self.history(), [])
        self.assertFalse((self.root / "typing-events").exists())
        self.begin("final")
        self.call("stop")
        self.wait_state("done")
        self.assertEqual(self.history()[0]["text"], "final words")

    def test_cancel_stops_typing_without_clipboard_fallback(self):
        (self.root / "typing-gate").touch()
        self.begin("final")
        self.call("stop")
        self.wait_state("typing")
        self.wait_for(lambda: (self.root / "typing-events").exists())
        self.call("cancel")
        self.wait_for(lambda: "cancelled" in (self.root / "typing-events").read_text())
        self.assertEqual(self.snapshot()["state"], "idle")
        self.assertFalse((self.root / "clipboard").exists())
        (self.root / "typing-gate").unlink()
        self.begin("empty")
        self.call("stop")
        self.wait_state("error")
        self.assertFalse((self.root / "clipboard").exists())

    def test_transport_failures_do_not_deliver_partial_text(self):
        for mode in ("failure", "unexpected", "provider-error"):
            with self.subTest(mode=mode):
                self.begin(mode)
                if mode == "failure":
                    self.call("stop")
                result = self.wait_state("error")
                self.assertEqual(result["error"], "Dictation connection failed")
                self.assertEqual(self.history(), [])
                self.assertFalse((self.root / "typing-events").exists())

    def test_cancel_before_process_started_is_safe(self):
        self.call("rapidCancel")
        self.assertEqual(self.snapshot()["state"], "idle")
        time.sleep(.6)
        self.begin("empty")
        self.call("stop")
        self.wait_state("error")
        self.assertFalse((self.root / "typing-events").exists())

    def test_stop_before_process_started_is_safe(self):
        self.call("rapidStop")
        self.wait_state("error")
        self.assertFalse((self.root / "typing-events").exists())

    def test_missing_shell_reports_error_and_allows_retry(self):
        shell = self.root / "bin" / "sh"
        shell.write_text("#!/nonexistent-test-interpreter\n")
        shell.chmod(0o755)
        self.call("begin")
        self.assertEqual(self.wait_state("error")["error"], "Dictation connection failed")
        shell.unlink()
        self.begin("empty")
        self.call("stop")
        self.assertEqual(self.wait_state("error")["error"], "No speech detected")

    def test_missing_typer_uses_clipboard_fallback(self):
        typer = self.root / "bin" / "wtype"
        typer.write_text("#!/nonexistent-test-interpreter\n")
        self.begin("final")
        self.call("stop")
        self.assertEqual(self.wait_state("done")["action"], "copied")
        self.wait_for(lambda: (self.root / "clipboard").exists())

    def test_typing_failure_keeps_existing_clipboard_fallback(self):
        (self.root / "typing-failure").touch()
        self.begin("final")
        self.call("stop")
        self.assertEqual(self.wait_state("done")["action"], "copied")
        self.wait_for(lambda: (self.root / "clipboard").exists())
        self.assertEqual((self.root / "clipboard").read_text(), "final words")


if __name__ == "__main__":
    unittest.main()
