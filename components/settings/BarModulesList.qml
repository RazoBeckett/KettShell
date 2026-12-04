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
  implicitHeight: 64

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
        moduleEnabled: root.isVisible(item.id)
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
      if (itemsModel.get(i).moduleEnabled) ids.push(itemsModel.get(i).moduleId)
    }
    Settings.ui.moduleVisibility = ids.join(",")
  }

  function setEnabled(index, enabled) {
    itemsModel.setProperty(index, "moduleEnabled", enabled)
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
    anchors.left: parent.left
    anchors.right: parent.right
    height: root.implicitHeight
    spacing: 6
    orientation: ListView.Horizontal
    interactive: true
    clip: true
    model: itemsModel
    implicitWidth: contentWidth

    delegate: Item {
      id: delegateRoot
      required property string moduleId
      required property string label
      required property string icon
      required property bool moduleEnabled
      required property int index

      width: 132
      height: moduleList.height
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
        x: 0
        y: 0
        width: parent.width
        height: parent.height
        radius: Settings.rounding.md
        color: delegateRoot.dropHovered
          ? Colors.blue
          : (delegateRoot.moduleEnabled ? Colors.card : Colors.surface)
        border.color: dragHandle.drag.active ? Colors.blue : Colors.border
        border.width: 1
        opacity: dragHandle.drag.active ? 0.86 : (delegateRoot.moduleEnabled ? 1 : 0.68)
        z: dragHandle.drag.active ? 4 : 1
        property int originalIndex: -1

        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on opacity { NumberAnimation { duration: 120 } }

        MouseArea {
          id: cardClick
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.setEnabled(delegateRoot.index, !delegateRoot.moduleEnabled)
        }

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 8
          spacing: 4

          RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
              text: delegateRoot.icon
              color: delegateRoot.moduleEnabled ? Colors.foreground : Colors.white
              font.family: Typography.icons.family
              font.pixelSize: 16
            }

            Label {
              text: delegateRoot.label
              color: delegateRoot.moduleEnabled ? Colors.foreground : Colors.white
              Layout.fillWidth: true
              elide: Text.ElideRight
            }
          }

          RowLayout {
            Layout.fillWidth: true

            Item { Layout.fillWidth: true }

            Toggle {
              checked: delegateRoot.moduleEnabled
              Layout.preferredWidth: 44
              Layout.preferredHeight: 24
              onToggled: checked => root.setEnabled(delegateRoot.index, checked)
            }

            Text {
              text: "dots-six-vertical"
              color: dragHandle.containsMouse ? Colors.foreground : Colors.white
              font.family: Typography.icons.family
              font.pixelSize: 18
              Layout.leftMargin: 4
            }
          }
        }

        MouseArea {
          id: dragHandle
          width: 38
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          anchors.right: parent.right
          hoverEnabled: true
          cursorShape: Qt.SizeHorCursor
          drag.target: card
          drag.axis: Drag.XAxis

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
