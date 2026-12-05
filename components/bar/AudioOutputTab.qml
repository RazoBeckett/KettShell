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
  visible: root.panel.currentTab === 1

  Label {
    text: "OUTPUT DEVICES"
    color: Colors.white
    size: Typography.sizeXS
  }

  ColumnLayout {
    Layout.fillWidth: true
    spacing: 8

    Repeater {
      model: ScriptModel {
        values: root.panel.showing && root.panel.currentTab === 1 ? root.panel.audioSinks : []
      }
      delegate: AudioDeviceCard {
        panel: root.panel
        isSink: true
      }
    }
  }

  Label {
    visible: root.panel.audioSinks.length === 0
    text: "No output devices found"
    color: Colors.white
  }
}
