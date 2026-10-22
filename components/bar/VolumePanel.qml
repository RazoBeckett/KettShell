import "../.."
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

PopupCard {
  id: root
  popoutKind: "volume"
  contentWidth: 360
  contentHeight: 460

  property var sink: Pipewire.defaultAudioSink
  property var source: Pipewire.defaultAudioSource
  property var nodes: Pipewire.nodes ? Pipewire.nodes.values : []

  readonly property bool sinkReady: sink && sink.ready
  readonly property bool sourceReady: source && source.ready
  readonly property bool outMuted: sinkReady && sink.audio.muted
  readonly property bool inMuted: sourceReady && source.audio.muted
  readonly property int outVol: sinkReady ? Math.round(sink.audio.volume * 100) : 0
  readonly property int inVol: sourceReady ? Math.round(source.audio.volume * 100) : 0
  readonly property string outIcon: {
    if (!sinkReady) return "speaker-slash"
    if (outMuted || outVol === 0) return "speaker-slash"
    if (outVol < 34) return "speaker-low"
    return "speaker-high"
  }
  readonly property string inIcon: {
    if (!sourceReady) return "microphone-slash"
    if (inMuted || inVol === 0) return "microphone-slash"
    return "microphone"
  }
  readonly property real outFraction: sinkReady ? (outMuted ? 0 : outVol / 100) : 0
  readonly property real inFraction: sourceReady ? (inMuted ? 0 : inVol / 100) : 0
  readonly property var outPeaks: outPeakMonitor.peaks
  readonly property var inPeaks: inPeakMonitor.peaks

  readonly property var candidateSinks: {
    let list = []
    for (let i = 0; i < nodes.length; i++) {
      let n = nodes[i]
      if (n && n.isSink && !n.isStream) list.push(n)
    }
    return list
  }
  readonly property var candidateSources: {
    let list = []
    for (let i = 0; i < nodes.length; i++) {
      let n = nodes[i]
      if (!n || n.isSink || n.isStream) continue
      if (String(n.name || "") === "quickshell") continue
      if (!n.audio) continue
      list.push(n)
    }
    return list
  }
  readonly property var candidateStreams: {
    let list = []
    for (let i = 0; i < nodes.length; i++) {
      let n = nodes[i]
      if (!n || !n.isStream || !n.isSink) continue
      if (!n.audio) continue
      if (/speaker[_-]tuning|filter[_-]chain|easyeffects|jamesdsp|echo[_-]cancel/i.test(String(n.name || ""))) continue
      list.push(n)
    }
    return list
  }
  readonly property var audioSinks: {
    let list = candidateSinks.slice()
    if (sink && list.indexOf(sink) < 0) list.unshift(sink)
    return list
  }
  readonly property var audioSources: {
    let list = candidateSources.slice()
    if (source && list.indexOf(source) < 0) list.unshift(source)
    return list
  }
  readonly property int activeSinkIndex: {
    if (!sink) return -1
    for (let i = 0; i < audioSinks.length; i++) if (audioSinks[i] && audioSinks[i].id === sink.id) return i
    return -1
  }
  readonly property int activeSourceIndex: {
    if (!source) return -1
    for (let i = 0; i < audioSources.length; i++) if (audioSources[i] && audioSources[i].id === source.id) return i
    return -1
  }
  readonly property var audioStreams: {
    let list = []
    for (let i = 0; i < candidateStreams.length; i++) {
      if (candidateStreams[i].audio) list.push(candidateStreams[i])
    }
    return list
  }

  function friendlyLabel(text) {
    let label = String(text || "").trim()
    label = label.replace(/^sof-soundwire\s+/i, "")
    label = label.replace(/^Built-in Audio\s+/i, "")
    return label
  }

  function nodeLabel(node) {
    if (!node) return "Unknown"
    let p = node.properties || {}
    let nick = friendlyLabel(node.nickname || p["node.nick"] || "")
    if (nick) return nick
    return friendlyLabel(node.description || p["node.description"] || node.name || "Unknown")
  }

  function streamBaseLabel(node) {
    if (!node) return "Stream"
    let p = node.properties || {}
    let base = p["application.name"] || node.description || p["media.name"] || p["node.name"] || node.name || "Stream"
    return String(base).trim() || "Stream"
  }

  function streamDetail(node) {
    if (!node) return ""
    let p = node.properties || {}
    let base = streamBaseLabel(node)
    let generic = new Set(["audio", "playback", "audiostream", "cubeb", "audiocallbackdriver", "audio-src"])
    let media = String(p["media.name"] || "").trim()
    if (media && media !== base && !generic.has(media.toLowerCase())) return media
    let nodeName = String(p["node.name"] || "").trim()
    if (nodeName && nodeName !== base && nodeName !== media && !generic.has(nodeName.toLowerCase())) return nodeName
    let bin = String(p["application.process.binary"] || p["application.process.name"] || "").trim()
    if (bin && bin.toLowerCase() !== base.toLowerCase()) return bin
    return "#" + String(node.id)
  }

  function streamLabel(node) {
    if (!node) return "Stream"
    let base = streamBaseLabel(node)
    let count = 0
    for (let i = 0; i < root.audioStreams.length; i++) {
      if (streamBaseLabel(root.audioStreams[i]) === base) count++
    }
    if (count > 1) {
      let detail = streamDetail(node)
      if (detail) return base + " \u00B7 " + detail
    }
    return base
  }

  function isHeadphones(node) {
    if (!node) return false
    let p = node.properties || {}
    let blob = String([node.name, node.description, node.nickname, p["device.icon-name"] || ""].join(" ")).toLowerCase()
    return blob.indexOf("headphone") !== -1 || blob.indexOf("headset") !== -1 || blob.indexOf("earbud") !== -1
  }

  function sinkIcon(node) {
    if (isHeadphones(node)) return "headphones"
    let p = node.properties || {}
    let blob = String([node.name, node.description, p["device.icon-name"] || ""].join(" ")).toLowerCase()
    if (blob.indexOf("bluetooth") !== -1) return "bluetooth"
    if (blob.indexOf("hdmi") !== -1) return "television"
    return "speaker-hifi"
  }

  function sourceIcon(node) {
    let p = node ? node.properties || {} : {}
    let blob = String([node ? node.name : "", p["device.icon-name"] || ""].join(" ")).toLowerCase()
    if (blob.indexOf("bluetooth") !== -1) return "bluetooth"
    if (blob.indexOf("webcam") !== -1 || blob.indexOf("camera") !== -1) return "video-camera"
    return "microphone"
  }

  function setOutputFraction(f) {
    if (!root.sinkReady) return
    let clamped = Math.max(0, Math.min(1, f))
    root.sink.audio.volume = clamped
    if (root.outMuted && clamped > 0) root.sink.audio.muted = false
  }

  function setInputFraction(f) {
    if (!root.sourceReady) return
    let clamped = Math.max(0, Math.min(1, f))
    root.source.audio.volume = clamped
    if (root.inMuted && clamped > 0) root.source.audio.muted = false
  }

  function toggleOutputMute() {
    if (!root.sinkReady) return
    root.sink.audio.muted = !root.outMuted
  }

  function toggleInputMute() {
    if (!root.sourceReady) return
    root.source.audio.muted = !root.inMuted
  }

  function setDefaultSink(node) {
    if (!node) return
    Pipewire.preferredDefaultAudioSink = node
  }

  function setDefaultSource(node) {
    if (!node) return
    Pipewire.preferredDefaultAudioSource = node
  }

  property int currentTab: 0
  readonly property var audioTabs: ["Mixer", "Output", "Input", "Config"]
  property var pactlData: ({ sinks: [], sources: [], cards: [] })
  property bool pactlReady: false
  property string expandedPortNode: ""
  property string expandedCard: ""

  readonly property var audioCards: pactlReady ? pactlData.cards : []

  function refreshPactl() {
    if (!pactlProc.running) pactlProc.running = true
  }

  function pactlEntry(list, name) {
    for (let i = 0; i < list.length; i++) if (list[i] && list[i].name === name) return list[i]
    return null
  }

  // Port and profile data lives outside the Pipewire QML service, so it
  // comes from `pactl -f json list`, joined to nodes by node name.
  function nodePorts(node, isSink) {
    if (!node) return []
    let info = pactlEntry(isSink ? pactlData.sinks : pactlData.sources, node.name)
    if (!info || !info.ports) return []
    return info.ports
  }

  function nodeActivePort(node, isSink) {
    if (!node) return ""
    let info = pactlEntry(isSink ? pactlData.sinks : pactlData.sources, node.name)
    return info ? (info.active_port || "") : ""
  }

  function portDescription(ports, name) {
    for (let i = 0; i < ports.length; i++) if (ports[i] && ports[i].name === name) return ports[i].description || name
    return name || "-"
  }

  function setNodeFraction(node, f) {
    if (!node || !node.audio) return
    let clamped = Math.max(0, Math.min(1, f))
    node.audio.volume = clamped
    if (node.audio.muted && clamped > 0) node.audio.muted = false
  }

  function toggleNodeMute(node) {
    if (!node || !node.audio) return
    node.audio.muted = !node.audio.muted
  }

  function setSinkPort(sinkName, portName) {
    if (!sinkName || !portName) return
    Quickshell.execDetached(["pactl", "set-sink-port", sinkName, portName])
    expandedPortNode = ""
    pactlRefreshTimer.restart()
  }

  function setSourcePort(sourceName, portName) {
    if (!sourceName || !portName) return
    Quickshell.execDetached(["pactl", "set-source-port", sourceName, portName])
    expandedPortNode = ""
    pactlRefreshTimer.restart()
  }

  function cardLabel(card) {
    if (!card) return "Unknown"
    let p = card.properties || {}
    return p["device.description"] || card.name || "Unknown"
  }

  function cardProfiles(card) {
    let out = []
    if (!card || !card.profiles) return out
    for (let key in card.profiles) {
      let pr = card.profiles[key]
      out.push({ name: key, description: pr ? (pr.description || key) : key, available: pr ? pr.available !== false : true })
    }
    return out
  }

  function cardProfileDescription(card) {
    if (!card) return "-"
    let list = cardProfiles(card)
    for (let i = 0; i < list.length; i++) if (list[i].name === card.active_profile) return list[i].description
    return card.active_profile || "-"
  }

  function setCardProfile(cardName, profile) {
    if (!cardName || !profile) return
    Quickshell.execDetached(["pactl", "set-card-profile", cardName, profile])
    expandedCard = ""
    pactlRefreshTimer.restart()
  }

  PwObjectTracker { objects: root.candidateSinks }
  PwObjectTracker { objects: root.candidateSources }
  PwObjectTracker { objects: root.audioStreams }

  PwNodePeakMonitor {
    id: outPeakMonitor
    node: root.sink
    enabled: root.open && root.sinkReady
  }

  PwNodePeakMonitor {
    id: inPeakMonitor
    node: root.source
    enabled: root.open && root.sourceReady
  }

  Process {
    id: pactlProc
    command: ["pactl", "-f", "json", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          let data = JSON.parse(text || "")
          root.pactlData = {
            sinks: data.sinks || [],
            sources: data.sources || [],
            cards: data.cards || []
          }
          root.pactlReady = true
        } catch (e) {
          root.pactlReady = false
        }
      }
    }
  }

  Timer {
    id: pactlRefreshTimer
    interval: 600
    onTriggered: root.refreshPactl()
  }

  Timer {
    interval: 3000
    running: root.open && root.currentTab !== 0
    repeat: true
    onTriggered: root.refreshPactl()
  }

  onOpenChanged: if (open) root.refreshPactl()

  // Reset after the close fade finishes (showing), not when open flips,
  // so the panel never flashes back to Mixer on the way out.
  onShowingChanged: {
    if (!showing) {
      currentTab = 0
      expandedPortNode = ""
      expandedCard = ""
    }
  }

  onCurrentTabChanged: {
    expandedPortNode = ""
    expandedCard = ""
    if (open && currentTab !== 0) refreshPactl()
  }

  Rectangle {
    id: bg
    width: 360
    height: 460
    color: Colors.background
    border.color: Colors.border
    border.width: 1
    radius: Settings.rounding.lg
    clip: true

    ColumnLayout {
      anchors.fill: parent
      spacing: 0

      RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 48
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        spacing: 8
        Label {
          text: "Audio"
          color: Colors.foreground
          size: Typography.sizeMD
        }
        Item { Layout.fillWidth: true }
        SegmentedControl {
          segments: root.audioTabs
          currentIndex: root.currentTab
          onSelected: i => root.currentTab = i
          Layout.alignment: Qt.AlignVCenter
          Layout.preferredWidth: 224
        }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Colors.border
      }

      Flickable {
        id: flick
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentHeight: contentCol.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
          id: contentCol
          width: flick.width
          spacing: 0

          AudioMixerTab {
            panel: root
          }

          AudioOutputTab {
            panel: root
          }

          AudioInputTab {
            panel: root
          }

          AudioConfigTab {
            panel: root
          }
        }
      }
    }
  }
}
