import "../.."
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

Scope {
  id: root

  property var screen: null
  property var brightnessSource: null
  property var sink: Pipewire.defaultAudioSink
  property bool fullscreen: false
  property bool requested: false
  property bool expanded: false
  property bool closing: false
  property string kind: "volume"
  property int value: 0
  property bool muted: false
  property var lastVolume: null
  property var lastMuted: null
  property var lastBrightness: null

  readonly property bool shown: root.fullscreen && root.requested
  readonly property real rise: motion.rise
  readonly property real fade: motion.fade
  readonly property int faceWidth: content.implicitWidth + 28
  readonly property real fill: root.kind === "volume" && root.muted ? 0 : Math.max(0, Math.min(1, root.value / 100))
  readonly property color accent: root.kind === "brightness" ? Colors.yellow : Colors.blue
  readonly property string glyph: {
    if (root.kind === "brightness") return root.value <= 33 ? "sun-dim" : "sun"
    if (root.muted || root.value === 0) return "speaker-slash"
    return root.value < 34 ? "speaker-low" : "speaker-high"
  }
  readonly property string valueText: root.kind === "volume" && root.muted ? "Muted" : root.value + "%"
  readonly property bool sinkReady: root.sink && root.sink.ready

  onShownChanged: shown ? showOsd() : hideOsd()
  onSinkChanged: resetVolumeBaseline()
  onBrightnessSourceChanged: resetBrightnessBaseline()
  onFullscreenChanged: if (!root.fullscreen) {
    root.requested = false
    dismissTimer.stop()
  }
  Component.onCompleted: {
    resetVolumeBaseline()
    resetBrightnessBaseline()
  }

  function resetVolumeBaseline(): void {
    root.lastVolume = root.sinkReady ? Number(root.sink.audio.volume) : null
    root.lastMuted = root.sinkReady ? root.sink.audio.muted : null
  }

  function observeVolume(): void {
    if (!root.sinkReady) return
    const volume = Number(root.sink.audio.volume)
    const muted = root.sink.audio.muted
    const changed = root.lastVolume !== null && volume !== root.lastVolume
      || root.lastMuted !== null && muted !== root.lastMuted
    root.lastVolume = volume
    root.lastMuted = muted
    if (!changed || !root.fullscreen) return

    root.kind = "volume"
    root.value = Math.round(volume * 100)
    root.muted = muted
    root.requested = true
    dismissTimer.restart()
  }

  function resetBrightnessBaseline(): void {
    root.lastBrightness = root.brightnessSource && root.brightnessSource.ready
      ? Number(root.brightnessSource.raw) : null
  }

  function observeBrightness(): void {
    if (!root.brightnessSource || !root.brightnessSource.ready) return
    const brightness = Number(root.brightnessSource.raw)
    const changed = root.lastBrightness !== null && brightness !== root.lastBrightness
    root.lastBrightness = brightness
    if (!changed || !root.fullscreen) return

    root.kind = "brightness"
    root.value = root.brightnessSource.level
    root.muted = false
    root.requested = true
    dismissTimer.restart()
  }

  function showOsd(): void {
    closeTimer.stop()
    root.closing = false
    root.expanded = true
  }

  function hideOsd(): void {
    root.closing = true
    closeTimer.restart()
  }

  OsdMotion {
    id: motion
    shown: root.shown
  }

  Connections {
    target: root.sink
    function onReadyChanged() { root.resetVolumeBaseline() }
  }

  Connections {
    target: root.sink ? root.sink.audio : null
    function onVolumeChanged() { root.observeVolume() }
    function onMutedChanged() { root.observeVolume() }
  }

  Connections {
    target: root.brightnessSource
    function onReadyChanged() { root.resetBrightnessBaseline() }
    function onRawChanged() { root.observeBrightness() }
  }

  PwObjectTracker { objects: [root.sink] }

  Timer {
    id: dismissTimer
    interval: 1400
    onTriggered: root.requested = false
  }

  Timer {
    id: closeTimer
    interval: 520
    onTriggered: {
      root.expanded = false
      root.closing = false
    }
  }

  PanelWindow {
    screen: root.screen
    visible: root.shown || root.closing
    anchors { top: true; bottom: true; left: true; right: true }
    color: Colors.transparent
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: pill }
    WlrLayershell.namespace: "kettshell-volume-brightness"
    WlrLayershell.layer: WlrLayer.Overlay

    ClippingRectangle {
      id: pill
      anchors {
        horizontalCenter: parent.horizontalCenter
        bottom: parent.bottom
        bottomMargin: Sizing.osdBottomMargin + Sizing.osdHeight + Sizing.osdGap
      }
      height: Sizing.osdHeight
      width: root.expanded ? root.faceWidth : height
      radius: root.expanded ? Settings.rounding.lg : height / 2
      color: Qt.rgba(Colors.surface.r, Colors.surface.g, Colors.surface.b, 0.96)
      border.width: 1
      border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.4)
      contentUnderBorder: true
      opacity: root.fade
      transform: Translate { y: 130 * (1 - root.rise) }

      Behavior on width {
        enabled: root.shown
        NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
      }
      Behavior on radius {
        enabled: root.shown
        NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.12 }
      }
      Behavior on border.color { ColorAnimation { duration: 300 } }

      RowLayout {
        id: content
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 }
        spacing: 10

        Text {
          Layout.preferredWidth: 22
          text: root.glyph
          color: root.accent
          font.family: Typography.icons.family
          font.pixelSize: 18
        }

        Item {
          id: progressTrack
          Layout.preferredWidth: 78
          Layout.preferredHeight: 4

          Rectangle {
            anchors.fill: parent
            radius: Settings.rounding.sm
            color: Colors.card
          }
          Rectangle {
            width: progressTrack.width * root.fill
            height: parent.height
            radius: Settings.rounding.sm
            color: root.accent
            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
          }
        }

        Label {
          Layout.alignment: Qt.AlignVCenter
          text: root.valueText
          useMono: true
          color: Colors.white
        }
      }
    }
  }
}
