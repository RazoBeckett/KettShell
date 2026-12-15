import QtQuick

QtObject {
  id: root

  property bool shown: false
  property real rise: shown ? 1 : 0
  property real fade: shown ? 1 : 0

  Behavior on rise {
    NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.12 }
  }
  Behavior on fade {
    NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
  }
}
