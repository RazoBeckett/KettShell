import "../.."
import Quickshell
import Quickshell.Widgets
import QtQuick

WrapperMouseArea {
  id: root
  acceptedButtons: Qt.LeftButton
  hoverEnabled: true
  cursorShape: Qt.PointingHandCursor

  property var shell: null
  property var barWindow: null
  readonly property string icon: {
    if (!BrightnessControl.ready) return "sun"
    if (BrightnessControl.level <= 33) return "sun-dim"
    return "sun"
  }
  readonly property string tipText: BrightnessControl.ready ? BrightnessControl.level + "%" : "-"
  readonly property bool tipHovered: root.containsMouse && !(root.shell && root.shell.activePopoutOwner === root)

  child: PressableItem {
    implicitWidth: Sizing.barHeight
    implicitHeight: Sizing.barHeight
    pressed: root.pressed

    Text {
      anchors.centerIn: parent
      text: root.icon
      color: Colors.foreground
      font.family: Typography.icons.family
      font.pixelSize: 15
    }
  }

  function togglePopout() {
    if (root.shell && typeof root.shell.togglePopout === "function") root.shell.togglePopout("brightness", root)
  }

  onClicked: root.togglePopout()

  onWheel: wheel => {
    if (wheel.angleDelta.y > 0) BrightnessControl.adjustBrightness(5)
    else if (wheel.angleDelta.y < 0) BrightnessControl.adjustBrightness(-5)
  }

  Tooltip {
    anchorItem: root
    barWindow: root.barWindow
    text: root.tipText
    hovered: root.tipHovered && root.barWindow !== null
    useMono: true
  }
}
