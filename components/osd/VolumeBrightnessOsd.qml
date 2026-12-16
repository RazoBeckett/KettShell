import "../.."
import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

Scope {
  id: root

  property var screen: null
  property var brightnessSource: null
  property var sink: Pipewire.defaultAudioSink
  property bool fullscreen: false
  property string kind: "volume"
  property int value: 0
  property bool muted: false
  property var lastVolume: null
  property var lastMuted: null
  property var lastBrightness: null

  readonly property int faceWidth: content.implicitWidth + 28
  readonly property real fill: root.kind === "volume" && root.muted ? 0 : Math.max(0, Math.min(1, root.value / 100))
  readonly property color accent: root.kind === "brightness" ? Colors.yellow : Colors.blue
  readonly property color borderColor: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.4)
  readonly property string glyph: {
    if (root.kind === "brightness") return root.value <= 33 ? "sun-dim" : "sun"
    if (root.muted || root.value === 0) return "speaker-slash"
    return root.value < 34 ? "speaker-low" : "speaker-high"
  }
  readonly property string valueText: root.kind === "volume" && root.muted ? "Muted" : root.value + "%"
  readonly property bool sinkReady: root.sink && root.sink.ready

  onSinkChanged: resetVolumeBaseline()
  onBrightnessSourceChanged: resetBrightnessBaseline()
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
    osd.show()
  }

  function resetBrightnessBaseline(): void {
    root.lastBrightness = root.brightnessSource && root.brightnessSource.ready
      ? Number(root.brightnessSource.level) : null
  }

  function observeBrightness(): void {
    if (!root.brightnessSource || !root.brightnessSource.ready) return
    const brightness = Number(root.brightnessSource.level)
    const changed = root.lastBrightness !== null && brightness !== root.lastBrightness
    root.lastBrightness = brightness
    if (!changed || !root.fullscreen) return

    root.kind = "brightness"
    root.value = root.brightnessSource.level
    root.muted = false
    osd.show()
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
    function onLevelChanged() { root.observeBrightness() }
    function onAdjustmentRequested(level) {
      root.lastBrightness = Number(level)
      if (!root.fullscreen) return
      root.kind = "brightness"
      root.value = level
      root.muted = false
      osd.show()
    }
  }

  PwObjectTracker { objects: [root.sink] }

  Osd {
    id: osd
    screen: root.screen
    namespace: "kettshell-volume-brightness"
    enabled: root.fullscreen
    dismissTimeout: 1400
    stackIndex: 1
    contentWidth: root.faceWidth
    borderColor: root.borderColor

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
        Behavior on color { ColorAnimation { duration: 300 } }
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

      LabelMorph {
        Layout.alignment: Qt.AlignVCenter
        text: root.valueText
        useMono: true
        size: Typography.sizeSM
        color: Colors.white
        duration: 160
        easingType: Easing.OutCubic
        interruptOnUpdate: true
      }
    }
  }
}
