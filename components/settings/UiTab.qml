import "../.."
import QtQuick
import QtQuick.Layouts

ColumnLayout {
  spacing: 4

  SettingsRow {
    title: "Genie animation"
    subtitle: "Distort popups as they open and close"
    Layout.fillWidth: true

    Rectangle {
      Layout.preferredWidth: 44
      Layout.preferredHeight: 24
      Layout.alignment: Qt.AlignVCenter
      color: Colors.transparent
      border.color: Colors.border
      border.width: 1
      radius: Settings.rounding.md

      Toggle {
        anchors.fill: parent
        checked: Settings.ui.genie
        onToggled: c => Settings.ui.genie = c
      }
    }
  }

  SettingsRow {
    title: "Rounding"
    subtitle: "Outer radius, like Hyprland decoration:rounding. Inner pieces divide by 1.618."
    Layout.fillWidth: true

    Item {
      Layout.preferredWidth: 240
      Layout.preferredHeight: 32
      Layout.alignment: Qt.AlignVCenter

      RowLayout {
        anchors.fill: parent
        spacing: 12

        Label {
          text: Settings.ui.rounding + "px"
          color: Colors.foreground
          useMono: true
          Layout.preferredWidth: 42
          horizontalAlignment: Text.AlignRight
        }

        Slider {
          Layout.fillWidth: true
          Layout.preferredHeight: 32
          Layout.alignment: Qt.AlignVCenter
          // 0..24 range — covers typical Hyprland rounding (0-20) with a little headroom
          fraction: Math.max(0, Math.min(1, Settings.ui.rounding / 24))
          ready: true
          onMoved: f => Settings.ui.rounding = Math.round(f * 24)
        }
      }
    }
  }

  // -- Top Bar ----------------------------------------------------------------
  ColumnLayout {
    Layout.fillWidth: true
    Layout.topMargin: 10
    spacing: 6

    Label {
      text: "Top Bar"
      color: Colors.foreground
      weight: Font.DemiBold
      Layout.fillWidth: true
      elide: Text.ElideRight
    }

    Label {
      text: "Bar position, clock format, and custom command/tags shown on the bar."
      color: Colors.white
      Layout.fillWidth: true
      wrapMode: Text.WordWrap
      elide: Text.ElideRight
    }

    SettingsRow {
      title: "Bar location"
      subtitle: "Where the panel sits on each screen"
      Layout.fillWidth: true
      Layout.topMargin: 6

      SegmentedControl {
        segments: ["top", "bottom", "left", "right"]
        currentIndex: {
          if (Settings.ui.barLocation === "bottom") return 1
          if (Settings.ui.barLocation === "left") return 2
          if (Settings.ui.barLocation === "right") return 3
          return 0
        }
        Layout.fillWidth: true
        Layout.preferredHeight: 28
        onSelected: i => {
          if (i === 0) Settings.ui.barLocation = "top"
          else if (i === 1) Settings.ui.barLocation = "bottom"
          else if (i === 2) Settings.ui.barLocation = "left"
          else Settings.ui.barLocation = "right"
        }
      }
    }

    SettingsRow {
      title: "Clock format"
      subtitle: "Twenty four hours or twelve hours"
      Layout.fillWidth: true

      SegmentedControl {
        segments: ["24h", "12h"]
        currentIndex: Settings.ui.clockFormat === "12" ? 1 : 0
        Layout.fillWidth: true
        Layout.preferredHeight: 28
        onSelected: i => Settings.ui.clockFormat = i === 0 ? "24" : "12"
      }
    }

    SettingsRow {
      title: "Custom command"
      subtitle: "Command executed when the custom tag is clicked"
      Layout.fillWidth: true
      Layout.topMargin: 6

      Item {
        Layout.preferredWidth: 240
        Layout.preferredHeight: 32
        Layout.alignment: Qt.AlignVCenter

        RowLayout {
          anchors.fill: parent
          spacing: 0

          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            radius: Settings.rounding.md
            color: fieldMa.containsMouse ? Colors.surface : Colors.transparent
            border.color: Colors.border
            border.width: 1
            Behavior on color { ColorAnimation { duration: 150 } }

            TextInput {
              id: cmdField
              anchors.fill: parent
              anchors.leftMargin: 10
              anchors.rightMargin: 10
              clip: true
              selectByMouse: true
              text: Settings.ui.customCommand
              verticalAlignment: TextInput.AlignVCenter
              color: Colors.foreground
              font.family: Typography.sans.family
              font.pixelSize: Typography.sizeSM
              font.weight: Typography.sans.weight
              onAccepted: Settings.ui.customCommand = text
              Keys.onEscapePressed: event => {
                text = Settings.ui.customCommand
                event.accepted = true
              }
            }

            MouseArea {
              id: fieldMa
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: cmdField.forceActiveFocus()
            }
          }
        }
      }
    }

    SettingsRow {
      title: "Custom tags"
      subtitle: "Tags shown on the bar, separated by spaces"
      Layout.fillWidth: true

      Item {
        Layout.preferredWidth: 240
        Layout.preferredHeight: 32
        Layout.alignment: Qt.AlignVCenter

        RowLayout {
          anchors.fill: parent
          spacing: 0

          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            radius: Settings.rounding.md
            color: tagsFieldMa.containsMouse ? Colors.surface : Colors.transparent
            border.color: Colors.border
            border.width: 1
            Behavior on color { ColorAnimation { duration: 150 } }

            TextInput {
              id: tagsField
              anchors.fill: parent
              anchors.leftMargin: 10
              anchors.rightMargin: 10
              clip: true
              selectByMouse: true
              text: Settings.ui.customTags
              verticalAlignment: TextInput.AlignVCenter
              color: Colors.foreground
              font.family: Typography.sans.family
              font.pixelSize: Typography.sizeSM
              font.weight: Typography.sans.weight
              onAccepted: Settings.ui.customTags = text
              Keys.onEscapePressed: event => {
                text = Settings.ui.customTags
                event.accepted = true
              }
            }

            MouseArea {
              id: tagsFieldMa
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: tagsField.forceActiveFocus()
            }
          }
        }
      }
    }
  }
}
