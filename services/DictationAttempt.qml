import QtQuick
import Quickshell
import Quickshell.Io

Scope {
  id: root

  property string state: "idle"
  property string errorMessage: ""
  property string lastAction: "pasted"
  property bool autoCopy: false
  readonly property bool busy: streamBusy || typerBusy
  readonly property bool canStart: !busy && (state === "idle" || state === "done" || state === "error")
  readonly property bool acceptingResults: streamBusy && streamGeneration === generation
    && (state === "recording" || state === "transcribing")
  readonly property string liveText: (committed + " " + interim).trim()

  property int generation: 0
  property int streamGeneration: -1
  property int typerGeneration: -1
  property bool streamBusy: false
  property bool typerBusy: false
  property bool streamFailed: false
  property string provider: "deepgram"
  property string model: ""
  property string language: ""
  property string url: ""
  property string apiKey: ""
  property string committed: ""
  property string interim: ""
  property real confidenceSum: 0
  property int confidenceCount: 0
  property int scanPosition: 0
  property int messageStart: -1
  property int depth: 0
  property bool inString: false
  property bool escaped: false

  signal recognized(string text, real confidence)
  signal notification(string body)

  function streamUrl(options: var): string {
    const params = [
      "model=" + encodeURIComponent(options.model),
      "encoding=linear16",
      "sample_rate=16000",
      "channels=1",
      "interim_results=true",
      "smart_format=" + options.smartFormat,
      "punctuate=" + options.punctuate,
      "language=" + encodeURIComponent(options.language),
      "mip_opt_out=true"
    ]
    return "wss://api.deepgram.com/v1/listen?" + params.join("&")
  }

  function start(options: var): void {
    if (!canStart) return
    generation++
    streamGeneration = generation
    provider = options.provider || "deepgram"
    model = provider === "elevenlabs"
      ? (options.model === "scribe_v2" ? "scribe_v2_realtime" : options.model === "scribe_v3" ? "scribe_v3_live" : options.model)
      : options.model
    language = options.language
    url = streamUrl(options)
    apiKey = options.key
    committed = ""
    interim = ""
    confidenceSum = 0
    confidenceCount = 0
    streamFailed = false
    errorMessage = ""
    resetParser(0)
    streamBusy = true
    state = "recording"
    stream.running = true
  }

  function stop(): void {
    if (state !== "recording") return
    state = "transcribing"
    if (stream.processId > 0) stream.signal(15)
  }

  function cancel(): void {
    generation++
    state = "idle"
    committed = ""
    interim = ""
    if (stream.processId > 0) stream.signal(provider === "elevenlabs" ? 2 : 15)
    if (typer.processId > 0) typer.signal(15)
  }

  function dismissFeedback(): void {
    if (state === "done" || state === "error") state = "idle"
  }

  function fail(message: string): void {
    errorMessage = message
    state = "error"
  }

  function streamFinished(id: int, success: bool): void {
    if (!streamBusy || id !== streamGeneration) return
    streamBusy = false
    if (id !== generation) return
    if (!success || streamFailed || state !== "transcribing") {
      fail("Dictation connection failed")
      return
    }
    const text = liveText
    const confidence = confidenceCount > 0 ? confidenceSum / confidenceCount : -1
    recognized(text, confidence)
    if (text === "") {
      fail("No speech detected")
      return
    }
    typerGeneration = generation
    typer.text = text
    typerBusy = true
    state = "typing"
    typer.running = true
  }

  function typingFinished(id: int, success: bool): void {
    if (!typerBusy || id !== typerGeneration) return
    typerBusy = false
    if (id !== generation) return
    if (success) {
      lastAction = "pasted"
      if (autoCopy) Quickshell.execDetached(["wl-copy", "--", typer.text])
    } else {
      lastAction = "copied"
      Quickshell.execDetached(["wl-copy", "--", typer.text])
      notification("Could not type into the focused window. Transcript copied to clipboard.")
    }
    state = "done"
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
    if (!root.acceptingResults) return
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
    if (root.provider === "elevenlabs") {
      const kind = message.message_type
      if (kind === "partial_transcript") root.interim = message.text || ""
      else if (kind === "committed_transcript") {
        root.committed = (root.committed + " " + (message.text || "")).trim()
        root.interim = ""
      } else if (message.error || (kind && kind.endsWith("_error"))) {
        root.streamFailed = true
        stream.signal(2)
      }
      return
    }
    if (message.type === "Error") {
      root.streamFailed = true
      stream.signal(15)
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

  Process {
    id: stream
    environment: ({ DICTATION_API_KEY: root.apiKey })
    command: root.provider === "elevenlabs"
      ? ["python3", decodeURIComponent(Qt.resolvedUrl("elevenlabs_stream.py").toString().replace("file://", "")), root.model, root.language]
      : ["sh", "-c", `
      trap 'pkill -P $$ -x pw-record; interrupted=1' TERM INT
      pw-record --container raw --latency=20ms --rate 16000 --channels 1 --format s16 - |
        { cat; head -c 48000 /dev/zero; sleep 0.4; } |
        websocat -b "$1" -H="Authorization: Token $DICTATION_API_KEY" &
      provider=$!
      while :; do
        interrupted=0
        wait "$provider"
        status=$?
        [ "$interrupted" -eq 1 ] || break
      done
      exit "$status"
    `, "sh", root.url]

    // Requests can arrive before QProcess has a PID; signal only after it starts.
    onStarted: {
      if (root.streamGeneration !== root.generation) stream.signal(root.provider === "elevenlabs" ? 2 : 15)
      else if (root.state === "transcribing") stream.signal(15)
    }

    stdout: StdioCollector {
      waitForEnd: false
      onDataChanged: root.consume(this.text)
    }

    // Collectors finish before exited; defer settlement until process callbacks return.
    onExited: (exitCode, exitStatus) => {
      const id = root.streamGeneration
      Qt.callLater(() => root.streamFinished(id, exitCode === 0 && exitStatus === 0))
    }
    onRunningChanged: {
      if (running || !root.streamBusy) return
      const id = root.streamGeneration
      Qt.callLater(() => {
        if (!stream.running) root.streamFinished(id, false)
      })
    }
  }

  Process {
    id: typer
    property string text: ""
    command: ["wtype", "-d", "1", "--", typer.text]
    onStarted: if (root.typerGeneration !== root.generation) typer.signal(15)
    onExited: (exitCode, exitStatus) => {
      const id = root.typerGeneration
      Qt.callLater(() => root.typingFinished(id, exitCode === 0 && exitStatus === 0))
    }
    onRunningChanged: {
      if (running || !root.typerBusy) return
      const id = root.typerGeneration
      Qt.callLater(() => {
        if (!typer.running) root.typingFinished(id, false)
      })
    }
  }
}
