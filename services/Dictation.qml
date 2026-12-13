pragma Singleton

import ".."
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire

// Streams 16 kHz mono PCM through pw-record and websocat; requires pkill for shutdown.
Singleton {
  id: root

  // idle | recording | transcribing | typing | done | error
  property string state: "idle"
  // pasted | copied
  property string lastAction: "pasted"
  readonly property real peak: peakMonitor.peak
  property real voiceLevel: 0
  property real noiseFloor: 0.005
  property bool speechStarted: false
  property int speechFrames: 0
  property double lastSpeechMs: 0
  readonly property real speechThreshold: Math.max(0.02, noiseFloor * 2.5 + 0.005)
  readonly property string historyPath: Quickshell.dataPath("transcripts.jsonl")

  property string committed: ""
  property string interim: ""
  readonly property string liveText: (committed + " " + interim).trim()
  property real confidenceSum: 0
  property int confidenceCount: 0

  // websocat concatenates JSON objects without separators.
  property int scanPosition: 0
  property int messageStart: -1
  property int depth: 0
  property bool inString: false
  property bool escaped: false

  // Timings for recording endpointing and the pill.
  readonly property int initialSilenceMs: 10000
  readonly property int trailingSilenceMs: 7000
  readonly property int errorMs: 2000
  readonly property int doneMs: 1400

  // Snapshot for the current utterance, filled at begin() so history and
  // the stream use the same values even if Settings change mid recording.
  property double startMs: 0
  property double uploadStartMs: 0
  property string snapModel: ""
  property string snapLanguage: ""
  property bool snapSmartFormat: true
  property bool snapPunctuate: true
  property string snapAppClass: ""
  property string snapAppTitle: ""
  property double snapConfidence: -1

  // Deepgram streaming URL, snapshot aware so the request matches history.
  // mip_opt_out keeps audio out of training, retained only to process.
  readonly property string streamUrl: {
    const model = root.snapModel || Settings.ai.model
    const lang = root.snapLanguage || Settings.ai.language
    const smart = root.snapModel ? root.snapSmartFormat : Settings.ai.smartFormat
    const punct = root.snapModel ? root.snapPunctuate : Settings.ai.punctuate
    const params = [
      "model=" + encodeURIComponent(model),
      "encoding=linear16",
      "sample_rate=16000",
      "channels=1",
      "interim_results=true",
      "smart_format=" + smart,
      "punctuate=" + punct,
      "language=" + encodeURIComponent(lang),
      "mip_opt_out=true"
    ]
    return "wss://api.deepgram.com/v1/listen?" + params.join("&")
  }

  function notify(summary: string, body: string): void {
    Quickshell.execDetached(["notify-send", "-a", "KettShell", summary, body])
  }

  function captureContext(): void {
    const tl = Hyprland.activeToplevel
    if (!tl) {
      root.snapAppClass = ""
      root.snapAppTitle = ""
      return
    }
    const ipc = tl.lastIpcObject
    root.snapAppClass = ipc && ipc.class ? String(ipc.class).slice(0, 120) : ""
    root.snapAppTitle = tl.title ? String(tl.title).slice(0, 200) : ""
  }

  function begin(): void {
    if (root.state !== "idle") return
    // A previous stream may still be draining after a cancel.
    if (stream.running) return
    if (Settings.ai.deepgramKey.trim() === "") {
      notify("Dictation", "Add a Deepgram API key in Settings > AI")
      return
    }
    root.startMs = Date.now()
    root.uploadStartMs = 0
    root.voiceLevel = 0
    root.noiseFloor = 0.005
    root.speechStarted = false
    root.speechFrames = 0
    root.lastSpeechMs = root.startMs
    root.snapModel = Settings.ai.model
    root.snapLanguage = Settings.ai.language
    root.snapSmartFormat = Settings.ai.smartFormat
    root.snapPunctuate = Settings.ai.punctuate
    root.snapConfidence = -1
    root.committed = ""
    root.interim = ""
    root.confidenceSum = 0
    root.confidenceCount = 0
    captureContext()
    root.state = "recording"
    stream.running = true
  }

  function stop(): void {
    if (root.state !== "recording") return
    root.voiceLevel = 0
    root.uploadStartMs = Date.now()
    root.state = "transcribing"
    // Let the stream flush audio and final results before exiting.
    stream.signal(15)
  }

  function cancel(): void {
    if (root.state === "idle") return
    resetTimer.stop()
    finishTimer.stop()
    root.voiceLevel = 0
    root.state = "idle"
    stream.signal(15)
  }

  function toggle(): void {
    if (root.state === "idle") begin()
    else if (root.state === "recording") stop()
    else cancel()
  }

  function monitorVoice(): void {
    const now = Date.now()
    const level = root.peak
    const threshold = root.speechThreshold

    if (level >= threshold) {
      root.speechFrames++
      if (root.speechFrames >= 3) {
        root.speechStarted = true
        root.lastSpeechMs = now
        root.voiceLevel = Math.min(1, (level - threshold) * 6)
      } else {
        root.voiceLevel = 0
      }
    } else {
      root.speechFrames = 0
      root.voiceLevel = 0
      root.noiseFloor = root.noiseFloor * 0.95 + level * 0.05
    }

    const silenceMs = root.speechStarted ? root.trailingSilenceMs : root.initialSilenceMs
    const silenceStartMs = root.speechStarted ? root.lastSpeechMs : root.startMs
    if (now - silenceStartMs >= silenceMs) root.stop()
  }

  function resetParser(base: int): void {
    root.scanPosition = base
    root.messageStart = -1
    root.depth = 0
    root.inString = false
    root.escaped = false
  }

  // The collector supplies all stdout; scan only newly received characters.
  function consume(buf: string): void {
    let i = root.scanPosition
    if (buf.length < i) {
      resetParser(0)
      i = 0
    }
    let depth = root.depth
    let start = root.messageStart
    let inString = root.inString
    let escaped = root.escaped

    for (; i < buf.length; i++) {
      const ch = buf[i]
      if (inString) {
        if (escaped) escaped = false
        else if (ch === "\\") escaped = true
        else if (ch === "\"") inString = false
      } else if (ch === "\"") {
        inString = true
      } else if (ch === "{") {
        if (depth === 0) start = i
        depth++
      } else if (ch === "}") {
        if (depth > 0) {
          depth--
          if (depth === 0 && start >= 0) {
            handleMessage(buf.substring(start, i + 1))
            start = -1
          }
        }
      }
    }

    // A multibyte character split across two reads decodes as U+FFFD for
    // now, so re-scan any trailing ones next time instead of skipping them.
    let end = buf.length
    while (end > 0 && buf.charCodeAt(end - 1) === 0xFFFD) end--

    root.depth = depth
    root.messageStart = start
    root.inString = inString
    root.escaped = escaped
    root.scanPosition = end
  }

  function handleMessage(raw: string): void {
    let message
    try {
      message = JSON.parse(raw)
    } catch (e) {
      return
    }
    if (message.type !== "Results") return

    const alt = message.channel?.alternatives?.[0]
    const text = alt?.transcript ? String(alt.transcript).trim() : ""

    if (message.is_final) {
      if (text) {
        root.committed = (root.committed + " " + text).trim()
        if (typeof alt.confidence === "number") {
          root.confidenceSum += alt.confidence
          root.confidenceCount++
        }
      }
      root.interim = ""
    } else {
      root.interim = text
    }
  }

  function countWords(text: string): int {
    const t = text.trim()
    return t.length === 0 ? 0 : t.split(/\s+/).filter(function(w) { return w.length > 0 }).length
  }

  function buildEntry(text: string, status: string): var {
    const now = Date.now()
    const recMs = root.uploadStartMs > root.startMs ? Math.round(root.uploadStartMs - root.startMs) : 0
    const processingMs = root.uploadStartMs > 0 ? Math.max(0, Math.round(now - root.uploadStartMs)) : 0
    return {
      id: String(now) + "-" + Math.random().toString(36).slice(2, 8),
      ts: new Date(root.startMs).toISOString(),
      text: text,
      status: status,
      confidence: root.snapConfidence >= 0 ? root.snapConfidence : null,
      model: root.snapModel,
      language: root.snapLanguage,
      smartFormat: root.snapSmartFormat,
      punctuate: root.snapPunctuate,
      provider: "deepgram",
      audioDurationMs: recMs,
      processingMs: processingMs,
      wordCount: countWords(text),
      charCount: text.length,
      appClass: root.snapAppClass,
      appTitle: root.snapAppTitle,
      outputMethod: root.lastAction
    }
  }

  function appendHistory(text: string, status: string): void {
    const entry = buildEntry(text, status)
    const line = JSON.stringify(entry)
    const cur = historyFile.text()
    const next = cur.length === 0 ? line + "\n" : (cur.endsWith("\n") ? cur + line + "\n" : cur + "\n" + line + "\n")
    historyFile.setText(next)
    pruneHistory()
  }

  function pruneHistory(): void {
    const days = Settings.ai.retentionDays
    if (days === 0) return
    const cur = historyFile.text()
    if (cur.length === 0) return
    const cutoff = Date.now() - days * 24 * 60 * 60 * 1000
    const lines = cur.split("\n")
    let kept = []
    let dropped = false
    for (let i = 0; i < lines.length; i++) {
      const ln = lines[i].trim()
      if (ln.length === 0) continue
      try {
        const obj = JSON.parse(ln)
        const t = Date.parse(obj.ts)
        if (!isNaN(t) && t < cutoff) { dropped = true; continue }
      } catch (e) {}
      kept.push(lines[i])
    }
    if (dropped) historyFile.setText(kept.length === 0 ? "" : kept.join("\n") + "\n")
  }

  function finish(): void {
    if (root.state !== "transcribing") return
    // Preserve interim words when recording stops before a final result.
    const text = root.liveText
    root.snapConfidence = root.confidenceCount > 0 ? root.confidenceSum / root.confidenceCount : -1
    if (text === "") {
      appendHistory("", "empty")
      root.state = "error"
      resetTimer.interval = errorMs
      resetTimer.restart()
      return
    }
    appendHistory(text, "success")
    root.state = "typing"
    typer.text = text
    typer.running = true
  }

  Process {
    id: stream
    environment: ({ DEEPGRAM_API_KEY: Settings.ai.deepgramKey })
    // SIGTERM stops only pw-record. Append 1.5 s of silence and keep the
    // socket open briefly so Deepgram can finalize the remaining words.
    command: ["sh", "-c", `
      trap 'pkill -P $$ -x pw-record' TERM INT
      pw-record --container raw --latency=20ms --rate 16000 --channels 1 --format s16 - |
        { cat; head -c 48000 /dev/zero; sleep 0.4; } |
        websocat -b "$1" -H="Authorization: Token $DEEPGRAM_API_KEY" &
      wait
      wait
    `, "sh", root.streamUrl]

    // Skip output retained by the collector from the previous run.
    onStarted: root.resetParser(streamOut.text.length)

    stdout: StdioCollector {
      id: streamOut
      waitForEnd: false
      onDataChanged: root.consume(this.text)
    }

    onExited: function(exitCode) {
      if (root.state === "transcribing") {
        // Short delay so the last stdout chunk is parsed before finish().
        finishTimer.restart()
      } else if (root.state === "recording") {
        root.state = "error"
        resetTimer.interval = errorMs
        resetTimer.restart()
      }
    }
  }

  Process {
    id: typer
    property string text: ""
    command: ["wtype", "-d", "1", "--", typer.text]
    onExited: function(exitCode) {
      if (root.state !== "typing") return
      if (exitCode === 0) {
        root.lastAction = "pasted"
        if (Settings.ai.autoCopy) Quickshell.execDetached(["wl-copy", "--", typer.text])
      } else {
        root.lastAction = "copied"
        Quickshell.execDetached(["wl-copy", "--", typer.text])
        notify("Dictation", "Could not type into the focused window. Transcript copied to clipboard.")
      }
      root.state = "done"
      resetTimer.interval = doneMs
      resetTimer.restart()
    }
  }

  PwNodePeakMonitor {
    id: peakMonitor
    node: Pipewire.defaultAudioSource
    enabled: root.state === "recording" && Pipewire.defaultAudioSource
  }

  FileView {
    id: historyFile
    path: root.historyPath
    printErrors: false
    atomicWrites: true
    onLoaded: pruneHistory()
  }

  Timer {
    interval: 50
    repeat: true
    running: root.state === "recording"
    onTriggered: root.monitorVoice()
  }

  Timer {
    id: finishTimer
    interval: 150
    onTriggered: root.finish()
  }

  Timer {
    id: resetTimer
    onTriggered: root.state = "idle"
  }
}
