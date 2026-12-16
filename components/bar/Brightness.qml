import "../.."
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick

WrapperMouseArea {
  id: root
  acceptedButtons: Qt.LeftButton
  hoverEnabled: true
  cursorShape: Qt.PointingHandCursor

  property var shell: null
  property var barWindow: null
  property bool focused: false
  property bool fallbackIpcTarget: false
  property string screenName: ""

  property string device: "intel_backlight"
  readonly property string dir: `/sys/class/backlight/${device}`
  readonly property real raw: brightness.loaded ? parseFloat(brightness.text()) : 0
  readonly property real reportedMax: maxBrightness.loaded ? parseFloat(maxBrightness.text()) : 1
  readonly property bool ready: brightness.loaded && maxBrightness.loaded && Number.isFinite(raw) && Number.isFinite(reportedMax) && reportedMax > 0
  readonly property real max: Math.max(1, Number.isFinite(reportedMax) ? reportedMax : 1)
  readonly property int reportedLevel: ready ? Math.round((raw / max) * 100) : 0
  property int requestedLevel: -1
  property int pendingLevel: -1
  readonly property int level: requestedLevel >= 1 ? requestedLevel : reportedLevel
  signal adjustmentRequested(int level)
  readonly property string icon: {
    if (!ready) return "sun"
    if (level <= 33) return "sun-dim"
    return "sun"
  }
  readonly property string tipText: root.ready ? root.level + "%" : "-"
  readonly property bool tipHovered: root.containsMouse && !(root.shell && root.shell.activePopoutOwner === root)

  onReportedLevelChanged: root.clearRequestedLevelIfSettled()

  child: PressableItem {
    implicitWidth: Sizing.barHeight
    implicitHeight: Sizing.barHeight
    pressed: root.pressed

    Text {
      anchors.centerIn: parent
      text: root.icon
      color: Colors.foreground
      font.family: Typography.icons.family
      font.pixelSize: 15
    }
  }

  function adjustBrightness(delta) {
    if (!root.ready) return
    root.setBrightnessPct(root.level + delta)
  }

  function setBrightnessPct(pct) {
    if (!root.ready) return
    const next = Math.max(1, Math.min(100, Math.round(pct)))
    if (next === root.level) {
      root.adjustmentRequested(next)
      return
    }

    root.requestedLevel = next
    root.pendingLevel = next
    root.startPendingWrite()
  }

  function startPendingWrite() {
    if (brightnessWriter.running || root.pendingLevel < 1) return

    const target = root.pendingLevel
    root.pendingLevel = -1
    brightnessWriter.exec(["brightnessctl", "set", target + "%"])
  }

  function clearRequestedLevelIfSettled() {
    if (!root.ready || brightnessWriter.running || root.pendingLevel >= 1 || root.requestedLevel < 1) return

    const roundingTolerance = Math.max(1, Math.ceil(50 / root.max))
    if (Math.abs(root.reportedLevel - root.requestedLevel) <= roundingTolerance) root.requestedLevel = -1
  }

  function togglePopout() {
    if (root.shell && typeof root.shell.togglePopout === "function") root.shell.togglePopout("brightness", root)
  }

  onClicked: root.togglePopout()

  onWheel: wheel => {
    if (wheel.angleDelta.y > 0) root.adjustBrightness(5)
    else if (wheel.angleDelta.y < 0) root.adjustBrightness(-5)
  }

  FileView {
    id: brightness
    path: `${root.dir}/brightness`
    watchChanges: true
    onFileChanged: reload()
  }

  FileView {
    id: maxBrightness
    path: `${root.dir}/max_brightness`
  }

  Process {
    id: brightnessWriter
    command: []
    onExited: (exitCode, exitStatus) => {
      if (root.pendingLevel >= 1) root.startPendingWrite()
      else if (exitCode === 0) {
        brightness.reload()
        root.clearRequestedLevelIfSettled()
      }
      else {
        root.requestedLevel = -1
        brightness.reload()
      }
    }
  }

  IpcHandler {
    target: root.focused || root.fallbackIpcTarget ? "brightness" : `brightness-${root.screenName}`

    function increase(): void { root.adjustBrightness(10) }
    function decrease(): void { root.adjustBrightness(-10) }
  }

  Tooltip {
    anchorItem: root
    barWindow: root.barWindow
    text: root.tipText
    hovered: root.tipHovered && root.barWindow !== null
    useMono: true
  }
}
