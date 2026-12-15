import "../.."
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

Scope {
  id: root

  default property alias contentData: content.data

  property var screen: Quickshell.primaryScreen || null
  property string namespace: "kettshell-osd"
  property bool enabled: true
  property bool active: false
  property int dismissTimeout: 0
  property int collapseDelay: 520
  property int stackIndex: 0
  property real contentWidth: Sizing.osdHeight
  property color surfaceColor: Qt.rgba(Colors.surface.r, Colors.surface.g, Colors.surface.b, 0.96)
  property color borderColor: Colors.border
  property real rise: root.shown ? 1 : 0
  property real fade: root.shown ? 1 : 0
  property bool closing: false

  readonly property bool shown: root.enabled && root.active
  readonly property bool expanded: root.shown || root.closing
  property alias cardScale: pill.scale

  onShownChanged: {
    if (root.shown) {
      closeTimer.stop()
      root.closing = false
    } else {
      root.closing = true
      closeTimer.restart()
    }
  }
  onEnabledChanged: if (!root.enabled) dismiss()
  onDismissTimeoutChanged: if (root.dismissTimeout <= 0) dismissTimer.stop()

  function show(): void {
    if (!root.enabled) return
    root.active = true
    restartDismissal()
  }

  function keepAlive(): void {
    restartDismissal()
  }

  function restartDismissal(): void {
    if (root.shown && root.dismissTimeout > 0) dismissTimer.restart()
  }

  function dismiss(): void {
    root.active = false
    dismissTimer.stop()
  }

  Behavior on rise {
    NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.12 }
  }
  Behavior on fade {
    NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
  }

  Timer {
    id: dismissTimer
    interval: root.dismissTimeout
    onTriggered: root.dismiss()
  }

  Timer {
    id: closeTimer
    interval: root.collapseDelay
    onTriggered: root.closing = false
  }

  PanelWindow {
    screen: root.screen
    visible: root.shown || root.closing
    anchors { top: true; bottom: true; left: true; right: true }
    color: Colors.transparent
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: pill }
    WlrLayershell.namespace: root.namespace
    WlrLayershell.layer: WlrLayer.Overlay

    ClippingRectangle {
      id: pill
      anchors {
        horizontalCenter: parent.horizontalCenter
        bottom: parent.bottom
        bottomMargin: Sizing.osdBottomMargin + root.stackIndex * (Sizing.osdHeight + Sizing.osdGap)
      }
      height: Sizing.osdHeight
      width: root.expanded ? Math.max(Sizing.osdHeight, root.contentWidth) : height
      radius: root.expanded ? Settings.rounding.lg : height / 2
      color: root.surfaceColor
      border.width: 1
      border.color: root.borderColor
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

      Item {
        id: content
        anchors.fill: parent
      }
    }
  }
}
