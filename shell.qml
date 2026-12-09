import "components"
import Quickshell
import QtQuick
import QtQuick.Layouts

Scope {
  id: root

  property string activePopoutKind: ""
  property var activePopoutOwner: null
  readonly property var moduleIds: ["brightness", "volume", "network", "battery", "clock"]
  readonly property var visibleModuleIds: {
    let order = String(Settings.ui.moduleOrder || "").split(",")
    let visibility = String(Settings.ui.moduleVisibility || "").split(",")
    let result = []
    for (let moduleId of order) {
      let id = moduleId.trim()
      if (root.moduleIds.indexOf(id) < 0 || result.indexOf(id) >= 0) continue
      if (visibility.indexOf(id) >= 0) result.push(id)
    }
    for (let id of root.moduleIds) {
      if (result.indexOf(id) < 0 && visibility.indexOf(id) >= 0) result.push(id)
    }
    return result
  }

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
  VolumeBrightnessOsd {}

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
        readonly property bool windowNumbersVisible: Settings.ui.windowNumbersVisible !== false
        readonly property string windowPosition: {
          let value = Settings.ui.windowNumbersPosition
          if (isHorizontal && (value === "left" || value === "center" || value === "right")) return value
          if (!isHorizontal && (value === "top" || value === "center" || value === "bottom")) return value
          return isHorizontal ? "left" : "bottom"
        }
        readonly property string modulesPosition: {
          let value = Settings.ui.modulesPosition
          if (isHorizontal && (value === "left" || value === "center" || value === "right")) return value
          if (!isHorizontal && (value === "top" || value === "center" || value === "bottom")) return value
          return isHorizontal ? "right" : "top"
        }
        property Item fallbackAnchor: null
        property Item brightnessAnchor: null
        property Item volumeAnchor: null
        property Item networkAnchor: null
        property Item batteryAnchor: null

        function moduleComponent(moduleId) {
          if (moduleId === "brightness") return brightnessModule
          if (moduleId === "volume") return volumeModule
          if (moduleId === "network") return networkModule
          if (moduleId === "battery") return batteryModule
          return clockModule
        }

        function configureModule(moduleId, moduleItem) {
          if (moduleId === "brightness" || moduleId === "volume" || moduleId === "network") {
            moduleItem.shell = root
            moduleItem.barWindow = barWindow
          } else if (moduleId === "battery") {
            moduleItem.shell = root
            moduleItem.showPercentage = barWindow.isHorizontal
          } else if (moduleId === "clock") {
            moduleItem.barWindow = barWindow
            moduleItem.vertical = !barWindow.isHorizontal
          }
        }

        function setModuleAnchor(moduleId, moduleItem) {
          if (moduleId === "brightness") brightnessAnchor = moduleItem
          else if (moduleId === "volume") volumeAnchor = moduleItem
          else if (moduleId === "network") networkAnchor = moduleItem
          else if (moduleId === "battery") batteryAnchor = moduleItem
        }

        anchors.top: isTop || isLeft || isRight
        anchors.bottom: isBottom || isLeft || isRight
        anchors.left: isHorizontal || isLeft
        anchors.right: isHorizontal || isRight
        margins.bottom: isBottom ? Sizing.barMargin : 0

        implicitHeight: isHorizontal ? Sizing.barHeight : 0
        implicitWidth: isHorizontal ? 0 : Sizing.barHeight

        color: Colors.transparent

        Component {
          id: horizontalWorkspaces
          Workspaces { vertical: false }
        }

        Component {
          id: verticalWorkspaces
          Workspaces { vertical: true }
        }

        Component {
          id: horizontalModules
          RowLayout {
            spacing: Sizing.moduleSpacing
            Repeater {
              model: root.visibleModuleIds
              delegate: Loader {
                required property string modelData
                sourceComponent: barWindow.moduleComponent(modelData)
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: item ? item.implicitWidth : 0
                Layout.preferredHeight: item ? item.implicitHeight : 0
                onLoaded: if (item) {
                  barWindow.configureModule(modelData, item)
                  barWindow.setModuleAnchor(modelData, item)
                }
                onStatusChanged: if (status !== Loader.Ready) barWindow.setModuleAnchor(modelData, null)
              }
            }
          }
        }

        Component {
          id: verticalModules
          ColumnLayout {
            spacing: Sizing.moduleSpacing
            Repeater {
              model: root.visibleModuleIds
              delegate: Loader {
                required property string modelData
                sourceComponent: barWindow.moduleComponent(modelData)
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: item ? item.implicitWidth : 0
                Layout.preferredHeight: item ? item.implicitHeight : 0
                onLoaded: if (item) {
                  barWindow.configureModule(modelData, item)
                  barWindow.setModuleAnchor(modelData, item)
                }
                onStatusChanged: if (status !== Loader.Ready) barWindow.setModuleAnchor(modelData, null)
              }
            }
          }
        }

        Component {
          id: brightnessModule
          Brightness {}
        }

        Component {
          id: volumeModule
          Volume {}
        }

        Component {
          id: networkModule
          Network {}
        }

        Component {
          id: batteryModule
          Battery {}
        }

        Component {
          id: clockModule
          Clock {}
        }

        Item {
          id: barContent
          anchors.fill: parent

          Component.onCompleted: barWindow.fallbackAnchor = barContent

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

            Repeater {
              model: ["left", "center", "right"]
              delegate: Item {
                required property string modelData
                Layout.fillWidth: true
                Layout.fillHeight: true

                Loader {
                  active: barWindow.windowNumbersVisible && barWindow.windowPosition === modelData
                  anchors.left: modelData === "left" ? parent.left : undefined
                  anchors.horizontalCenter: modelData === "center" ? parent.horizontalCenter : undefined
                  anchors.right: modelData === "right" ? parent.right : undefined
                  anchors.verticalCenter: parent.verticalCenter
                  sourceComponent: horizontalWorkspaces
                }

                Loader {
                  active: barWindow.modulesPosition === modelData
                  anchors.left: modelData === "left" ? parent.left : undefined
                  anchors.horizontalCenter: modelData === "center" ? parent.horizontalCenter : undefined
                  anchors.right: modelData === "right" ? parent.right : undefined
                  anchors.verticalCenter: parent.verticalCenter
                  sourceComponent: horizontalModules
                }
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

            Repeater {
              model: ["top", "center", "bottom"]
              delegate: Item {
                required property string modelData
                Layout.fillWidth: true
                Layout.fillHeight: true

                Loader {
                  active: barWindow.windowNumbersVisible && barWindow.windowPosition === modelData
                  anchors.top: modelData === "top" ? parent.top : undefined
                  anchors.verticalCenter: modelData === "center" ? parent.verticalCenter : undefined
                  anchors.bottom: modelData === "bottom" ? parent.bottom : undefined
                  anchors.horizontalCenter: parent.horizontalCenter
                  sourceComponent: verticalWorkspaces
                }

                Loader {
                  active: barWindow.modulesPosition === modelData
                  anchors.top: modelData === "top" ? parent.top : undefined
                  anchors.verticalCenter: modelData === "center" ? parent.verticalCenter : undefined
                  anchors.bottom: modelData === "bottom" ? parent.bottom : undefined
                  anchors.horizontalCenter: parent.horizontalCenter
                  sourceComponent: verticalModules
                }
              }
            }
          }
        }
      }

      WifiPanel {
        anchorItem: barWindow.networkAnchor || barWindow.fallbackAnchor
        barWindow: barWindow
        shell: root
        open: root.activePopoutKind === "wifi" && NetworkMenuState.visible
      }

      BluetoothPanel {
        anchorItem: barWindow.networkAnchor || barWindow.fallbackAnchor
        barWindow: barWindow
        shell: root
        open: root.activePopoutKind === "bluetooth" && BluetoothMenuState.visible
      }

      VolumePanel {
        anchorItem: barWindow.volumeAnchor || barWindow.fallbackAnchor
        barWindow: barWindow
        shell: root
        open: root.activePopoutKind === "volume"
      }

      BrightnessPanel {
        anchorItem: barWindow.brightnessAnchor || barWindow.fallbackAnchor
        barWindow: barWindow
        shell: root
        open: root.activePopoutKind === "brightness"
      }

      BatteryPanel {
        anchorItem: barWindow.batteryAnchor || barWindow.fallbackAnchor
        barWindow: barWindow
        shell: root
        open: root.activePopoutKind === "battery"
      }
    }
  }
}
