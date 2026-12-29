#!/usr/bin/env python3
"""Bridge PipeWire PCM capture to ElevenLabs' JSON WebSocket protocol."""

import base64
import json
import os
import selectors
import signal
import subprocess
import sys
import time
from urllib.parse import urlencode


def run(model, language):
    stopping = False
    cancelled = False

    def stop(signum, _frame):
        nonlocal stopping, cancelled
        stopping = True
        cancelled = cancelled or signum == signal.SIGINT

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    params = {"model_id": model, "audio_format": "pcm_16000", "commit_strategy": "manual"}
    if language != "multi":
        params["language_code"] = language.split("-")[0]
    url = "wss://api.elevenlabs.io/v1/speech-to-text/realtime?" + urlencode(params)
    socket = None
    recorder = None
    selector = selectors.DefaultSelector()
    try:
        socket = subprocess.Popen(
            ["websocat", "-t", url, "-H=xi-api-key: " + os.environ["DICTATION_API_KEY"]],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        )
        selector.register(socket.stdout, selectors.EVENT_READ, "socket")
        buffer = b""
        audio_buffer = b""
        deadline = time.monotonic() + 15
        committed = False
        recording = False

        def send(audio, final=False):
            message = {"message_type": "input_audio_chunk",
                       "audio_base_64": base64.b64encode(audio).decode(),
                       "sample_rate": 16000, "commit": final}
            socket.stdin.write(json.dumps(message).encode() + b"\n")
            socket.stdin.flush()

        while not cancelled:
            if stopping and recording:
                recorder.terminate()
                recording = False
                deadline = time.monotonic() + 15
            if time.monotonic() > deadline:
                raise RuntimeError("Realtime transcription timed out")
            for key, _ in selector.select(.1):
                data = os.read(key.fileobj.fileno(), 4096)
                if key.data == "audio":
                    if data:
                        audio_buffer += data
                        while len(audio_buffer) >= 3200:
                            send(audio_buffer[:3200])
                            audio_buffer = audio_buffer[3200:]
                    else:
                        selector.unregister(recorder.stdout)
                        recorder.wait(timeout=2)
                        if not stopping:
                            raise RuntimeError("Microphone capture stopped unexpectedly")
                        send(audio_buffer + bytes(3200), True)
                        committed = True
                    continue
                if not data:
                    raise RuntimeError("Realtime connection closed unexpectedly")
                buffer += data
                while b"\n" in buffer:
                    line, buffer = buffer.split(b"\n", 1)
                    if not line.strip():
                        continue
                    message = json.loads(line)
                    kind = message.get("message_type", "")
                    if message.get("error") or kind.endswith("_error"):
                        raise RuntimeError("Realtime provider rejected the request")
                    print(json.dumps(message), flush=True)
                    if kind == "session_started":
                        recorder = subprocess.Popen(
                            ["pw-record", "--container", "raw", "--latency=20ms",
                             "--rate", "16000", "--channels", "1", "--format", "s16", "-"],
                            stdout=subprocess.PIPE,
                        )
                        selector.register(recorder.stdout, selectors.EVENT_READ, "audio")
                        recording = True
                    if kind == "committed_transcript" and committed:
                        return 0
            if recording:
                deadline = time.monotonic() + 15
        return 1
    finally:
        selector.close()
        for process in (recorder, socket):
            if process is not None:
                if process.poll() is None:
                    process.terminate()
                try:
                    process.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()


if __name__ == "__main__":
    try:
        sys.exit(run(*sys.argv[1:]))
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError):
        print("ElevenLabs realtime transcription failed", file=sys.stderr)
        sys.exit(1)
