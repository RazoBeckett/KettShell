import "../.."
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
  id: root

  property bool open: false
  property var shell: null
  readonly property int contentWidth: 360
  readonly property int contentHeight: 64
  readonly property bool showing: open
  focus: open

  implicitWidth: contentWidth
  implicitHeight: contentHeight

  property string device: "intel_backlight"
  readonly property string dir: `/sys/class/backlight/${device}`
  readonly property bool ready: brightness.loaded && maxBrightness.loaded
  readonly property real raw: brightness.loaded ? parseFloat(brightness.text()) : 0
  readonly property real max: maxBrightness.loaded ? parseFloat(maxBrightness.text()) : 1
  readonly property int level: ready ? Math.round((raw / max) * 100) : 0
  readonly property string icon: {
    if (!ready) return "sun"
    if (level <= 33) return "sun-dim"
    return "sun"
  }
  property var snapPoints: [1, 25, 50, 75, 100]
  property int snapRange: 3
  property int value: 1
  readonly property real fraction: (value - 1) / 99
  readonly property int snappedPoint: ready && snapPoints.indexOf(value) >= 0 ? value : -1

  onLevelChanged: if (!trackMouse.pressed) value = Math.max(1, Math.min(100, level))
  onOpenChanged: {
    sliderRoot.keyboardFocus = false
    if (open) {
      value = Math.max(1, Math.min(100, level))
      sliderRoot.forceActiveFocus(Qt.OtherFocusReason)
    } else sliderRoot.focus = false
  }

  function setBrightnessPct(pct) {
    if (!root.ready) return
    const next = Math.max(1, Math.min(100, Math.round(pct)))
    if (next === value) return
    const previousSnap = snappedPoint
    value = next
    if (snappedPoint !== -1 && snappedPoint !== previousSnap) ripple.restart()
    Quickshell.execDetached(["brightnessctl", "set", next + "%"])
  }

  function stepSnap(direction) {
    const points = direction > 0 ? snapPoints : snapPoints.slice().reverse()
    for (let point of points) {
      if ((point - value) * direction > 0) {
        setBrightnessPct(point)
        return
      }
    }
  }

  FileView {
    id: brightness
    path: `${root.dir}/brightness`
    watchChanges: true
    onFileChanged: reload()
  }

  FileView {
    id: maxBrightness
    path: `${root.dir}/max_brightness`
  }

  Rectangle {
    id: bg
    anchors.fill: parent
    color: Colors.transparent
    clip: true

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 16
      anchors.rightMargin: 16
      anchors.topMargin: 18
      anchors.bottomMargin: 18
      spacing: 8

      Text {
        text: root.icon
        color: Colors.foreground
        font.family: Typography.icons.family
        font.pixelSize: 18
        Layout.preferredWidth: 22
      }

      Item {
        id: sliderRoot
        Layout.fillWidth: true
        Layout.preferredHeight: 28
        readonly property real pad: 14
        readonly property real knobX: position(root.value)
        property bool keyboardFocus: false
        property real glowVisibility: knobHover.containsMouse || trackMouse.pressed || (activeFocus && keyboardFocus) ? 1 : 0
        property real rippleProgress: 1

        function position(value) { return pad + (width - 2 * pad) * (value - 1) / 99 }

        Behavior on glowVisibility { NumberAnimation { duration: 250 } }
        NumberAnimation {
          id: ripple
          target: sliderRoot
          property: "rippleProgress"
          from: 0
          to: 1
          duration: 450
          easing.type: Easing.OutCubic
        }

        Keys.onPressed: event => {
          if (!root.ready) return
          if (event.key === Qt.Key_Home) root.setBrightnessPct(1)
          else if (event.key === Qt.Key_End) root.setBrightnessPct(100)
          else if ([Qt.Key_Left, Qt.Key_Down, Qt.Key_Right, Qt.Key_Up].indexOf(event.key) >= 0) {
            const direction = event.key === Qt.Key_Left || event.key === Qt.Key_Down ? -1 : 1
            if (event.modifiers & Qt.ShiftModifier) root.stepSnap(direction)
            else root.setBrightnessPct(root.value + direction)
          } else return
          keyboardFocus = true
          event.accepted = true
        }

        Rectangle {
          x: sliderRoot.pad
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - 2 * sliderRoot.pad
          height: 4
          radius: Settings.rounding.sm
          color: Colors.card
        }
        Rectangle {
          x: sliderRoot.pad
          anchors.verticalCenter: parent.verticalCenter
          width: sliderRoot.knobX - x
          height: 4
          radius: Settings.rounding.sm
          color: Colors.blue
        }
        Repeater {
          model: root.snapPoints
          Rectangle {
            required property int modelData
            x: sliderRoot.position(modelData) - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 6
            height: width
            radius: width / 2
            color: modelData <= root.value ? Colors.background : Colors.border
          }
        }

        Item {
          id: glow
          x: sliderRoot.knobX - width / 2
          anchors.verticalCenter: parent.verticalCenter
          width: 20 + 40 * root.fraction
          height: width
          opacity: sliderRoot.glowVisibility * (0.3 + 0.7 * root.fraction)
          Repeater {
            model: 12
            Rectangle {
              required property int index
              anchors.centerIn: parent
              width: glow.width * (1 - index / 12)
              height: width
              radius: width / 2
              color: Colors.waybarActive
              opacity: 0.045
            }
          }
        }
        Rectangle {
          x: sliderRoot.knobX - width / 2
          anchors.verticalCenter: parent.verticalCenter
          width: 22
          height: width
          radius: width / 2
          color: Colors.transparent
          border.width: 3
          border.color: Colors.blue
          opacity: root.snappedPoint !== -1 ? 0.3 : 0
        }
        Rectangle {
          x: sliderRoot.knobX - width / 2
          anchors.verticalCenter: parent.verticalCenter
          width: 14
          height: width
          radius: width / 2
          color: Colors.transparent
          border.width: 1
          border.color: Colors.waybarActive
          scale: 1 + 2 * sliderRoot.rippleProgress
          opacity: 0.7 * (1 - sliderRoot.rippleProgress)
        }
        Rectangle {
          x: sliderRoot.knobX - width / 2
          anchors.verticalCenter: parent.verticalCenter
          width: 14
          height: width
          radius: width / 2
          color: Colors.waybarActive
          border.width: 3
          border.color: Colors.background
        }
        MouseArea {
          id: trackMouse
          anchors.fill: parent
          enabled: root.ready
          cursorShape: Qt.PointingHandCursor
          preventStealing: true
          function updateValue(mouse) {
            const raw = Math.max(1, Math.min(100, 1 + 99 * (mouse.x - sliderRoot.pad) / Math.max(1, width - 2 * sliderRoot.pad)))
            let next = raw
            for (let point of root.snapPoints) {
              if (Math.abs(raw - point) <= root.snapRange) { next = point; break }
            }
            root.setBrightnessPct(next)
          }
          onPressed: mouse => {
            sliderRoot.keyboardFocus = false
            sliderRoot.forceActiveFocus(Qt.MouseFocusReason)
            updateValue(mouse)
          }
          onPositionChanged: mouse => { if (pressed) updateValue(mouse) }
        }
        MouseArea {
          id: knobHover
          x: sliderRoot.knobX - width / 2
          anchors.verticalCenter: parent.verticalCenter
          width: 28
          height: width
          enabled: root.ready
          acceptedButtons: Qt.NoButton
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
        }
      }

      LabelMorph {
        text: root.ready ? root.value + "%" : "-"
        color: Colors.white
        interruptOnUpdate: true
        Layout.minimumWidth: 40
        Layout.maximumWidth: 40
        Layout.preferredWidth: 40
        horizontalAlignment: Text.AlignRight
      }
    }
  }
}
