pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  property string device: ""
  readonly property real raw: brightness.loaded ? parseFloat(brightness.text()) : 0
  readonly property real reportedMax: maxBrightness.loaded ? parseFloat(maxBrightness.text()) : 1
  readonly property bool ready: device !== "" && brightness.loaded && maxBrightness.loaded && Number.isFinite(raw) && Number.isFinite(reportedMax) && reportedMax > 0
  readonly property real max: Math.max(1, Number.isFinite(reportedMax) ? reportedMax : 1)
  readonly property int reportedLevel: ready ? Math.round((raw / max) * 100) : 0
  property int requestedLevel: -1
  property int pendingLevel: -1
  readonly property int level: requestedLevel >= 1 ? requestedLevel : reportedLevel
  signal adjustmentRequested(int level)

  onReportedLevelChanged: root.clearRequestedLevelIfSettled()

  // Resolve brightnessctl's default once so observations and writes target the same device.
  Process {
    command: ["brightnessctl", "--machine-readable", "info"]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const fields = text.trim().split(",")
        if (fields.length === 5 && fields[1] === "backlight") root.device = fields[0]
      }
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
    brightnessWriter.exec(["brightnessctl", "--device", root.device, "set", target + "%"])
  }

  function clearRequestedLevelIfSettled() {
    if (!root.ready || brightnessWriter.running || root.pendingLevel >= 1 || root.requestedLevel < 1) return

    const roundingTolerance = Math.max(1, Math.ceil(50 / root.max))
    if (Math.abs(root.reportedLevel - root.requestedLevel) <= roundingTolerance) root.requestedLevel = -1
  }

  FileView {
    id: brightness
    path: root.device ? `/sys/class/backlight/${root.device}/brightness` : ""
    watchChanges: true
    onFileChanged: reload()
  }

  FileView {
    id: maxBrightness
    path: root.device ? `/sys/class/backlight/${root.device}/max_brightness` : ""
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
}
