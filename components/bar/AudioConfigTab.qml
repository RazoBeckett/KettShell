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
            }

            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 28
              radius: Settings.rounding.sm
              color: cfgProfMa.containsMouse ? Colors.surface : Colors.background
              border.color: Colors.border
              border.width: 1

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 6

                Label {
                  text: root.panel.cardProfileDescription(cfgCard)
                  color: Colors.foreground
                  size: Typography.sizeXS
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }

                Text {
                  text: cardOpen ? "caret-up" : "caret-down"
                  color: Colors.white
                  font.family: Typography.icons.family
                  font.pixelSize: 12
                }
              }

              MouseArea {
                id: cfgProfMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.panel.expandedCard = cardOpen ? "" : cfgCard.name
              }
            }
          }

          ColumnLayout {
            visible: cardOpen
            Layout.fillWidth: true
            spacing: 2

            Repeater {
              model: cProfiles
              delegate: Rectangle {
                required property var modelData
                required property int index
                readonly property bool isCurrent: modelData.name === cfgCard.active_profile
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: Settings.rounding.sm
                color: cfgOptMa.containsMouse && !isCurrent ? Colors.surface : Colors.transparent
                opacity: modelData.available ? 1 : 0.45

                RowLayout {
                  anchors.fill: parent
                  anchors.leftMargin: 8
                  anchors.rightMargin: 8
                  spacing: 8

                  Label {
                    text: modelData.description || modelData.name
                    color: isCurrent ? Colors.blue : Colors.foreground
                    size: Typography.sizeXS
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                  }

                  Text {
                    visible: isCurrent
                    text: "check"
                    color: Colors.blue
                    font.family: Typography.icons.family
                    font.pixelSize: 12
                  }
                }

                MouseArea {
                  id: cfgOptMa
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.panel.setCardProfile(cfgCard.name, modelData.name)
                }
              }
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
