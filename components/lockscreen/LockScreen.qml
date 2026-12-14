import "../.."
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import QtQuick

Scope {
  id: root

  property bool locked: false
  property bool capturing: false
  property var preferences: Settings.lockscreenPreferences()

  // Shared lock state across all monitor surfaces
  property string mode: "unlocked" // unlocked | capturing | locking | locked | authenticating | unlocking
  property string passwordBuffer: ""
  readonly property int dotCount: passwordBuffer.length
  property int shakeTrigger: 0
  readonly property bool inputBusy: mode === "unlocked" || mode === "capturing" || mode === "locking" || mode === "authenticating" || mode === "unlocking"

  // Shared animation targets so multi-monitor surfaces stay in lockstep
  property real dimProgress: 0
  property real clockTarget: 0
  property bool capsuleVisible: false
  property bool capsuleCollapsed: false
  property bool iconVisible: false
  property bool dotsVisible: true

  property var clockPoses: ({})
  property var entryClockVisible: ({})
  property var exitClockVisible: ({})
  readonly property var monitors: Hyprland.monitors.values
  property var capturedFrames: ({})
  property string capturedClockText: ""
  property var presentedScreens: ({})
  property var settledScreens: ({})
  property int pendingCaptures: 0

  signal captureReady()

  function setClockPose(screenName, textRect, pillRect, font, clock) {
    let next = Object.assign({}, clockPoses)
    next[screenName] = { textRect: textRect, pillRect: pillRect, font: font, clock: clock }
    clockPoses = next
  }

  function clockVisibilityByScreen() {
    let visibility = ({})
    for (let screen of Quickshell.screens) {
      let clock = clockPoses[screen.name]?.clock
      let workspace = monitors.find(monitor => monitor.name === screen.name)?.activeWorkspace
      visibility[screen.name] = (clock?.visible ?? false) && (clock?.opacity ?? 0) > 0
        && (clock?.barWindow?.visible ?? false) && !(workspace?.hasFullscreen ?? false)
    }
    return visibility
  }

  function clockPoseForScreen(screen, width) {
    return clockPoses[screen?.name] ?? {
      textRect: Qt.rect(width - Sizing.barMargin - 53, 7, 40, 16),
      pillRect: Qt.rect(width - Sizing.barMargin - 66, 0, 66, Sizing.barHeight),
      font: Qt.font({ family: Typography.sans.family, pixelSize: Typography.sizeSM, weight: Font.Bold })
    }
  }

  function surfacePresented(screenName, settled) {
    if (!locked) return
    if (mode === "locking" && clockTarget === 0) {
      presentedScreens[screenName] = true
      if (Quickshell.screens.every(screen => presentedScreens[screen.name])) {
        dimProgress = 1
        clockTarget = 1
        entryTimer.elapsedMs = 0
        entryTimer.start()
      }
    } else if (mode === "unlocking") {
      settledScreens[screenName] = settled
      if (Quickshell.screens.every(screen => settledScreens[screen.name])) {
        unlockTimer.stop()
        passwordBuffer = ""
        locked = false
        mode = "unlocked"
        capturedFrames = ({})
      }
    }
  }

  function capturedFrameForScreen(screen) {
    if (!screen) return null
    return capturedFrames[screen.name] || null
  }

  function lock() {
    if (locked || capturing || mode === "unlocking") return

    unlockTimer.stop()
    entryTimer.stop()
    captureStartTimer.stop()
    captureFallbackTimer.stop()

    preferences = Settings.lockscreenPreferences()
    passwordBuffer = ""
    capturedFrames = ({})
    capturedClockText = timeText
    entryClockVisible = clockVisibilityByScreen()
    presentedScreens = ({})
    settledScreens = ({})
    mode = "capturing"
    dimProgress = 0
    clockTarget = 0
    capsuleVisible = false
    capsuleCollapsed = false
    iconVisible = false
    dotsVisible = true

    capturing = true
    pendingCaptures = Quickshell.screens.length

    if (pendingCaptures <= 0) {
      activateLock()
      return
    }

    captureStartTimer.restart()
    captureFallbackTimer.restart()
  }

  function finishScreenCapture(screenName, grabResult) {
    if (!capturing) return
    if (screenName && grabResult) {
      let next = Object.assign({}, capturedFrames)
      next[screenName] = grabResult
      capturedFrames = next
    }
    pendingCaptures = Math.max(0, pendingCaptures - 1)
    if (pendingCaptures === 0) {
      activateLock()
    }
  }

  function activateLock() {
    if (locked) return
    captureStartTimer.stop()
    captureFallbackTimer.stop()
    capturing = false
    pendingCaptures = 0

    mode = "locking"
    locked = true

    if (!pam.active) pam.start()
  }

  function handleKey(event) {
    if (inputBusy) {
      event.accepted = true
      return
    }

    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      event.accepted = true
      if (!pam.responseRequired) return
      let pw = passwordBuffer
      passwordBuffer = ""
      mode = "authenticating"
      pam.respond(pw)
      return
    }

    if (event.key === Qt.Key_Backspace) {
      event.accepted = true
      if (passwordBuffer.length > 0) {
        passwordBuffer = passwordBuffer.slice(0, -1)
      }
      return
    }

    let modifiers = event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)
    if (event.key === Qt.Key_U && modifiers === Qt.ControlModifier) {
      passwordBuffer = ""
      event.accepted = true
      return
    }
    if (modifiers !== Qt.NoModifier) return

    let ch = event.text
    if (ch && ch.length > 0) {
      let code = ch.charCodeAt(0)
      if (code >= 32 && code !== 127) {
        passwordBuffer += ch
        event.accepted = true
      }
    }
  }

  function beginUnlock() {
    if (mode === "unlocking") return
    entryTimer.stop()
    exitClockVisible = clockVisibilityByScreen()
    mode = "unlocking"
    dotsVisible = false
    iconVisible = false
    unlockTimer.elapsedMs = 0
    unlockTimer.start()
  }

  function handleAuthFailure() {
    passwordBuffer = ""
    shakeTrigger += 1
    mode = "locked"
    if (locked && !pam.active) pam.start()
  }

  readonly property string timeText: Qt.formatDateTime(systemClock.date, "hh:mm")

  SystemClock {
    id: systemClock
    precision: SystemClock.Minutes
  }

  PamContext {
    id: pam
    config: "login"

    onCompleted: result => {
      if (!root.locked || root.mode === "unlocking") return
      if (result === PamResult.Success) {
        root.beginUnlock()
      } else {
        root.handleAuthFailure()
      }
    }

    onError: error => {
      if (!root.locked || root.mode === "unlocking") return
      root.handleAuthFailure()
    }
  }

  // Let the transparent capture hosts map before requesting a still frame.
  Timer {
    id: captureStartTimer
    interval: 1
    repeat: false
    onTriggered: root.captureReady()
  }

  // Fallback: never delay locking beyond 300ms if screencopy fails or is unsupported
  Timer {
    id: captureFallbackTimer
    interval: 300
    repeat: false
    onTriggered: root.activateLock()
  }

  // Entry sequence: +160ms capsule springs out, +300ms lock icon fades in
  Timer {
    id: entryTimer
    property int elapsedMs: 0
    interval: 20
    repeat: true
    onTriggered: {
      elapsedMs += interval
      if (elapsedMs >= 160 && !root.capsuleVisible) {
        root.capsuleVisible = true
      }
      if (elapsedMs >= 300) {
        root.iconVisible = true
        if (root.mode === "locking") root.mode = "locked"
        stop()
      }
    }
  }

  // Unlock sequence:
  // 0ms: dots & icon fade (~90ms)
  // +90ms: capsule collapses to small blob
  // +190ms: capsule scales out to nothing, clock springs back to top right
  // +440ms: the complete background fades into the frozen desktop (~250ms).
  // Surfaces release the lock after two settled frame swaps.
  Timer {
    id: unlockTimer
    property int elapsedMs: 0
    interval: 20
    repeat: true
    onTriggered: {
      elapsedMs += interval
      if (elapsedMs >= 90 && !root.capsuleCollapsed) {
        root.capsuleCollapsed = true
      }
      if (elapsedMs >= 190 && root.capsuleVisible) {
        root.capsuleVisible = false
        root.clockTarget = 0
      }
      if (elapsedMs >= 440 && root.dimProgress > 0) {
        root.dimProgress = 0
      }

    }
  }

  // Offscreen-transparent per-screen capture host using ScreencopyView + grabToImage
  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: captureWin
      required property var modelData
      screen: modelData
      visible: root.capturing

      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      color: Colors.transparent
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.exclusionMode: ExclusionMode.Ignore
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore
      mask: Region {}

      property bool grabStarted: false

      function triggerGrab() {
        if (grabStarted || !screencopy.hasContent || !root.capturing) return
        grabStarted = true
        let screenName = captureWin.screen ? captureWin.screen.name : ""
        let targetW = Math.max(1, screencopy.sourceSize.width > 0 ? screencopy.sourceSize.width : captureWin.width)
        let targetH = Math.max(1, screencopy.sourceSize.height > 0 ? screencopy.sourceSize.height : captureWin.height)
        let ok = screencopy.grabToImage(result => {
          root.finishScreenCapture(screenName, result)
        }, Qt.size(targetW, targetH))
        if (!ok) {
          root.finishScreenCapture(screenName, null)
        }
      }

      Connections {
        target: root
        function onCaptureReady() {
          captureWin.grabStarted = false
          if (!root.capturing || !captureWin.screen) return
          screencopy.captureSource = captureWin.screen
          screencopy.captureFrame()
        }
        function onCapturingChanged() {
          if (!root.capturing) {
            captureWin.grabStarted = false
            screencopy.captureSource = null
          }
        }
      }

      Item {
        anchors.fill: parent
        opacity: 0

        ScreencopyView {
          id: screencopy
          anchors.fill: parent
          live: false
          paintCursor: false
          captureSource: null

          onHasContentChanged: {
            if (hasContent && root.capturing) {
              Qt.callLater(captureWin.triggerGrab)
            }
          }
        }
      }
    }
  }

  IpcHandler {
    target: "lockscreen"

    function lock(): void {
      root.lock()
    }

    function isLocked(): string {
      return root.locked ? "1" : "0"
    }
  }

  GlobalShortcut {
    appid: "quickshell"
    name: "lock-screen"
    description: "Lock screen"
    onPressed: root.lock()
  }

  WlSessionLock {
    id: sessionLock
    locked: root.locked

    surface: Component {
      LockSurface {
        lockRoot: root
      }
    }
  }
}
