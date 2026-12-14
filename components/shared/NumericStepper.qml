import "../.."
import QtQuick
import QtQuick.Layouts

Rectangle {
  id: root

  property int value: 0
  property int minimum: 0
  property int maximum: 2147483647
  property int step: 1
  property string unit: ""
  signal edited(int value)

  implicitWidth: 144
  implicitHeight: 32
  radius: Settings.rounding.sm
  color: Colors.surface
  border.width: 1
  border.color: numberField.activeFocus ? Colors.blue : Colors.border

  function commit(value): void {
    let next = Number.isFinite(value) ? Math.round(value) : root.value
    next = Math.max(minimum, Math.min(maximum, next))
    numberField.text = String(next)
    edited(next)
  }

  function finishEditing(): void {
    commit(parseInt(numberField.text))
    numberField.focus = false
  }

  RowLayout {
    anchors.fill: parent
    anchors.margins: 1
    spacing: 0

    StepButton { direction: -1 }

    TextInput {
      id: numberField
      Layout.fillWidth: true
      Layout.fillHeight: true
      verticalAlignment: TextInput.AlignVCenter
      horizontalAlignment: TextInput.AlignHCenter
      color: Colors.foreground
      selectionColor: Colors.blue
      selectedTextColor: Colors.black
      font.family: Typography.mono.family
      font.pixelSize: Typography.sizeXS
      selectByMouse: true
      clip: true
      validator: IntValidator { bottom: root.minimum; top: root.maximum }
      Binding {
        target: numberField
        property: "text"
        value: String(root.value)
        when: !numberField.activeFocus
        restoreMode: Binding.RestoreNone
      }
      onActiveFocusChanged: {
        if (activeFocus) Qt.callLater(() => { if (numberField.activeFocus) numberField.selectAll() })
      }
      onEditingFinished: root.commit(parseInt(text))
      onAccepted: focus = false
      Keys.onUpPressed: root.commit(root.value + root.step)
      Keys.onDownPressed: root.commit(root.value - root.step)

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.SizeHorCursor
        preventStealing: true
        property real startX: 0
        property int startValue: 0
        property bool adjusting: false

        onPressed: mouse => {
          startX = mouse.x
          startValue = root.value
          adjusting = false
        }
        onPositionChanged: mouse => {
          if (!pressed) return
          let delta = mouse.x - startX
          if (Math.abs(delta) >= 6) adjusting = true
          if (adjusting) root.commit(startValue + Math.trunc(delta / 6) * root.step)
        }
        onReleased: {
          if (!adjusting) {
            numberField.forceActiveFocus()
            numberField.selectAll()
          }
          adjusting = false
        }
        onCanceled: adjusting = false
      }
    }

    Label {
      text: root.unit
      visible: text !== ""
      useMono: true
      size: Typography.sizeXS
    }

    StepButton { direction: 1 }
  }

  component StepButton: Rectangle {
    required property int direction
    Layout.preferredWidth: 30
    Layout.fillHeight: true
    enabled: direction < 0 ? root.value > root.minimum : root.value < root.maximum
    opacity: enabled ? 1 : 0.4
    radius: Math.max(0, root.radius - 1)
    color: mouse.pressed ? Colors.border : mouse.containsMouse ? Colors.card : Colors.transparent

    Text {
      anchors.centerIn: parent
      text: direction < 0 ? "minus" : "plus"
      color: Colors.foreground
      font.family: Typography.icons.family
      font.pixelSize: 16
    }

    MouseArea {
      id: mouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.commit(root.value + direction * root.step)
    }
  }
}
