import "../.."
import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts

ColumnLayout {
  id: root
  spacing: 4

  property var settingsWindow: null
  readonly property bool editing: imageDialog.visible || colorDialog.visible || sourceMenu.open || springMenu.open
  readonly property bool solid: Settings.lockscreen.source === "solid"

  FileDialog {
    id: imageDialog
    title: "Lock screen background"
    fileMode: FileDialog.OpenFile
    nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.avif *.bmp *.svg)", "All files (*)"]
    onAccepted: Settings.lockscreen.image = selectedFile.toString()
  }

  ColorDialog {
    id: colorDialog
    title: "Lock screen background color"
    selectedColor: Settings.lockscreen.backgroundColor || Colors.background
    onAccepted: Settings.lockscreen.backgroundColor = selectedColor.toString()
  }

  Label {
    text: "Background"
    color: Colors.blue
    weight: Font.DemiBold
    Layout.topMargin: 4
  }

  LockRow {
    title: "Source"
    subtitle: "Choose what appears behind the clock."
    OriginDropdown {
      id: sourceMenu
      minimumMenuWidth: width
      Layout.preferredWidth: 180
      Layout.maximumWidth: 180
      Layout.preferredHeight: 32
      items: [{ id: "snapshot", label: "Desktop snapshot" }, { id: "image", label: "Wallpaper image" }, { id: "solid", label: "Solid color" }]
      currentIndex: Math.max(0, items.findIndex(item => item.id === Settings.lockscreen.source))
      onToggled: value => open = value
      onSelected: (index, item) => Settings.lockscreen.source = item.id
    }
  }

  LockRow {
    visible: Settings.lockscreen.source === "image"
    title: "Image"
    subtitle: "Use your current wallpaper or choose an image file."
    ActionButton {
      readonly property string imagePath: Settings.lockscreen.image || Wallpapers.current || ""
      label: imagePath ? decodeURIComponent(imagePath.split("/").pop()) : "Browse"
      icon: "folder-open"
      Layout.minimumWidth: sourceMenu.width
      Layout.preferredWidth: sourceMenu.width
      Layout.maximumWidth: sourceMenu.width
      onClicked: imageDialog.open()
    }
  }

  LockRow {
    visible: root.solid
    title: "Background color"
    subtitle: "Used without a screenshot or image."
    RowLayout {
      spacing: 10
      ActionButton {
        implicitWidth: 34
        onClicked: colorDialog.open()
        Rectangle {
          anchors.centerIn: parent
          width: 20
          height: 16
          radius: Settings.rounding.xs
          color: Settings.lockscreen.backgroundColor || Colors.background
          border.width: 1
          border.color: Colors.white
        }
      }
      Label {
        text: (Settings.lockscreen.backgroundColor || Colors.background.toString()).toUpperCase()
        useMono: true
        size: Typography.sizeXS
      }
    }
  }

  LockRow {
    enabled: !root.solid
    opacity: enabled ? 1 : 0.4
    title: "Blur passes"
    subtitle: "0 turns blur off. More passes use more GPU."
    NumericStepper {
      value: Settings.lockscreen.blurPasses
      onEdited: value => Settings.lockscreen.blurPasses = value
    }
  }

  LockRow {
    enabled: !root.solid && Settings.lockscreen.blurPasses > 0
    opacity: enabled ? 1 : 0.4
    title: "Blur size"
    subtitle: "Softens details in the background."
    ValueSlider {
      value: Settings.lockscreen.blurSize
      minimum: 1
      maximum: 16
      unit: "px"
      onEdited: value => Settings.lockscreen.blurSize = value
    }
  }

  LockRow {
    title: "Dim amount"
    subtitle: "Darkens the background to keep the clock readable."
    ValueSlider {
      value: Settings.lockscreen.dimAmount
      maximum: 80
      unit: "%"
      onEdited: value => Settings.lockscreen.dimAmount = value
    }
  }

  Label {
    text: "Motion"
    color: Colors.blue
    weight: Font.DemiBold
    Layout.topMargin: 16
  }

  LockRow {
    title: "Clock animation"
    subtitle: "Fly from the bar when its clock is visible."
    Toggle {
      checked: Settings.lockscreen.clockAnimation
      onToggled: checked => Settings.lockscreen.clockAnimation = checked
    }
  }

  LockRow {
    title: "Spring feel"
    subtitle: "How much the clock overshoots at the center."
    enabled: Settings.lockscreen.clockAnimation
    opacity: enabled ? 1 : 0.4
    OriginDropdown {
      id: springMenu
      minimumMenuWidth: width
      Layout.preferredWidth: 144
      Layout.maximumWidth: 144
      Layout.preferredHeight: 32
      items: [{ id: "bouncy", label: "Bouncy" }, { id: "balanced", label: "Balanced" }, { id: "gentle", label: "Gentle" }]
      currentIndex: Math.max(0, items.findIndex(item => item.id === Settings.lockscreen.springFeel))
      onToggled: value => open = value
      onSelected: (index, item) => Settings.lockscreen.springFeel = item.id
    }
  }

  LockRow {
    title: "Fade duration"
    subtitle: "Clock fade when the bar is hidden."
    NumericStepper {
      value: Settings.lockscreen.fadeDuration
      minimum: 100
      maximum: 500
      step: 25
      unit: "ms"
      onEdited: value => Settings.lockscreen.fadeDuration = value
    }
  }

  LockRow {
    title: "Capsule animation"
    subtitle: "Spring expansion and dot pop while typing."
    Toggle {
      checked: Settings.lockscreen.capsuleAnimation
      onToggled: checked => Settings.lockscreen.capsuleAnimation = checked
    }
  }

  component LockRow: SettingsRow {
    Layout.fillWidth: true
    implicitHeight: 52
  }

  component ActionButton: Rectangle {
    id: button
    property string label: ""
    property string icon: ""
    signal clicked()
    implicitWidth: labelText.implicitWidth + (icon ? 26 : 0) + 24
    implicitHeight: 32
    radius: Settings.rounding.sm
    color: mouse.containsMouse ? Colors.card : Colors.surface
    border.width: 1
    border.color: mouse.containsMouse ? Colors.blue : Colors.border
    Item {
      anchors.fill: parent
      anchors.leftMargin: 12
      anchors.rightMargin: 12
      Label {
        id: labelText
        visible: text !== ""
        text: button.label
        size: Typography.sizeXS
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, parent.width - (button.icon ? 24 : 0))
        elide: Text.ElideMiddle
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        x: button.label ? parent.width - width : (parent.width - width) / 2
        width: 16
        horizontalAlignment: Text.AlignHCenter
        visible: button.icon !== ""
        text: button.icon
        color: Colors.foreground
        font.family: Typography.icons.family
        font.pixelSize: 16
      }
    }
    MouseArea {
      id: mouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: button.clicked()
    }
  }

  component ValueSlider: RowLayout {
    id: control
    property int value: 0
    property int minimum: 0
    property int maximum: 100
    property string unit: ""
    signal edited(int value)
    Layout.minimumWidth: 240
    Layout.preferredWidth: 240
    Layout.maximumWidth: 240
    spacing: 12
    Item {
      Layout.preferredWidth: 48
      Layout.minimumWidth: 48
      Layout.maximumWidth: 48
      implicitHeight: valueLabel.implicitHeight
      Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0
        LabelMorph {
          id: valueLabel
          text: String(control.value)
          useMono: true
          size: Typography.sizeXS
          animateSize: false
        }
        Label {
          text: control.unit
          useMono: true
          size: Typography.sizeXS
        }
      }
    }
    Slider {
      Layout.fillWidth: true
      Layout.preferredHeight: 32
      fraction: (control.value - control.minimum) / (control.maximum - control.minimum)
      ready: true
      onMoved: fraction => control.edited(Math.round(control.minimum + fraction * (control.maximum - control.minimum)))
    }
  }
}
