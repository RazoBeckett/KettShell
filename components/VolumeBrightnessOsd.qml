import ".."
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

Scope {
  id: root

  property var sink: Pipewire.defaultAudioSink
  property string device: "intel_backlight"
  property bool shown: false
  property string kind: "volume"
  property int value: 0
  property bool muted: false
  property bool observing: false
  property int lastVolume: -1
  property bool lastMuted: false
  property int lastBrightness: -1

  readonly property string brightnessDir: `/sys/class/backlight/${root.device}`
  readonly property bool volumeReady: root.sink && root.sink.ready
  readonly property bool brightnessReady: brightness.loaded && maxBrightness.loaded
  readonly property int volumeLevel: root.volumeReady ? Math.round(root.sink.audio.volume * 100) : 0
  readonly property bool volumeMuted: root.volumeReady && root.sink.audio.muted
  readonly property int brightnessLevel: root.brightnessReady
    ? Math.round((parseFloat(brightness.text()) / parseFloat(maxBrightness.text())) * 100)
    : 0
  readonly property real fraction: Math.max(0, Math.min(1, root.value / 100))
  readonly property string icon: {
    if (root.kind === "brightness") return root.value <= 33 ? "sun-dim" : "sun"
    if (root.muted || root.value === 0) return "speaker-slash"
    if (root.value < 34) return "speaker-low"
    return "speaker-high"
  }
  readonly property color fillColor: root.kind === "brightness" ? Colors.yellow : Colors.blue

  function syncVolume() {
    if (!root.volumeReady) return

    let changed = root.lastVolume >= 0
      && (root.volumeLevel !== root.lastVolume || root.volumeMuted !== root.lastMuted)
    root.lastVolume = root.volumeLevel
    root.lastMuted = root.volumeMuted
    if (root.observing && changed) root.showOsd("volume", root.volumeLevel, root.volumeMuted)
  }

  function syncBrightness() {
    if (!root.brightnessReady) return

    let changed = root.lastBrightness >= 0 && root.brightnessLevel !== root.lastBrightness
    root.lastBrightness = root.brightnessLevel
    if (root.observing && changed) root.showOsd("brightness", root.brightnessLevel, false)
  }

  function showOsd(nextKind, nextValue, nextMuted) {
    root.kind = nextKind
    root.value = Math.max(0, Math.min(100, nextValue))
    root.muted = nextMuted
    root.shown = true
    hideTimer.restart()
  }

  Component.onCompleted: {
    root.syncVolume()
    root.syncBrightness()
    root.observing = true
  }

  onVolumeReadyChanged: root.syncVolume()
  onVolumeLevelChanged: root.syncVolume()
  onVolumeMutedChanged: root.syncVolume()
  onBrightnessReadyChanged: root.syncBrightness()
  onBrightnessLevelChanged: root.syncBrightness()

  Timer {
    id: hideTimer
    interval: 400
    onTriggered: root.shown = false
  }

  PwObjectTracker {
    objects: [root.sink]
  }

  FileView {
    id: brightness
    path: root.brightnessDir + "/brightness"
    watchChanges: true
    onFileChanged: reload()
  }

  FileView {
    id: maxBrightness
    path: root.brightnessDir + "/max_brightness"
    watchChanges: true
    onFileChanged: reload()
  }

  PanelWindow {
    id: osdWindow
    screen: Quickshell.primaryScreen || null
    visible: root.shown
    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }
    color: Colors.transparent
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: card }
    WlrLayershell.namespace: "kettshell-volume-brightness-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
      id: card
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Sizing.osdBottomMargin
      width: Sizing.osdWidth
      height: Sizing.osdHeight
      radius: Settings.rounding.lg
      color: Colors.black
      border.width: 1
      border.color: Colors.border
      clip: true

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Sizing.osdHorizontalPadding
        anchors.rightMargin: Sizing.osdHorizontalPadding
        spacing: Sizing.osdSpacing

        Text {
          Layout.preferredWidth: Sizing.osdIconSize
          text: root.icon
          color: Colors.foreground
          font.family: Typography.icons.family
          font.pixelSize: Sizing.osdIconSize
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: Sizing.osdTrackHeight
          radius: Settings.rounding.sm
          color: Colors.card

          Rectangle {
            width: parent.width * root.fraction
            height: parent.height
            radius: Settings.rounding.sm
            color: root.fillColor
          }
        }

        Label {
          Layout.preferredWidth: 46
          text: root.muted ? "Muted" : root.value + "%"
          color: Colors.white
          useMono: true
          weight: Font.DemiBold
          horizontalAlignment: Text.AlignRight
        }
      }
    }
  }
}
