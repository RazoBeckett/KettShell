import "../.."
import Quickshell
import QtQuick
import QtQuick.Layouts

ColumnLayout {
  id: root
  required property var panel

  Layout.fillWidth: true
  Layout.leftMargin: 16
  Layout.rightMargin: 16
  Layout.topMargin: 12
  Layout.bottomMargin: 16
  spacing: 8
  visible: root.panel.currentTab === 3

  Label {
    text: "CONFIGURATION"
    color: Colors.white
    size: Typography.sizeXS
  }

  ColumnLayout {
    Layout.fillWidth: true
    spacing: 8
    visible: root.panel.pactlReady

    Repeater {
      model: ScriptModel {
        values: root.panel.showing && root.panel.currentTab === 3 ? root.panel.audioCards : []
      }
      delegate: Rectangle {
        required property var modelData
        required property int index
        readonly property var cfgCard: modelData
        readonly property var cProfiles: root.panel.cardProfiles(modelData)
        readonly property bool cardOpen: root.panel.expandedCard === (modelData ? modelData.name : "")
        Layout.fillWidth: true
        Layout.preferredHeight: cfgCardCol.implicitHeight + 16
        z: cardOpen ? 10 : 0
        radius: Settings.rounding.md
        color: Colors.card
        border.color: Colors.border
        border.width: 1

        ColumnLayout {
          id: cfgCardCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.leftMargin: 10
          anchors.rightMargin: 10
          anchors.topMargin: 8
          spacing: 6

          Label {
            text: root.panel.cardLabel(cfgCard)
            color: Colors.foreground
            elide: Text.ElideRight
            Layout.fillWidth: true
          }

          RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Label {
              text: "Profile:"
              color: Colors.white
              size: Typography.sizeXS
              Layout.alignment: Qt.AlignTop
              Layout.topMargin: 7
            }

            OriginDropdown {
              Layout.fillWidth: true
              items: cProfiles.map(profile => ({ id: profile.name, label: profile.description || profile.name }))
              currentIndex: cProfiles.findIndex(profile => profile.name === cfgCard.active_profile)
              placeholder: "-"
              side: "auto"
              open: cardOpen
              onToggled: next => root.panel.expandedCard = next ? cfgCard.name : ""
              onSelected: (index, item) => root.panel.setCardProfile(cfgCard.name, item.id)
            }
          }
        }
      }
    }
  }

  Label {
    visible: !root.panel.pactlReady
    text: "Configuration unavailable"
    color: Colors.white
  }

  Label {
    visible: root.panel.pactlReady && root.panel.audioCards.length === 0
    text: "No audio devices found"
    color: Colors.white
  }
}
