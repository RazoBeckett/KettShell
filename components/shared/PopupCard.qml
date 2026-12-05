import "../.."
import Quickshell
import Quickshell.Hyprland
import QtQuick

PopupWindow {
  id: root

  required property Item anchorItem
  required property var barWindow
  property var shell: null
  property string popoutKind: ""
  property int margin: 6
  property int contentWidth: 360
  property int contentHeight: 460

  default property alias contentItem: contentHolder.data

  readonly property bool showing: open || contentHolder.opacity > 0

  visible: showing
  color: Colors.transparent
  implicitWidth: contentWidth
  implicitHeight: contentHeight

  property bool open: false
  property bool focusPrimed: false
  property real morphProgress: root.open ? 1 : 0

  function close() {
    if (root.shell && typeof root.shell.releasePopout === "function") root.shell.releasePopout(root.popoutKind, root.anchorItem)
    else root.open = false
  }

  function primeFocus() {
    if (!open || !backingWindowVisible || focusPrimed) return
    focusPrimed = true
    grab.active = false
    grab.active = true
    contentHolder.forceActiveFocus()
  }

  Shortcut {
    sequence: "Escape"
    onActivated: root.close()
  }

  HyprlandFocusGrab {
    id: grab
    active: root.open
    windows: [root]
    onCleared: root.close()
  }

  onOpenChanged: {
    focusPrimed = false
    if (open) {
      Qt.callLater(root.primeFocus)
    }
  }

  onBackingWindowVisibleChanged: if (open && backingWindowVisible) Qt.callLater(root.primeFocus)

  anchor {
    id: popupAnchor
    window: root.barWindow
    adjustment: PopupAdjustment.Slide
    edges: Edges.Top | Edges.Left
    gravity: Edges.Bottom | Edges.Right
    rect.width: 1
    rect.height: 1

    onAnchoring: {
      if (!root.anchorItem || !root.barWindow || !root.barWindow.contentItem) return

      let popupWidth = root.implicitWidth
      let point = root.barWindow.contentItem.mapFromItem(
        root.anchorItem,
        root.anchorItem.width - popupWidth,
        root.anchorItem.height + root.margin
      )
      let maxX = root.barWindow.width - popupWidth - root.margin

      popupAnchor.rect.x = Math.round(Math.max(root.margin, Math.min(point.x, maxX)))
      popupAnchor.rect.y = Math.round(point.y)
    }
  }

  Item {
    id: contentHolder
    width: root.implicitWidth
    height: root.implicitHeight
    y: -8 * (1 - root.morphProgress)
    opacity: root.open ? 1 : 0
    clip: true
    transform: Scale {
      id: genieScale
      origin.x: contentHolder.width * 0.88
      origin.y: 0
      xScale: 0.92 + root.morphProgress * 0.08
      yScale: 0.88 + root.morphProgress * 0.12
    }

    Behavior on morphProgress {
      NumberAnimation {
        duration: Settings.ui.genie ? 280 : 170
        easing.type: Easing.InOutCubic
      }
    }

    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
  }
}
