pragma ComponentBehavior: Bound
import "../.."
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

PanelWindow {
  id: root

  required property var barWindow
  required property var shell
  property string targetKind: ""
  property Item targetItem: null
  property int margin: 6
  property int maxPanelWidth: 420
  property int maxPanelHeight: 480
  property int morphDuration: 280

  property bool windowShown: false
  property bool geometryReady: false
  property bool closing: false
  property bool activeIsA: true
  property string kindA: ""
  property string kindB: ""
  property string shownKind: ""
  property Item fadeOutLoader: null

  readonly property bool open: targetKind !== "" && targetItem !== null
  readonly property Loader activeLoader: activeIsA ? slotA : slotB

  visible: windowShown
  color: Colors.transparent
  screen: barWindow ? barWindow.screen : null
  implicitHeight: Sizing.barHeight + maxPanelHeight + margin * 2
  // The popup shares the top strip with the bar but sits one layer below it.
  // A PopupWindow is a child of the bar and is always stacked above it, so on
  // Wayland it permanently swallowed clicks on the bar icons (window masks are
  // unsupported there). A sibling layer surface lets the bar keep its input.
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.exclusionMode: ExclusionMode.Ignore
  WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  anchors {
    top: true
    left: true
    right: true
  }

  function componentForKind(kind) {
    if (kind === "brightness") return brightnessPanel
    if (kind === "volume") return volumePanel
    if (kind === "wifi") return wifiPanel
    if (kind === "bluetooth") return bluetoothPanel
    if (kind === "battery") return batteryPanel
    return undefined
  }

  function setKind(loader, kind) {
    if (loader === slotA) kindA = kind
    else if (loader === slotB) kindB = kind
  }

  function iconRect(item) {
    if (!item || !barWindow || !barWindow.contentItem) return null
    let point = barWindow.contentItem.mapFromItem(item, 0, 0)
    return {
      x: Math.round(point.x),
      y: Math.round(point.y),
      width: Math.round(item.width),
      height: Math.round(item.height)
    }
  }

  function applyTarget() {
    if (!geometryReady || !open || !targetItem || !barWindow || !barWindow.contentItem) return
    let loader = activeLoader
    if (!loader || !loader.item) return

    let panelWidth = Math.min(loader.item.implicitWidth, maxPanelWidth)
    let panelHeight = Math.min(loader.item.implicitHeight, maxPanelHeight)
    let point = barWindow.contentItem.mapFromItem(targetItem, 0, 0)
    let x = point.x + targetItem.width - panelWidth
    x = Math.round(Math.max(margin, Math.min(x, barWindow.width - panelWidth - margin)))

    card.x = x
    card.y = Math.round(point.y + targetItem.height + margin)
    card.width = Math.round(panelWidth)
    card.height = Math.round(panelHeight)
  }

  function showPanel(kind, opening) {
    let incoming
    let outgoing
    if (opening) {
      activeIsA = true
      incoming = slotA
      outgoing = slotB
    } else {
      incoming = activeIsA ? slotB : slotA
      outgoing = activeIsA ? slotA : slotB
      activeIsA = !activeIsA
    }

    setKind(incoming, kind)
    shownKind = kind
    incoming.opacity = 0
    fadeInAnimation.stop()
    fadeInTarget.target = incoming
    fadeInAnimation.restart()
    fadeOutAnimation.stop()
    fadeOutLoader = outgoing
    fadeOutAnimation.target = outgoing
    fadeOutAnimation.restart()
    Qt.callLater(root.applyTarget)
  }

  function beginClose() {
    if (closing) return
    closing = true
    fadeInAnimation.stop()
    fadeOutAnimation.stop()
    fadeOutLoader = null
    closeAnimation.restart()
  }

  function finishClose() {
    fadeInAnimation.stop()
    fadeOutAnimation.stop()
    closeAnimation.stop()
    fadeOutLoader = null
    windowShown = false
    card.opacity = 1
    kindA = ""
    kindB = ""
    activeIsA = true
    shownKind = ""
    closing = false
    geometryReady = false
  }

  function close() {
    if (shell && typeof shell.releasePopout === "function") shell.releasePopout()
  }

  function primeFocus() {
    if (!open || !backingWindowVisible) return
    keyScope.forceActiveFocus()
  }

  function sync() {
    if (targetKind === "" || !targetItem) {
      if (windowShown && !closing) beginClose()
      return
    }
    if (closing) {
      closeAnimation.stop()
      finishClose()
    }

    if (!windowShown) {
      geometryReady = false
      let rect = iconRect(targetItem)
      card.x = rect ? rect.x : 0
      card.y = rect ? rect.y : 0
      card.width = rect ? rect.width : 30
      card.height = rect ? rect.height : 30
      card.opacity = 0
      windowShown = true
      showPanel(targetKind, true)
      Qt.callLater(function() {
        if (!root.open) return
        root.geometryReady = true
        root.applyTarget()
        card.opacity = 1
        root.primeFocus()
      })
      return
    }

    if (shownKind !== targetKind) showPanel(targetKind, false)
    else applyTarget()
  }

  onTargetItemChanged: syncTimer.restart()

  onTargetKindChanged: syncTimer.restart()

  Timer {
    id: syncTimer
    interval: 0
    onTriggered: root.sync()
  }

  onBackingWindowVisibleChanged: if (open && backingWindowVisible) Qt.callLater(root.primeFocus)

  Shortcut {
    sequence: "Escape"
    enabled: root.open
    onActivated: root.close()
  }

  HyprlandFocusGrab {
    active: root.open
    windows: [root, root.barWindow]
    onCleared: root.close()
  }

  Rectangle {
    id: card
    x: 0
    y: 0
    width: 360
    height: 108
    color: Colors.background
    border.color: Colors.border
    border.width: 1
    radius: Settings.rounding.lg
    clip: true

    Behavior on x {
      enabled: root.geometryReady
      NumberAnimation {
        duration: root.morphDuration
        easing.type: Easing.OutCubic
      }
    }

    Behavior on y {
      enabled: root.geometryReady
      NumberAnimation {
        duration: root.morphDuration
        easing.type: Easing.OutCubic
      }
    }

    Behavior on width {
      enabled: root.geometryReady
      NumberAnimation {
        duration: root.morphDuration
        easing.type: Easing.OutCubic
      }
    }

    Behavior on height {
      enabled: root.geometryReady
      NumberAnimation {
        duration: root.morphDuration
        easing.type: Easing.OutCubic
      }
    }

    FocusScope {
      id: keyScope
      anchors.fill: parent

      Loader {
        id: slotA
        x: card.width - width
        y: 0
        opacity: 0
        sourceComponent: root.componentForKind(root.kindA)
        onLoaded: if (root.open && root.geometryReady && root.activeIsA) root.applyTarget()
      }

      Loader {
        id: slotB
        x: card.width - width
        y: 0
        opacity: 0
        sourceComponent: root.componentForKind(root.kindB)
        onLoaded: if (root.open && root.geometryReady && !root.activeIsA) root.applyTarget()
      }
    }
  }

  // The popup owns all input below the bar, so a press outside the card is what
  // closes it instead of clicking through to whatever is underneath.
  MouseArea {
    anchors.fill: parent
    z: -1
    onPressed: root.close()
  }

  SequentialAnimation {
    id: fadeInAnimation
    PauseAnimation { duration: 40 }
    NumberAnimation { id: fadeInTarget; property: "opacity"; to: 1; duration: 140; easing.type: Easing.OutCubic }
  }

  NumberAnimation {
    id: fadeOutAnimation
    property: "opacity"
    to: 0
    duration: 100
    easing.type: Easing.OutCubic
    onFinished: {
      if (root.fadeOutLoader) {
        root.setKind(root.fadeOutLoader, "")
        root.fadeOutLoader = null
      }
    }
  }

  // Closing only fades the card, which keeps its size and position.
  NumberAnimation {
    id: closeAnimation
    target: card
    property: "opacity"
    to: 0
    duration: 120
    easing.type: Easing.OutCubic
    onFinished: root.finishClose()
  }

  Component {
    id: brightnessPanel
    BrightnessPanel { open: root.open; shell: root.shell }
  }
  Component {
    id: volumePanel
    VolumePanel { open: root.open; shell: root.shell }
  }
  Component {
    id: wifiPanel
    WifiPanel { open: root.open; shell: root.shell }
  }
  Component {
    id: bluetoothPanel
    BluetoothPanel { open: root.open; shell: root.shell }
  }
  Component {
    id: batteryPanel
    BatteryPanel { open: root.open; shell: root.shell }
  }
}
