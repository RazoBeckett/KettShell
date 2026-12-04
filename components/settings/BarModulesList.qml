import "../.."
import QtQuick
import QtQuick.Layouts

Item {
  id: root

  readonly property var catalog: [
    { id: "brightness", label: "Brightness", icon: "sun" },
    { id: "volume", label: "Sound", icon: "speaker-high" },
    { id: "network", label: "Wi-Fi", icon: "wifi-high" },
    { id: "battery", label: "Battery", icon: "battery-high" },
    { id: "clock", label: "Clock", icon: "clock" }
  ]

  implicitWidth: moduleList.implicitWidth
  implicitHeight: moduleList.contentHeight

  function catalogItem(moduleId) {
    for (let item of root.catalog) {
      if (item.id === moduleId) return item
    }
    return null
  }

  function isVisible(moduleId) {
    let raw = String(Settings.ui.moduleVisibility || "").trim()
    return raw.split(",").indexOf(moduleId) >= 0
  }

  function loadModel() {
    itemsModel.clear()

    let configured = String(Settings.ui.moduleOrder || "").split(",")
    let orderedIds = []
    for (let moduleId of configured) {
      let id = moduleId.trim()
      if (root.catalogItem(id) && orderedIds.indexOf(id) < 0) orderedIds.push(id)
    }
    for (let item of root.catalog) {
      if (orderedIds.indexOf(item.id) < 0) orderedIds.push(item.id)
    }

    for (let id of orderedIds) {
      let item = root.catalogItem(id)
      itemsModel.append({
        moduleId: item.id,
        label: item.label,
        icon: item.icon,
        enabled: root.isVisible(item.id)
      })
    }
  }

  function saveOrder() {
    let ids = []
    for (let i = 0; i < itemsModel.count; i++) ids.push(itemsModel.get(i).moduleId)
    Settings.ui.moduleOrder = ids.join(",")
  }

  function saveVisibility() {
    let ids = []
    for (let i = 0; i < itemsModel.count; i++) {
      if (itemsModel.get(i).enabled) ids.push(itemsModel.get(i).moduleId)
    }
    Settings.ui.moduleVisibility = ids.join(",")
  }

  function setEnabled(index, enabled) {
    itemsModel.setProperty(index, "enabled", enabled)
    root.saveVisibility()
  }

  function moveItem(from, to) {
    if (from < 0 || to < 0 || from === to || from >= itemsModel.count || to >= itemsModel.count) return
    itemsModel.move(from, to, 1)
    root.saveOrder()
  }

  ListModel {
    id: itemsModel
  }

  Component.onCompleted: root.loadModel()

  ListView {
    id: moduleList
    anchors.fill: parent
    spacing: 6
    interactive: false
    clip: false
    model: itemsModel
    implicitWidth: 240
    implicitHeight: contentHeight

    delegate: Item {
      id: delegateRoot
      required property string moduleId
      required property string label
      required property string icon
      required property bool enabled
      required property int index

      width: moduleList.width
      height: 48
      property bool dropHovered: false

      DropArea {
        id: dropArea
        anchors.fill: parent
        z: 3

        onEntered: delegateRoot.dropHovered = true
        onExited: delegateRoot.dropHovered = false
        onDropped: function(drop) {
          delegateRoot.dropHovered = false
          if (drop.source && drop.source.originalIndex !== undefined) {
            root.moveItem(drop.source.originalIndex, delegateRoot.index)
          }
        }
      }

      Rectangle {
        id: card
        anchors.fill: parent
        radius: Settings.rounding.md
        color: delegateRoot.dropHovered
          ? Colors.blue
          : (enabled ? Colors.card : Colors.surface)
        border.color: dragHandle.drag.active ? Colors.blue : Colors.border
        border.width: 1
        opacity: dragHandle.drag.active ? 0.86 : (enabled ? 1 : 0.68)
        z: dragHandle.drag.active ? 4 : 1
        property int originalIndex: -1

        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on opacity { NumberAnimation { duration: 120 } }

        MouseArea {
          id: cardClick
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.setEnabled(delegateRoot.index, !delegateRoot.enabled)
        }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 10
          anchors.rightMargin: 10
          spacing: 10

          Text {
            text: delegateRoot.icon
            color: delegateRoot.enabled ? Colors.foreground : Colors.white
            font.family: Typography.icons.family
            font.pixelSize: 16
          }

          Label {
            text: delegateRoot.label
            color: delegateRoot.enabled ? Colors.foreground : Colors.white
            Layout.fillWidth: true
          }

          Toggle {
            checked: delegateRoot.enabled
            onToggled: checked => root.setEnabled(delegateRoot.index, checked)
          }

          Text {
            text: "dots-six-vertical"
            color: dragHandle.containsMouse ? Colors.foreground : Colors.white
            font.family: Typography.icons.family
            font.pixelSize: 18
          }
        }

        MouseArea {
          id: dragHandle
          width: 38
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          anchors.right: parent.right
          hoverEnabled: true
          cursorShape: Qt.SizeVerCursor
          drag.target: card
          drag.axis: Drag.YAxis

          onPressed: card.originalIndex = delegateRoot.index
          onReleased: {
            card.x = 0
            card.y = 0
          }
        }

        Drag.active: dragHandle.drag.active
        Drag.source: card
        Drag.hotSpot.x: card.width / 2
        Drag.hotSpot.y: card.height / 2
      }
    }
  }
}
