import "../.."
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

Rectangle {
  id: root
  required property var panel
  required property var modelData
  required property int index
  property bool isSink: true

  readonly property var devNode: modelData
  readonly property var activeNode: isSink ? root.panel.sink : root.panel.source
  readonly property bool isActive: activeNode && devNode && activeNode.id === devNode.id
  readonly property bool dMuted: devNode && devNode.audio ? devNode.audio.muted : false
  readonly property real dVol: devNode && devNode.audio ? devNode.audio.volume : 0
  readonly property real dFraction: dMuted ? 0 : Math.max(0, Math.min(1, dVol))
  readonly property var dPorts: root.panel.nodePorts(devNode, isSink)
  readonly property string dActivePort: root.panel.nodeActivePort(devNode, isSink)
  readonly property bool portsOpen: root.panel.expandedPortNode === (devNode ? devNode.name : "")
  readonly property string deviceIcon: isSink ? root.panel.sinkIcon(devNode) : root.panel.sourceIcon(devNode)
  readonly property string muteIcon: {
    if (isSink) return dMuted ? "speaker-slash" : "speaker-high"
    return dMuted ? "microphone-slash" : "microphone"
  }

  Layout.fillWidth: true
  Layout.preferredHeight: devCardCol.implicitHeight + 16
  radius: Settings.rounding.md
  color: Colors.card
  border.color: isActive ? Colors.blue : Colors.border
  border.width: 1

  function setDefault() {
    if (isSink) root.panel.setDefaultSink(devNode)
    else root.panel.setDefaultSource(devNode)
  }

  function setPort(portName) {
    if (isSink) root.panel.setSinkPort(devNode.name, portName)
    else root.panel.setSourcePort(devNode.name, portName)
  }

  ColumnLayout {
    id: devCardCol
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.leftMargin: 10
    anchors.rightMargin: 10
    anchors.topMargin: 8
    spacing: 6

    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      Text {
        text: root.deviceIcon
        color: root.isActive ? Colors.blue : Colors.foreground
        font.family: Typography.icons.family
        font.pixelSize: 16
      }

      Label {
        text: root.panel.nodeLabel(root.devNode)
        color: Colors.foreground
        elide: Text.ElideRight
        Layout.fillWidth: true
      }

      Rectangle {
        width: 28
        height: 28
        radius: Settings.rounding.sm
        color: root.isActive ? Colors.blue : (defMa.containsMouse ? Colors.surface : Colors.transparent)
        border.color: root.isActive ? Colors.blue : Colors.border
        border.width: 1
        Text {
          anchors.centerIn: parent
          text: "check"
          color: root.isActive ? Colors.black : Colors.white
          font.family: Typography.icons.family
          font.pixelSize: 14
        }
        MouseArea {
          id: defMa
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.setDefault()
        }
      }

      Rectangle {
        width: 28
        height: 28
        radius: Settings.rounding.sm
        color: devMuteMa.containsMouse ? Colors.surface : Colors.transparent
        border.color: Colors.border
        border.width: 1
        Text {
          anchors.centerIn: parent
          text: root.muteIcon
          color: root.dMuted ? Colors.white : Colors.foreground
          font.family: Typography.icons.family
          font.pixelSize: 14
        }
        MouseArea {
          id: devMuteMa
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.panel.toggleNodeMute(root.devNode)
        }
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      Slider {
        Layout.fillWidth: true
        Layout.preferredHeight: 20
        fraction: root.dFraction
        ready: root.devNode && root.devNode.ready
        trackHeight: 4
        thumbBaseWidth: 18
        thumbBaseHeight: 12
        fillColor: root.dMuted ? Colors.white : Colors.blue
        onMoved: f => root.panel.setNodeFraction(root.devNode, f)
      }

      Label {
        text: root.dMuted ? "0%" : Math.round(root.dVol * 100) + "%"
        color: Colors.white
        useMono: true
        size: Typography.sizeXS
        Layout.preferredWidth: 36
        horizontalAlignment: Text.AlignRight
      }
    }

    ObsMeter {
      Layout.fillWidth: true
      Layout.preferredHeight: 9
      peaks: devPeak.peaks
      muted: root.dMuted
      showTicks: false
    }

    ColumnLayout {
      visible: root.dPorts.length > 0
      Layout.fillWidth: true
      spacing: 4

      RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Label {
          text: "Port:"
          color: Colors.white
          size: Typography.sizeXS
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 28
          radius: Settings.rounding.sm
          color: portMa.containsMouse ? Colors.surface : Colors.background
          border.color: Colors.border
          border.width: 1

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 6

            Label {
              text: root.panel.portDescription(root.dPorts, root.dActivePort)
              color: Colors.foreground
              size: Typography.sizeXS
              elide: Text.ElideRight
              Layout.fillWidth: true
            }

            Text {
              text: root.portsOpen ? "caret-up" : "caret-down"
              color: Colors.white
              font.family: Typography.icons.family
              font.pixelSize: 12
            }
          }

          MouseArea {
            id: portMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.panel.expandedPortNode = root.portsOpen ? "" : root.devNode.name
          }
        }
      }

      ColumnLayout {
        visible: root.portsOpen
        Layout.fillWidth: true
        spacing: 2

        Repeater {
          model: root.dPorts
          delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property bool isCurrent: modelData.name === root.dActivePort
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            radius: Settings.rounding.sm
            color: optMa.containsMouse && !isCurrent ? Colors.surface : Colors.transparent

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
              id: optMa
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.setPort(modelData.name)
            }
          }
        }
      }
    }
  }

  PwNodePeakMonitor {
    id: devPeak
    node: root.devNode
    enabled: root.panel.open && root.panel.currentTab === (root.isSink ? 1 : 2) && root.devNode && root.devNode.ready
  }
}
