import "../.."
import QtQuick
import QtQuick.Controls

Item {
  id: root

  property var items: []
  property int currentIndex: -1
  property string placeholder: "Open menu"
  property string side: "auto"
  property bool open: false
  property int minimumMenuWidth: 200
  property int rowHeight: 32
  property int menuPadding: 6
  property int menuGap: 6
  property int maximumMenuHeight: 240

  signal selected(int index, var item)
  signal toggled(bool open)

  readonly property int itemCount: items ? items.length : 0
  readonly property string currentLabel: {
    if (currentIndex < 0 || currentIndex >= itemCount) return placeholder
    return itemLabel(items[currentIndex])
  }
  readonly property int panelWidth: Math.max(width, minimumMenuWidth)
  readonly property int contentHeight: {
    let height = Math.max(0, itemCount - 1)
    for (let i = 0; i < itemCount; i++) {
      let item = items[i]
      height += item && item.description ? rowHeight + 8 : rowHeight
    }
    return height
  }
  readonly property int panelHeight: Math.min(contentHeight + menuPadding * 2, maximumMenuHeight)
  readonly property string resolvedSide: {
    if (side !== "auto") return side
    return openSpaceBelow < panelHeight && openSpaceAbove > openSpaceBelow ? "top" : "bottom"
  }
  readonly property var hostWindow: Window.window
  readonly property point windowPosition: hostWindow ? root.mapToItem(hostWindow.contentItem, 0, 0) : Qt.point(0, 0)
  readonly property real openSpaceAbove: windowPosition.y
  readonly property real openSpaceBelow: hostWindow ? hostWindow.height - windowPosition.y - height : 0

  implicitWidth: minimumMenuWidth
  implicitHeight: 28
  z: open ? 20 : 0

  function itemLabel(item) {
    if (!item) return ""
    return String(item.label || item.id || "")
  }

  function choose(index) {
    if (index < 0 || index >= itemCount) return
    let item = items[index]
    if (item && typeof item.onSelect === "function") item.onSelect()
    root.toggled(false)
    root.selected(index, item)
  }

  Rectangle {
    id: trigger
    width: root.width
    height: root.height
    radius: Settings.rounding.sm
    color: triggerMouse.containsMouse ? Colors.card : Colors.background
    border.color: Colors.border
    border.width: 1

    Label {
      anchors.left: parent.left
      anchors.leftMargin: 10
      anchors.right: chevron.left
      anchors.rightMargin: 8
      anchors.verticalCenter: parent.verticalCenter
      text: root.currentLabel
      color: Colors.foreground
      size: Typography.sizeXS
      elide: Text.ElideRight
    }

    Text {
      id: chevron
      anchors.right: parent.right
      anchors.rightMargin: 10
      anchors.verticalCenter: parent.verticalCenter
      text: "caret-down"
      color: Colors.white
      font.family: Typography.icons.family
      font.pixelSize: 12
      rotation: root.open ? 180 : 0
      Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }

    MouseArea {
      id: triggerMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.toggled(!root.open)
    }
  }

  Popup {
    id: menu
    parent: root
    x: root.resolvedSide === "right" ? root.width + root.menuGap
       : root.resolvedSide === "left" ? -width - root.menuGap : 0
    y: root.resolvedSide === "top" ? -height - root.menuGap
       : root.resolvedSide === "bottom" ? root.height + root.menuGap : 0
    width: root.panelWidth
    height: root.panelHeight
    padding: root.menuPadding
    margins: 6
    modal: false
    focus: false
    visible: root.open
    closePolicy: Popup.CloseOnPressOutside
    transformOrigin: root.resolvedSide === "top" ? Item.BottomLeft
                     : root.resolvedSide === "left" ? Item.TopRight
                     : Item.TopLeft

    enter: Transition {
      ParallelAnimation {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 150; easing.type: Easing.OutCubic }
        NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 150; easing.type: Easing.OutCubic }
      }
    }
    exit: Transition {
      ParallelAnimation {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120; easing.type: Easing.InCubic }
        NumberAnimation { property: "scale"; from: 1; to: 0.97; duration: 120; easing.type: Easing.InCubic }
      }
    }

    background: Rectangle {
      radius: Settings.rounding.md
      color: Colors.surface
      border.color: Colors.border
      border.width: 1
    }

    contentItem: Flickable {
      id: menuView
      contentWidth: width
      contentHeight: menuColumn.implicitHeight
      boundsBehavior: Flickable.StopAtBounds
      clip: true

      ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded
      }

      Column {
        id: menuColumn
        width: menuView.width
        spacing: 1

        Repeater {
          model: root.items

          delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool disabled: Boolean(modelData.disabled)
            readonly property bool destructive: Boolean(modelData.destructive)

            width: menuView.width
            height: modelData.description ? root.rowHeight + 8 : root.rowHeight
            opacity: disabled ? 0.35 : 1

            Rectangle {
              anchors.fill: parent
              radius: Settings.rounding.sm
              color: rowMouse.containsMouse ? Colors.card : Colors.transparent
            }

            Text {
              id: icon
              visible: Boolean(row.modelData.icon)
              anchors.left: parent.left
              anchors.leftMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              text: row.modelData.icon || ""
              color: Colors.white
              font.family: Typography.icons.family
              font.pixelSize: 14
            }

            Label {
              anchors.left: parent.left
              anchors.leftMargin: icon.visible ? 30 : 10
              anchors.right: marker.left
              anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              text: root.itemLabel(row.modelData)
              color: row.destructive ? Colors.red : Colors.foreground
              size: Typography.sizeXS
              elide: Text.ElideRight
            }

            Label {
              visible: Boolean(row.modelData.description)
              anchors.left: parent.left
              anchors.leftMargin: icon.visible ? 30 : 10
              anchors.right: marker.left
              anchors.rightMargin: 8
              anchors.bottom: parent.bottom
              anchors.bottomMargin: 3
              text: row.modelData.description || ""
              color: Colors.white
              size: Typography.sizeXS * 0.85
              elide: Text.ElideRight
            }

            Rectangle {
              id: marker
              visible: row.index === root.currentIndex
              anchors.right: parent.right
              anchors.rightMargin: 9
              anchors.verticalCenter: parent.verticalCenter
              width: 6
              height: 6
              radius: Settings.rounding.xs
              color: Colors.blue
            }

            MouseArea {
              id: rowMouse
              anchors.fill: parent
              enabled: !row.disabled
              hoverEnabled: true
              cursorShape: row.disabled ? Qt.ForbiddenCursor : Qt.PointingHandCursor
              onClicked: root.choose(row.index)
            }
          }
        }
      }
    }

    onClosed: if (root.open) root.toggled(false)
  }
}
