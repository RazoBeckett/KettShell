import "../.."
import QtQuick
import QtQuick.Layouts

ColumnLayout {
  id: root
  spacing: 4

  readonly property bool horizontalBar: Settings.ui.barLocation === "top" || Settings.ui.barLocation === "bottom"
  readonly property var positionSegments: horizontalBar ? ["left", "center", "right"] : ["top", "center", "bottom"]
  property bool topBarExpanded: true

  function currentPosition(kind) {
    let value = kind === "window" ? Settings.ui.windowNumbersPosition : Settings.ui.modulesPosition
    if (positionSegments.indexOf(value) >= 0) return value
    return kind === "window" ? (horizontalBar ? "left" : "bottom") : (horizontalBar ? "right" : "top")
  }

  function positionIndex(value) {
    let index = positionSegments.indexOf(value)
    return index >= 0 ? index : (horizontalBar ? 0 : 2)
  }

  function setPosition(kind, index) {
    let next = positionSegments[index]
    let windowPosition = root.currentPosition("window")
    let modulePosition = root.currentPosition("modules")

    if (kind === "window") {
      if (next === modulePosition) Settings.ui.modulesPosition = windowPosition
      Settings.ui.windowNumbersPosition = next
    } else {
      if (next === windowPosition) Settings.ui.windowNumbersPosition = modulePosition
      Settings.ui.modulesPosition = next
    }
  }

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

    Item {
      id: topBarHeader
      Layout.fillWidth: true
      implicitHeight: headerRow.implicitHeight

      RowLayout {
        id: headerRow
        anchors.fill: parent
        spacing: 8

        Text {
          text: root.topBarExpanded ? "caret-down" : "caret-right"
          color: Colors.foreground
          font.family: Typography.icons.family
          font.pixelSize: 16
          Layout.preferredWidth: 16
          horizontalAlignment: Text.AlignHCenter
        }

        Label {
          text: "Top Bar"
          color: Colors.foreground
          weight: Font.DemiBold
          Layout.fillWidth: true
          elide: Text.ElideRight
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.topBarExpanded = !root.topBarExpanded
      }
    }

    Item {
      id: topBarTree
      visible: root.topBarExpanded
      Layout.fillWidth: true
      Layout.preferredHeight: root.topBarExpanded ? implicitHeight : 0
      implicitHeight: topBarFields.implicitHeight

      RowLayout {
        anchors.fill: parent
        spacing: 10

        Rectangle {
          Layout.fillHeight: true
          Layout.preferredWidth: 1
          color: Colors.border
        }

        ColumnLayout {
          id: topBarFields
          Layout.fillWidth: true
          spacing: 6

          Label {
            text: "Bar position, clock format, window numbers, and module layout."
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
            title: "Window numbers"
            subtitle: "Show workspace numbers in the bar"
            Layout.fillWidth: true
            Layout.topMargin: 6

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
                checked: Settings.ui.windowNumbersVisible
                onToggled: checked => Settings.ui.windowNumbersVisible = checked
              }
            }
          }

          SettingsRow {
            title: "Window number position"
            subtitle: "Choose where workspace numbers sit on the bar"
            Layout.fillWidth: true

            SegmentedControl {
              segments: root.positionSegments
              currentIndex: root.positionIndex(root.currentPosition("window"))
              Layout.fillWidth: true
              Layout.preferredHeight: 28
              onSelected: index => root.setPosition("window", index)
            }
          }

          Label {
            text: "Bar modules"
            color: Colors.foreground
            weight: Font.DemiBold
            Layout.fillWidth: true
            Layout.topMargin: 10
          }

          Label {
            text: "Drag the handle to reorder modules. Click a card to show or hide it."
            color: Colors.white
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
          }

          SettingsRow {
            title: "Module position"
            subtitle: "Window numbers and modules cannot share a position"
            Layout.fillWidth: true

            SegmentedControl {
              segments: root.positionSegments
              currentIndex: root.positionIndex(root.currentPosition("modules"))
              Layout.fillWidth: true
              Layout.preferredHeight: 28
              onSelected: index => root.setPosition("modules", index)
            }
          }

          BarModulesList {
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            Layout.topMargin: 4
          }
        }
      }
    }
  }
}
