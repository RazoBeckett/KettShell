import "components"
import Quickshell
import QtQuick
import QtQuick.Layouts

Scope {
  id: root

  property string activePopoutKind: ""
  property var activePopoutOwner: null

  function requestPopout(kind, owner) {
    if (activePopoutKind === kind && activePopoutOwner === owner) return

    activePopoutKind = kind
    activePopoutOwner = owner
    NetworkMenuState.visible = kind === "wifi"
    BluetoothMenuState.visible = kind === "bluetooth"
  }

  function releasePopout(kind, owner) {
    if (kind && activePopoutKind !== kind) return
    if (owner && activePopoutOwner !== owner) return
    closePopouts()
  }

  function isPopoutActive(kind, owner) {
    return activePopoutKind === kind && activePopoutOwner === owner
  }

  function togglePopout(kind, owner) {
    if (isPopoutActive(kind, owner)) releasePopout(kind, owner)
    else requestPopout(kind, owner)
  }

  function closePopouts() {
    activePopoutKind = ""
    activePopoutOwner = null
    NetworkMenuState.visible = false
    BluetoothMenuState.visible = false
  }

  function pointInsideItem(sourceItem, position, targetItem) {
    if (!sourceItem || !position || !targetItem) return false

    try {
      let point = targetItem.mapFromItem(sourceItem, position.x, position.y)
      return point.x >= 0 && point.y >= 0 && point.x <= targetItem.width && point.y <= targetItem.height
    } catch (error) {
      return false
    }
  }

  Background {}
  WallpaperPicker { id: wallpaperPicker }
  SettingsWindow {}
  DictationOsd {}

  Component.onCompleted: closePopouts()

  Variants {
    model: Quickshell.screens

    Scope {
      id: screenScope
      required property var modelData

      PanelWindow {
        id: barWindow
        screen: screenScope.modelData

        readonly property string barLocation: Settings.ui.barLocation === "bottom"
          ? "bottom"
          : Settings.ui.barLocation === "left"
            ? "left"
            : Settings.ui.barLocation === "right"
              ? "right"
              : "top"
        readonly property bool isTop: barLocation === "top"
        readonly property bool isBottom: barLocation === "bottom"
        readonly property bool isLeft: barLocation === "left"
        readonly property bool isRight: barLocation === "right"
        readonly property bool isHorizontal: isTop || isBottom

        anchors.top: isTop || isLeft || isRight
        anchors.bottom: isBottom || isLeft || isRight
        anchors.left: isHorizontal || isLeft
        anchors.right: isHorizontal || isRight

        implicitHeight: isHorizontal ? Sizing.barHeight : 0
        implicitWidth: isHorizontal ? 0 : Sizing.barHeight

        color: Colors.transparent

        Item {
          id: barContent
          anchors.fill: parent

          TapHandler {
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onTapped: function(eventPoint, button) {
              if (!root.activePopoutOwner) return
              if (!root.pointInsideItem(barContent, eventPoint.position, root.activePopoutOwner)) root.closePopouts()
            }
          }

          RowLayout {
            id: horizontalBar
            visible: barWindow.isHorizontal
            anchors.fill: parent
            anchors.leftMargin: Sizing.barMargin
            anchors.rightMargin: Sizing.barMargin
            spacing: 0

            Workspaces {}

            Item { Layout.fillWidth: true }

            RowLayout {
              spacing: Sizing.moduleSpacing

              Brightness {
                id: brightnessPill
                shell: root
                barWindow: barWindow
              }
              Volume {
                id: volumePill
                shell: root
                barWindow: barWindow
              }
              Network {
                id: networkPill
                shell: root
                barWindow: barWindow
              }
              Battery {
                id: batteryPill
                shell: root
              }
              Clock {
                barWindow: barWindow
              }
            }
          }

          ColumnLayout {
            id: verticalBar
            visible: !barWindow.isHorizontal
            anchors.fill: parent
            anchors.topMargin: Sizing.barMargin
            anchors.bottomMargin: Sizing.barMargin
            spacing: Sizing.moduleSpacing

            ColumnLayout {
              Layout.alignment: Qt.AlignHCenter
              spacing: Sizing.moduleSpacing

              Brightness {
                id: verticalBrightnessPill
                shell: root
                barWindow: barWindow
                Layout.alignment: Qt.AlignHCenter
              }
              Volume {
                id: verticalVolumePill
                shell: root
                barWindow: barWindow
                Layout.alignment: Qt.AlignHCenter
              }
              Network {
                id: verticalNetworkPill
                shell: root
                barWindow: barWindow
                Layout.alignment: Qt.AlignHCenter
              }
              Battery {
                id: verticalBatteryPill
                shell: root
                showPercentage: false
                Layout.alignment: Qt.AlignHCenter
              }
              Clock {
                barWindow: barWindow
                vertical: true
                Layout.alignment: Qt.AlignHCenter
              }
            }

            Item { Layout.fillHeight: true }

            Workspaces {
              vertical: true
              Layout.alignment: Qt.AlignHCenter
            }
          }
        }
      }

      WifiPanel {
        anchorItem: barWindow.isHorizontal ? networkPill : verticalNetworkPill
        barWindow: barWindow
        shell: root
        open: root.activePopoutKind === "wifi" && NetworkMenuState.visible
      }

      BluetoothPanel {
        anchorItem: barWindow.isHorizontal ? networkPill : verticalNetworkPill
        barWindow: barWindow
        shell: root
        open: root.activePopoutKind === "bluetooth" && BluetoothMenuState.visible
      }

      VolumePanel {
        anchorItem: barWindow.isHorizontal ? volumePill : verticalVolumePill
        barWindow: barWindow
        shell: root
        open: root.activePopoutKind === "volume"
      }

      BrightnessPanel {
        anchorItem: barWindow.isHorizontal ? brightnessPill : verticalBrightnessPill
        barWindow: barWindow
        shell: root
        open: root.activePopoutKind === "brightness"
      }

      BatteryPanel {
        anchorItem: barWindow.isHorizontal ? batteryPill : verticalBatteryPill
        barWindow: barWindow
        shell: root
        open: root.activePopoutKind === "battery"
      }
    }
  }
}
