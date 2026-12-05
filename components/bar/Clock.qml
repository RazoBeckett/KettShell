import "../.."
import Quickshell
import QtQuick
import QtQuick.Layouts

Item {
  id: root
  implicitWidth: root.vertical ? Sizing.barHeight : row.implicitWidth + 26
  implicitHeight: root.vertical ? verticalStack.implicitHeight : Sizing.barHeight

  readonly property bool twelveHour: String(Settings.ui.clockFormat) === "12" || Number(Settings.ui.clockFormat) === 12
  readonly property int hour24: clock.date.getHours()
  readonly property string hourText: {
    let hour = root.hour24
    if (root.twelveHour) {
      hour = hour % 12
      if (hour === 0) hour = 12
    }
    return String(hour).padStart(2, "0")
  }
  readonly property string minuteText: Qt.formatDateTime(clock.date, "mm")
  property string displayText: {
    return root.hourText + ":" + root.minuteText
  }
  property var barWindow: null
  property bool vertical: false

  readonly property string tipText: {
    let seconds = Qt.formatDateTime(clock.date, "ss")
    let time = root.twelveHour
      ? root.hourText + ":" + root.minuteText + ":" + seconds + " " + Qt.formatDateTime(clock.date, "ap")
      : root.displayText + ":" + seconds
    return time + "\n" + Qt.formatDateTime(clock.date, "MMM d, yyyy")
  }

  HoverHandler { id: hover }

  RowLayout {
    id: row
    visible: !root.vertical
    anchors.centerIn: parent
    spacing: 6

    // crossfade host — previous fades out upward, new fades in from below
    Item {
      id: tickHost
      implicitWidth: incoming.implicitWidth
      implicitHeight: incoming.implicitHeight
      clip: true

      property string pendingText: root.displayText
      // triggers tick when minute changes
      onPendingTextChanged: if (outgoing.text !== "" && pendingText !== outgoing.text) tickAnim.restart()

      Label {
        id: outgoing
        anchors.centerIn: parent
        text: root.displayText
        color: Colors.foreground
        weight: Font.Bold
        opacity: 1
        y: 0
      }

      Label {
        id: incoming
        anchors.centerIn: parent
        text: root.displayText
        color: Colors.foreground
        weight: Font.Bold
        opacity: 0
        y: 6
        visible: false
      }

      SequentialAnimation {
        id: tickAnim
        onStarted: {
          incoming.text = tickHost.pendingText
          incoming.visible = true
          incoming.opacity = 0
          incoming.y = 6
          outgoing.y = 0
          outgoing.opacity = 1
        }
        ParallelAnimation {
          NumberAnimation { target: outgoing; property: "opacity"; to: 0; duration: 230; easing.type: Easing.OutCubic }
          NumberAnimation { target: outgoing; property: "y"; to: -4; duration: 230; easing.type: Easing.OutCubic }
          NumberAnimation { target: incoming; property: "opacity"; to: 1; duration: 230; easing.type: Easing.OutCubic }
          NumberAnimation { target: incoming; property: "y"; to: 0; duration: 230; easing.type: Easing.OutCubic }
        }
        onStopped: {
          outgoing.text = tickHost.pendingText
          outgoing.opacity = 1
          outgoing.y = 0
          incoming.visible = false
          incoming.opacity = 0
          incoming.y = 6
        }
      }

      Component.onCompleted: outgoing.text = root.displayText
    }
  }

  ColumnLayout {
    id: verticalStack
    visible: root.vertical
    anchors.centerIn: parent
    width: parent.width
    spacing: 2

    Label {
      text: root.hourText
      size: Typography.sizeSM
      weight: Font.Bold
      horizontalAlignment: Text.AlignHCenter
      Layout.fillWidth: true
    }

    Rectangle {
      color: Colors.foreground
      Layout.preferredWidth: 18
      Layout.preferredHeight: 2
      Layout.alignment: Qt.AlignHCenter
    }

    Label {
      text: root.minuteText
      size: Typography.sizeSM
      weight: Font.Bold
      horizontalAlignment: Text.AlignHCenter
      Layout.fillWidth: true
    }
  }

  SystemClock {
    id: clock
    precision: SystemClock.Seconds
  }

  Tooltip {
    anchorItem: root
    barWindow: root.barWindow
    text: root.tipText
    hovered: hover.hovered && root.barWindow !== null
    useMono: true
  }
}
