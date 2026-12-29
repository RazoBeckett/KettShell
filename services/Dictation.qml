pragma Singleton

import ".."
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
  id: root

  // idle | recording | transcribing | typing | done | error
  readonly property string state: attempt.state
  readonly property string errorMessage: attempt.errorMessage
  // pasted | copied
  readonly property string lastAction: attempt.lastAction
  readonly property real peak: peakMonitor.peak
  property real voiceLevel: 0
  property real noiseFloor: 0.005
  property bool speechStarted: false
  property int speechFrames: 0
  property double lastSpeechMs: 0
  readonly property real speechThreshold: Math.max(0.02, noiseFloor * 2.5 + 0.005)
  readonly property string historyPath: Quickshell.dataPath("transcripts.jsonl")

  readonly property string liveText: attempt.liveText

  // Timings for recording endpointing and the pill.
  readonly property int initialSilenceMs: 10000
  readonly property int trailingSilenceMs: 7000
  readonly property int errorMs: 2000
  readonly property int doneMs: 1400

  // Snapshot for the current Dictation attempt, filled at begin() so history and
  // the stream use the same values even if Settings change mid recording.
  property double startMs: 0
  property double uploadStartMs: 0
  property string snapProvider: "deepgram"
  property string snapModel: ""
  property string snapLanguage: ""
  property bool snapSmartFormat: true
  property bool snapPunctuate: true
  property string snapAppClass: ""
  property string snapAppTitle: ""
  property double snapConfidence: -1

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
    if (!attempt.canStart) return
    const elevenlabs = Settings.ai.provider === "elevenlabs"
    const key = elevenlabs ? Settings.ai.elevenlabsKey : Settings.ai.deepgramKey
    if (key.trim() === "") {
      notify("Dictation", "Add a " + (elevenlabs ? "ElevenLabs" : "Deepgram") + " API key in Settings > AI")
      return
    }
    resetTimer.stop()
    root.startMs = Date.now()
    root.uploadStartMs = 0
    root.voiceLevel = 0
    root.noiseFloor = 0.005
    root.speechStarted = false
    root.speechFrames = 0
    root.lastSpeechMs = root.startMs
    root.snapProvider = elevenlabs ? "elevenlabs" : "deepgram"
    root.snapModel = elevenlabs
      ? (Settings.ai.elevenlabsModel === "scribe_v3" ? "scribe_v3_live" : Settings.ai.elevenlabsModel === "scribe_v2" ? "scribe_v2_realtime" : Settings.ai.elevenlabsModel)
      : Settings.ai.model
    root.snapLanguage = Settings.ai.language
    root.snapSmartFormat = Settings.ai.smartFormat
    root.snapPunctuate = Settings.ai.punctuate
    root.snapConfidence = -1
    captureContext()
    attempt.start({
      provider: root.snapProvider,
      model: root.snapModel,
      language: root.snapLanguage,
      smartFormat: root.snapSmartFormat,
      punctuate: root.snapPunctuate,
      key: key
    })
  }

  function stop(): void {
    if (root.state !== "recording") return
    root.voiceLevel = 0
    root.uploadStartMs = Date.now()
    attempt.stop()
  }

  function cancel(): void {
    resetTimer.stop()
    root.voiceLevel = 0
    attempt.cancel()
  }

  function toggle(): void {
    if (root.state === "idle" || root.state === "done" || root.state === "error") begin()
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
      provider: root.snapProvider,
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

  DictationAttempt {
    id: attempt
    autoCopy: Settings.ai.autoCopy
    onRecognized: (text, confidence) => {
      root.snapConfidence = confidence
      root.appendHistory(text, text === "" ? "empty" : "success")
    }
    onNotification: body => root.notify("Dictation", body)
    onStateChanged: {
      if (state === "done" || state === "error") {
        resetTimer.interval = state === "done" ? root.doneMs : root.errorMs
        resetTimer.restart()
      }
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
    id: resetTimer
    onTriggered: attempt.dismissFeedback()
  }
}
