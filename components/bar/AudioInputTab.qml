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
  visible: root.panel.currentTab === 2

  Label {
    text: "INPUT DEVICES"
    color: Colors.white
    size: Typography.sizeXS
  }

  ColumnLayout {
    Layout.fillWidth: true
    spacing: 8

    Repeater {
      model: ScriptModel {
        values: root.panel.showing && root.panel.currentTab === 2 ? root.panel.audioSources : []
      }
      delegate: AudioDeviceCard {
        panel: root.panel
        isSink: false
      }
    }
  }

  Label {
    visible: root.panel.audioSources.length === 0
    text: "No input devices found"
    color: Colors.white
  }
}
