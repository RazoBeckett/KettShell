import "components"
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

Scope {
  id: root

  property var popout: null
  readonly property string activePopoutKind: popout ? popout.kind : ""
  readonly property var activePopoutOwner: popout ? popout.owner : null

  function requestPopout(kind, owner) {
    if (popout && popout.kind === kind && popout.owner === owner) return

    popout = { kind: kind, owner: owner }
    NetworkMenuState.visible = kind === "wifi"
    BluetoothMenuState.visible = kind === "bluetooth"
  }

  function releasePopout(kind, owner) {
    if (!popout) return
    if (kind && popout.kind !== kind) return
    if (owner && popout.owner !== owner) return
    closePopouts()
  }

  function isPopoutActive(kind, owner) {
    return !!popout && popout.kind === kind && popout.owner === owner
  }

  function togglePopout(kind, owner) {
    if (isPopoutActive(kind, owner)) releasePopout(kind, owner)
    else requestPopout(kind, owner)
  }

  function closePopouts() {
    popout = null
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
  LockScreen { id: lockScreen }

  Component.onCompleted: closePopouts()

  Variants {
    model: Quickshell.screens

    Scope {
      id: screenScope
      required property var modelData
      readonly property var monitor: Hyprland.monitorFor(modelData)
      readonly property bool fullscreen: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.hasFullscreen : false
      readonly property bool fallbackBrightnessTarget: !Hyprland.focusedMonitor
        && Quickshell.screens.length > 0 && modelData.name === Quickshell.screens[0].name

      IpcHandler {
        target: (screenScope.monitor && screenScope.monitor.focused) || screenScope.fallbackBrightnessTarget
          ? "brightness" : `brightness-${screenScope.modelData.name}`

        function increase(): void { BrightnessControl.adjustBrightness(10) }
        function decrease(): void { BrightnessControl.adjustBrightness(-10) }
      }

      PanelWindow {
        id: barWindow
        screen: screenScope.modelData

        anchors {
          top: true
          left: true
          right: true
        }
        implicitHeight: Sizing.barHeight
        color: Colors.transparent

        Item {
          id: barContent
          anchors.fill: parent

          TapHandler {
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onTapped: function(eventPoint, button) {
              if (!root.activePopoutOwner) return
              if (root.pointInsideItem(barContent, eventPoint.position, brightnessPill)
                  || root.pointInsideItem(barContent, eventPoint.position, volumePill)
                  || root.pointInsideItem(barContent, eventPoint.position, networkPill)
                  || root.pointInsideItem(barContent, eventPoint.position, batteryPill)) return
              if (!root.pointInsideItem(barContent, eventPoint.position, root.activePopoutOwner)) root.closePopouts()
            }
          }

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Sizing.barMargin
            anchors.rightMargin: Sizing.barMargin
            spacing: 0

            Workspaces {}

            Item { Layout.fillWidth: true }

            RowLayout {
              spacing: Sizing.moduleSpacing
              onXChanged: Qt.callLater(clockPill.syncClockPose)
              onYChanged: Qt.callLater(clockPill.syncClockPose)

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
                id: clockPill
                barWindow: barWindow
                function syncClockPose() {
                  if (!screenScope.modelData || width <= 0 || height <= 0) return
                  let textPoint = clockPill.mapToItem(barContent, textRect.x, textRect.y)
                  let pillPoint = clockPill.mapToItem(barContent, 0, 0)
                  lockScreen.setClockPose(screenScope.modelData.name,
                    Qt.rect(textPoint.x, textPoint.y, textRect.width, textRect.height),
                    Qt.rect(pillPoint.x, pillPoint.y, width, height), textFont, clockPill)
                }

                Component.onCompleted: Qt.callLater(syncClockPose)
                onXChanged: Qt.callLater(syncClockPose)
                onTextRectChanged: Qt.callLater(syncClockPose)
                onTextFontChanged: Qt.callLater(syncClockPose)
                Connections {
                  target: barContent
                  function onWidthChanged() { Qt.callLater(clockPill.syncClockPose) }
                }
              }
            }
          }
        }
      }

      MorphingPopup {
        barWindow: barWindow
        shell: root
        targetKind: (root.activePopoutOwner === brightnessPill
          || root.activePopoutOwner === volumePill
          || root.activePopoutOwner === networkPill
          || root.activePopoutOwner === batteryPill) ? root.activePopoutKind : ""
        targetItem: root.activePopoutOwner === brightnessPill ? brightnessPill
          : root.activePopoutOwner === volumePill ? volumePill
          : root.activePopoutOwner === networkPill ? networkPill
          : root.activePopoutOwner === batteryPill ? batteryPill : null
      }

      VolumeBrightnessOsd {
        screen: screenScope.modelData
        brightnessSource: BrightnessControl
        fullscreen: screenScope.fullscreen && !!screenScope.monitor && screenScope.monitor.focused
      }
    }
  }
}
