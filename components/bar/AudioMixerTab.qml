import "../.."
import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

ColumnLayout {
  id: root
  required property var panel

  Layout.fillWidth: true
  spacing: 0
  visible: root.panel.currentTab === 0

  // output section
  ColumnLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 16
    Layout.rightMargin: 16
    Layout.topMargin: 12
    spacing: 8
    visible: root.panel.currentTab === 0

    Label {
      text: "OUTPUT"
      color: Colors.white
      size: Typography.sizeXS
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: 12

      Item {
        Layout.preferredWidth: 22
        Layout.preferredHeight: 22
        Text {
          anchors.centerIn: parent
          text: root.panel.outIcon
          color: outIconMa.containsMouse ? Colors.blue : (root.panel.outMuted ? Colors.white : Colors.foreground)
          font.family: Typography.icons.family
          font.pixelSize: 18
        }
        MouseArea {
          id: outIconMa
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          hoverEnabled: true
          onClicked: root.panel.toggleOutputMute()
        }
      }

      Slider {
        id: outSliderRoot
        Layout.fillWidth: true
        Layout.preferredHeight: 24
        fraction: root.panel.outFraction
        ready: root.panel.sinkReady
        trackHeight: 4
        thumbBaseWidth: 20
        thumbBaseHeight: 14
        fillColor: root.panel.outMuted ? Colors.white : Colors.blue
        onMoved: f => root.panel.setOutputFraction(f)
      }

      LabelMorph {
        text: root.panel.sinkReady ? (root.panel.outMuted ? "0%" : root.panel.outVol + "%") : "-"
        color: Colors.white
        useMono: true
        Layout.preferredWidth: 36
        horizontalAlignment: Text.AlignRight
      }
    }

    ObsMeter {
      Layout.fillWidth: true
      Layout.preferredHeight: 28
      Layout.leftMargin: 34
      Layout.rightMargin: 36
      peaks: root.panel.outPeaks
      muted: root.panel.outMuted || !root.panel.sinkReady
      showTicks: true
      opacity: root.panel.sinkReady ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }

    // output device list - iOS style sliding highlight
    Item {
      id: sinkListContainer
      Layout.fillWidth: true
      Layout.topMargin: 4
      implicitHeight: sinkListColumn.implicitHeight
      visible: root.panel.audioSinks.length > 0

      Rectangle {
        id: sinkHighlight
        visible: root.panel.activeSinkIndex >= 0
        width: parent.width
        height: 36
        y: root.panel.activeSinkIndex * 38
        color: Colors.card
        border.color: Colors.blue
        border.width: 1
        radius: Settings.rounding.md
        Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 150 } }
      }

      ColumnLayout {
        id: sinkListColumn
        anchors.fill: parent
        spacing: 2

        Repeater {
          model: ScriptModel {
            values: root.panel.showing ? root.panel.audioSinks : []
          }
          delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property bool isActive: root.panel.sink && modelData && root.panel.sink.id === modelData.id
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: Settings.rounding.md
            color: (devHover.hovered && !isActive) ? Colors.surface : Colors.transparent
            HoverHandler { id: devHover }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 8
              anchors.rightMargin: 8
              spacing: 10
              Text {
                text: root.panel.sinkIcon(modelData)
                color: isActive ? Colors.blue : Colors.foreground
                font.family: Typography.icons.family
                font.pixelSize: 16
              }
              Label {
                text: root.panel.nodeLabel(modelData)
                color: isActive ? Colors.foreground : Colors.white
                elide: Text.ElideRight
                Layout.fillWidth: true
              }
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              hoverEnabled: true
              onClicked: root.panel.setDefaultSink(modelData)
            }
          }
        }
      }
    }
  }

  Rectangle {
    Layout.fillWidth: true
    Layout.preferredHeight: 1
    Layout.topMargin: 12
    color: Colors.border
    visible: root.panel.currentTab === 0
  }

  // input section
  ColumnLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 16
    Layout.rightMargin: 16
    Layout.topMargin: 12
    spacing: 8
    visible: (root.panel.source !== null || root.panel.audioSources.length > 0) && root.panel.currentTab === 0

    Label {
      text: "INPUT"
      color: Colors.white
      size: Typography.sizeXS
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: 12
      opacity: root.panel.sourceReady ? 1 : 0.5

      Item {
        Layout.preferredWidth: 22
        Layout.preferredHeight: 22
        Text {
          anchors.centerIn: parent
          text: root.panel.inIcon
          color: inIconMa.containsMouse ? Colors.blue : (root.panel.inMuted ? Colors.white : Colors.foreground)
          font.family: Typography.icons.family
          font.pixelSize: 18
        }
        MouseArea {
          id: inIconMa
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          hoverEnabled: true
          enabled: root.panel.sourceReady
          onClicked: root.panel.toggleInputMute()
        }
      }

      Slider {
        id: inSliderRoot
        Layout.fillWidth: true
        Layout.preferredHeight: 24
        fraction: root.panel.inFraction
        ready: root.panel.sourceReady
        trackHeight: 4
        thumbBaseWidth: 20
        thumbBaseHeight: 14
        fillColor: root.panel.inMuted ? Colors.white : Colors.blue
        onMoved: f => root.panel.setInputFraction(f)
      }

      LabelMorph {
        text: root.panel.sourceReady ? (root.panel.inMuted ? "0%" : root.panel.inVol + "%") : "-"
        color: Colors.white
        useMono: true
        Layout.preferredWidth: 36
        horizontalAlignment: Text.AlignRight
      }
    }

    ObsMeter {
      Layout.fillWidth: true
      Layout.preferredHeight: 28
      Layout.leftMargin: 34
      Layout.rightMargin: 36
      peaks: root.panel.inPeaks
      muted: root.panel.inMuted || !root.panel.sourceReady
      showTicks: true
      opacity: root.panel.sourceReady ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }

    Label {
      visible: !root.panel.sourceReady
      text: "No microphone found"
      color: Colors.white
    }

    Item {
      id: sourceListContainer
      Layout.fillWidth: true
      Layout.topMargin: 4
      implicitHeight: sourceListColumn.implicitHeight
      visible: root.panel.audioSources.length > 0

      Rectangle {
        id: sourceHighlight
        visible: root.panel.activeSourceIndex >= 0
        width: parent.width
        height: 36
        y: root.panel.activeSourceIndex * 38
        color: Colors.card
        border.color: Colors.blue
        border.width: 1
        radius: Settings.rounding.md
        Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 150 } }
      }

      ColumnLayout {
        id: sourceListColumn
        anchors.fill: parent
        spacing: 2

        Repeater {
          model: ScriptModel {
            values: root.panel.showing ? root.panel.audioSources : []
          }
          delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property bool isActive: root.panel.source && modelData && root.panel.source.id === modelData.id
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: Settings.rounding.md
            color: (inDevHover.hovered && !isActive) ? Colors.surface : Colors.transparent
            HoverHandler { id: inDevHover }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 8
              anchors.rightMargin: 8
              spacing: 10
              Text {
                text: root.panel.sourceIcon(modelData)
                color: isActive ? Colors.blue : Colors.foreground
                font.family: Typography.icons.family
                font.pixelSize: 16
              }
              Label {
                text: root.panel.nodeLabel(modelData)
                color: isActive ? Colors.foreground : Colors.white
                elide: Text.ElideRight
                Layout.fillWidth: true
              }
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              hoverEnabled: true
              onClicked: root.panel.setDefaultSource(modelData)
            }
          }
        }
      }
    }
  }

  Rectangle {
    Layout.fillWidth: true
    Layout.preferredHeight: 1
    Layout.topMargin: 12
    color: Colors.border
    visible: root.panel.audioStreams.length > 0 && root.panel.currentTab === 0
  }

  // per-app streams
  ColumnLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 16
    Layout.rightMargin: 16
    Layout.topMargin: 12
    Layout.bottomMargin: 16
    spacing: 8
    visible: root.panel.audioStreams.length > 0 && root.panel.currentTab === 0

    Label {
      text: "APPS"
      color: Colors.white
      size: Typography.sizeXS
    }

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 6

      Repeater {
        model: ScriptModel {
          values: root.panel.showing ? root.panel.audioStreams : []
        }
        delegate: Rectangle {
          required property var modelData
          required property int index
          readonly property bool sMuted: modelData && modelData.audio ? modelData.audio.muted : false
          readonly property real sVol: modelData && modelData.audio ? modelData.audio.volume : 0
          readonly property real sFraction: sMuted ? 0 : Math.min(1, sVol / 1.5)
          Layout.fillWidth: true
          Layout.preferredHeight: 72
          radius: Settings.rounding.md
          color: streamHover.hovered ? Colors.surface : Colors.card
          border.color: Colors.border
          border.width: 1
          Behavior on color { ColorAnimation { duration: 90 } }
          HoverHandler { id: streamHover }

          ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            spacing: 6

            RowLayout {
              Layout.fillWidth: true
              spacing: 8

              Item {
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                Text {
                  anchors.centerIn: parent
                  text: sMuted ? "speaker-slash" : "speaker-high"
                  color: streamIconMa.containsMouse ? Colors.blue : (sMuted ? Colors.white : Colors.foreground)
                  font.family: Typography.icons.family
                  font.pixelSize: 14
                }
                MouseArea {
                  id: streamIconMa
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  hoverEnabled: true
                  onClicked: {
                    if (modelData && modelData.audio) modelData.audio.muted = !modelData.audio.muted
                  }
                }
              }

              Label {
                text: root.panel.streamLabel(modelData)
                color: Colors.foreground
                elide: Text.ElideRight
                Layout.fillWidth: true
              }

              LabelMorph {
                text: sMuted ? "0%" : Math.round(sVol * 100) + "%"
                color: Colors.white
                size: Typography.sizeXS
                Layout.preferredWidth: 36
                horizontalAlignment: Text.AlignRight
              }
            }

            Slider {
              id: streamSliderRoot
              Layout.fillWidth: true
              Layout.preferredHeight: 16
              fraction: sFraction
              ready: true
              trackHeight: 3
              thumbBaseWidth: 16
              thumbBaseHeight: 10
              thumbRadius: Settings.rounding.sm
              maxStretch: 8
              trackColor: Colors.background
              fillColor: sMuted ? Colors.white : Colors.blue
              onMoved: f => {
                let clamped = Math.max(0, Math.min(1.5, f * 1.5))
                if (modelData && modelData.audio) {
                  modelData.audio.volume = clamped
                  if (sMuted && clamped > 0) modelData.audio.muted = false
                }
              }
            }

            ObsMeter {
              Layout.fillWidth: true
              Layout.preferredHeight: 9
              peaks: streamPeak.peaks
              muted: sMuted
              showTicks: false
            }
          }

          PwNodePeakMonitor {
            id: streamPeak
            node: modelData
            enabled: root.panel.open && modelData && modelData.ready
          }
        }
      }
    }
  }
}
