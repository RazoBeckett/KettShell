import "../.."
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects

WlSessionLockSurface {
  id: surface

  required property var lockRoot

  color: Colors.transparent
  onVisibleChanged: if (visible) inputRoot.forceActiveFocus()

  readonly property real uiScale: surface.height > 0 ? surface.height / 1080.0 : 1.0
  // Hyprlock's Pango font size is in points, converted at 96 DPI (scale-exempt).
  readonly property real largeFontSize: 93 * 96 / 72
  readonly property var restPose: lockRoot.clockPoseForScreen(surface.screen, surface.width)
  readonly property real smallFontSize: restPose.font.pixelSize
  readonly property real smallScale: smallFontSize / Math.max(1, largeFontSize)
  readonly property bool entryClockVisible: lockRoot.entryClockVisible[screen?.name] ?? false
  readonly property bool useClockFlight: lockRoot.preferences.clockAnimation && (lockRoot.mode === "unlocking"
    ? (lockRoot.exitClockVisible[screen?.name] ?? false) : entryClockVisible)

  property real centerClockOpacity: lockRoot.clockTarget
  Behavior on centerClockOpacity {
    NumberAnimation { duration: surface.lockRoot.preferences.fadeDuration; easing.type: Easing.InOutQuad }
  }

  property real clockProgress: 0
  Behavior on clockProgress {
    enabled: surface.useClockFlight
    SpringAnimation {
      spring: surface.lockRoot.mode === "unlocking" ? 2.0 : ({ bouncy: 3.0, balanced: 2.5, gentle: 2.0 }[surface.lockRoot.preferences.springFeel] ?? 3.0)
      damping: surface.lockRoot.mode === "unlocking" ? 0.28 : ({ bouncy: 0.20, balanced: 0.28, gentle: 0.36 }[surface.lockRoot.preferences.springFeel] ?? 0.20)
      epsilon: 0.001
    }
  }

  // Entry may overshoot the center; the return stops at the desktop corner.
  property bool clockLanded: false
  onClockProgressChanged: {
    if (lockRoot.mode === "unlocking" && lockRoot.clockTarget === 0 && clockProgress <= 0.001) {
      clockLanded = true
    }
  }
  readonly property real flightProgress: !useClockFlight ? 1 : (clockLanded ? 0 : Math.max(0, clockProgress))
  readonly property real clampedP: Math.min(1, flightProgress)
  readonly property bool atRest: flightProgress === 0
  readonly property bool capturedClockMatches: entryClockVisible && bgLayer.hasScreenshot
    && lockRoot.capturedClockText === lockRoot.timeText
  readonly property real clockHandoff: !useClockFlight ? 0 : (lockRoot.mode === "unlocking"
    ? Math.max(0, Math.min(1, 1 - flightProgress / 0.15))
    : (atRest && bgLayer.dimBlurProgress === 0 ? 1 : 0))
  property int settledFrames: 0

  Binding {
    target: surface
    property: "clockProgress"
    value: surface.lockRoot.clockTarget
  }

  Connections {
    target: inputRoot.Window.window
    function onFrameSwapped() {
      if (!surface.visible) return
      let settled = (surface.useClockFlight ? surface.atRest : surface.centerClockOpacity === 0)
        && surface.lockRoot.clockTarget === 0
        && bgLayer.dimBlurProgress === 0 && !surface.lockRoot.capsuleVisible
        && Math.abs(capsule.appearScale) < 0.005
      surface.settledFrames = settled ? surface.settledFrames + 1 : 0
      surface.lockRoot.surfacePresented(surface.screen.name, surface.settledFrames >= 2)
      if (surface.lockRoot.mode === "unlocking") inputRoot.Window.window.requestUpdate()
    }
  }

  Item {
    id: inputRoot
    anchors.fill: parent
    focus: true

    Component.onCompleted: forceActiveFocus()
    onVisibleChanged: if (visible) forceActiveFocus()
    Keys.onPressed: event => surface.lockRoot.handleKey(event)

    Image {
      id: desktopBackdrop
      anchors.fill: parent
      source: bgLayer.hasScreenshot ? bgLayer.capturedFrame.url
        : (Wallpapers.current ? Wallpapers.toFileUrl(Wallpapers.current) : "")
      fillMode: Image.PreserveAspectCrop
      cache: false
      asynchronous: false
    }

    ShaderEffectSource {
      readonly property rect pill: surface.restPose.pillRect
      x: Math.floor(pill.x)
      y: Math.floor(pill.y)
      width: Math.ceil(pill.width)
      height: Math.ceil(pill.height)
      sourceItem: desktopBackdrop
      sourceRect: Qt.rect(Math.max(0, pill.x - 6), pill.y, 4, pill.height)
      live: true
      visible: bgLayer.hasScreenshot && surface.entryClockVisible
      opacity: surface.capturedClockMatches ? 1 - surface.clockHandoff : 1
    }

    // Fade the complete blurred background into the desktop, retaining its blur on exit.
    Item {
      id: bgLayer
      anchors.fill: parent
      layer.enabled: true
      opacity: surface.lockRoot.mode === "unlocking" || surface.lockRoot.preferences.source !== "snapshot"
        ? dimBlurProgress : 1

      readonly property var capturedFrame: surface.lockRoot ? surface.lockRoot.capturedFrameForScreen(surface.screen) : null
      readonly property bool hasScreenshot: capturedFrame !== null && capturedFrame.url !== undefined

      property real dimBlurProgress: surface.lockRoot ? surface.lockRoot.dimProgress : 0
      readonly property real effectProgress: surface.lockRoot.mode === "unlocking" ? 1 : dimBlurProgress
      readonly property bool useScreenshot: hasScreenshot && surface.lockRoot.preferences.source === "snapshot"
      Behavior on dimBlurProgress {
        NumberAnimation {
          duration: surface.lockRoot.mode === "unlocking" ? 250 : 180
          easing.type: Easing.OutCubic
        }
      }

      readonly property int passCount: surface.lockRoot.preferences.source === "solid"
        ? 0 : surface.lockRoot.preferences.blurPasses
      readonly property string imageSource: surface.lockRoot.preferences.source === "solid" ? ""
        : (surface.lockRoot.preferences.source === "image" && surface.lockRoot.preferences.image
          ? surface.lockRoot.preferences.image : (Wallpapers.current ? Wallpapers.toFileUrl(Wallpapers.current) : ""))

      Item {
        id: bgSourceHost
        anchors.fill: parent

        Image {
          id: screenshotImg
          anchors.fill: parent
          source: bgLayer.useScreenshot ? bgLayer.capturedFrame.url : ""
          fillMode: Image.PreserveAspectCrop
          asynchronous: false
          cache: false
          smooth: true
          visible: bgLayer.useScreenshot
        }

        // Replace the baked clock with the adjacent gap before blurring the scene.
        ShaderEffectSource {
          readonly property rect pill: surface.restPose.pillRect
          x: Math.floor(pill.x)
          y: Math.floor(pill.y)
          width: Math.ceil(pill.width)
          height: Math.ceil(pill.height)
          sourceItem: screenshotImg
          sourceRect: Qt.rect(Math.max(0, pill.x - 6), pill.y, 4, pill.height)
          live: true
          visible: bgLayer.useScreenshot && surface.entryClockVisible
          opacity: surface.capturedClockMatches ? 1 - surface.clockHandoff : 1
        }

        Image {
          id: wallpaperImg
          anchors.fill: parent
          source: !bgLayer.useScreenshot ? bgLayer.imageSource : ""
          fillMode: Image.PreserveAspectCrop
          sourceSize.width: surface.width > 0 ? surface.width : (surface.screen ? surface.screen.width : 1920)
          sourceSize.height: surface.height > 0 ? surface.height : (surface.screen ? surface.screen.height : 1080)
          asynchronous: false
          cache: true
          smooth: true
          mipmap: false
          autoTransform: false
          visible: !bgLayer.useScreenshot && source !== ""
        }

        Rectangle {
          anchors.fill: parent
          color: surface.lockRoot.preferences.backgroundColor || Colors.background
          visible: !bgLayer.useScreenshot && (wallpaperImg.status !== Image.Ready || !wallpaperImg.source)
          z: -1
        }

      }

      Repeater {
        id: blurPasses
        model: bgLayer.passCount
        delegate: ShaderEffectSource {
          required property int index
          anchors.fill: parent
          sourceItem: index === 0 ? bgSourceHost : blurPasses.itemAt(index - 1)
          hideSource: true
          live: true
          layer.enabled: true
          layer.effect: MultiEffect {
            blurEnabled: true
            blurMax: 64
            blur: Math.min(1, surface.lockRoot.preferences.blurSize * Math.SQRT2 * 2 / 64) * bgLayer.effectProgress
            autoPaddingEnabled: false
          }
        }
      }

      Rectangle {
        id: dimOverlay
        anchors.fill: parent
        color: Colors.background
        opacity: surface.lockRoot.preferences.dimAmount / 100 * bgLayer.effectProgress
      }
    }

    // Use the desktop font at rest so the final glyph rasterization also matches.
    Text {
      id: clockText
      opacity: surface.useClockFlight ? 1 - surface.clockHandoff : surface.centerClockOpacity
      text: surface.lockRoot.timeText
      font: surface.atRest ? surface.restPose.font : Qt.font({
        family: surface.restPose.font.family,
        pixelSize: Math.max(1, surface.largeFontSize),
        weight: surface.restPose.font.weight,
        letterSpacing: surface.restPose.font.letterSpacing,
        features: surface.restPose.font.features
      })
      color: Qt.rgba(
        Colors.foreground.r + (Colors.waybarActive.r - Colors.foreground.r) * surface.clampedP,
        Colors.foreground.g + (Colors.waybarActive.g - Colors.foreground.g) * surface.clampedP,
        Colors.foreground.b + (Colors.waybarActive.b - Colors.foreground.b) * surface.clampedP,
        1
      )
      transformOrigin: Item.TopRight
      scale: surface.atRest ? 1 : surface.smallScale + (1 - surface.smallScale) * surface.flightProgress
      readonly property real restRight: Math.round(surface.restPose.textRect.x) + surface.restPose.textRect.width
      readonly property real restTop: Math.round(surface.restPose.textRect.y)
      x: surface.atRest ? Math.round(surface.restPose.textRect.x)
        : restRight + (surface.width / 2 + width / 2 - restRight) * surface.flightProgress - width
      y: restTop + (surface.height / 2 - 310 - height / 2 - restTop) * surface.flightProgress
    }

    Text {
      text: surface.lockRoot.timeText
      font: surface.restPose.font
      color: Colors.foreground
      x: Math.round(surface.restPose.textRect.x)
      y: Math.round(surface.restPose.textRect.y)
      opacity: surface.clockHandoff
      visible: surface.useClockFlight && !surface.capturedClockMatches
    }

    // Password input capsule
    Item {
      id: capsule
      readonly property real lockedWidth: 50
      readonly property real lockedHeight: 50
      readonly property real collapsedSize: 30
      readonly property real dotSize: Math.round(lockedHeight * 0.25 / 2) * 2
      readonly property real dotGap: Math.floor(dotSize * 0.30)
      readonly property real dotStep: dotSize + dotGap
      readonly property real dotsWidth: Math.max(0, surface.lockRoot.dotCount * dotStep - dotGap)
      readonly property real sidePadding: lockedHeight / 2 + dotStep

      readonly property real targetWidth: surface.lockRoot.capsuleCollapsed
        ? collapsedSize
        : Math.min(Math.max(lockedWidth, surface.width - 32), Math.max(lockedWidth, dotsWidth + 2 * sidePadding))
      readonly property real targetHeight: surface.lockRoot.capsuleCollapsed
        ? collapsedSize
        : lockedHeight

      property real animWidth: lockedWidth
      property real animHeight: lockedHeight
      property real prevAnimWidth: lockedWidth
      property real widthVelocity: 0
      property real shakeOffset: 0
      property real appearScale: surface.lockRoot.capsuleVisible ? 1 : 0

      function syncDots(): void {
        let count = surface.lockRoot.dotCount
        while (passwordDots.count > count) passwordDots.remove(passwordDots.count - 1)
        while (passwordDots.count < count) passwordDots.append({ slot: passwordDots.count })
      }

      Component.onCompleted: syncDots()
      ListModel { id: passwordDots }
      Connections {
        target: surface.lockRoot
        function onDotCountChanged() { capsule.syncDots() }
      }

      Behavior on animWidth {
        enabled: surface.lockRoot.preferences.capsuleAnimation
        SpringAnimation {
          spring: 3.0
          damping: 0.22
          epsilon: 0.1
        }
      }

      Behavior on animHeight {
        enabled: surface.lockRoot.preferences.capsuleAnimation
        SpringAnimation {
          spring: 3.0
          damping: 0.25
          epsilon: 0.1
        }
      }

      Behavior on appearScale {
        enabled: surface.lockRoot.preferences.capsuleAnimation
        SpringAnimation {
          spring: 3.2
          damping: 0.28
          epsilon: 0.001
        }
      }

      Binding {
        target: capsule
        property: "animWidth"
        value: capsule.targetWidth
      }

      Binding {
        target: capsule
        property: "animHeight"
        value: capsule.targetHeight
      }

      FrameAnimation {
        running: surface.visible && capsule.visible
        onTriggered: {
          let dt = frameTime > 0 ? frameTime : (1.0 / 60.0)
          capsule.widthVelocity = (capsule.animWidth - capsule.prevAnimWidth) / dt
          capsule.prevAnimWidth = capsule.animWidth
        }
      }

      readonly property real squashBulge: !surface.lockRoot.preferences.capsuleAnimation ? 0 : Math.max(
        -5 * surface.uiScale,
        Math.min(5 * surface.uiScale, -widthVelocity * 0.012)
      )

      width: Math.max(1, animWidth)
      height: Math.max(1, animHeight + squashBulge)
      x: (surface.width - width) / 2 + shakeOffset
      y: (surface.height - height) / 2 + 300
      scale: appearScale
      transformOrigin: Item.Center
      visible: appearScale > 0.005

      Connections {
        target: surface.lockRoot
        function onShakeTriggerChanged() {
          if (surface.lockRoot.shakeTrigger > 0) shakeAnim.restart()
        }
      }

      SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: capsule; property: "shakeOffset"; to: -14 * surface.uiScale; duration: 45; easing.type: Easing.OutQuad }
        NumberAnimation { target: capsule; property: "shakeOffset"; to: 14 * surface.uiScale; duration: 55; easing.type: Easing.InOutQuad }
        NumberAnimation { target: capsule; property: "shakeOffset"; to: -10 * surface.uiScale; duration: 55; easing.type: Easing.InOutQuad }
        NumberAnimation { target: capsule; property: "shakeOffset"; to: 10 * surface.uiScale; duration: 50; easing.type: Easing.InOutQuad }
        NumberAnimation { target: capsule; property: "shakeOffset"; to: -5 * surface.uiScale; duration: 45; easing.type: Easing.InOutQuad }
        NumberAnimation { target: capsule; property: "shakeOffset"; to: 0; duration: 45; easing.type: Easing.OutQuad }
      }

      // Soft drop shadow behind capsule
      Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(Colors.black.r, Colors.black.g, Colors.black.b, 0.35)
        layer.enabled: true
        layer.effect: MultiEffect {
          shadowEnabled: true
          shadowColor: Qt.rgba(Colors.black.r, Colors.black.g, Colors.black.b, 0.6)
          shadowBlur: 0.75
          shadowVerticalOffset: 6 * surface.uiScale
          shadowHorizontalOffset: 0
        }
      }

      // Clipped backdrop blur + translucent fill + thin light border
      ClippingRectangle {
        anchors.fill: parent
        radius: height / 2
        color: Colors.transparent
        contentUnderBorder: true
        border.width: 1
        border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.2)

        ShaderEffectSource {
          anchors.fill: parent
          sourceItem: bgLayer
          sourceRect: Qt.rect(capsule.x, capsule.y, capsule.width, capsule.height)
          live: true
          layer.enabled: true
          layer.effect: MultiEffect {
            blurEnabled: true
            blur: 0.85
            blurMax: 48
            autoPaddingEnabled: false
          }
        }

        Rectangle {
          anchors.fill: parent
          color: Qt.rgba(Colors.surface.r, Colors.surface.g, Colors.surface.b, 0.62)
        }
      }

      // Centered lock icon (fades out on first key, returns at 0 dots)
      Text {
        anchors.centerIn: parent
        text: "lock"
        color: Colors.foreground
        font.family: Typography.icons.family
        font.pixelSize: Math.max(1, Math.round(capsule.lockedHeight * 0.36))
        opacity: surface.lockRoot.iconVisible && surface.lockRoot.dotCount === 0 ? 1 : 0

        Behavior on opacity {
          NumberAnimation {
            duration: surface.lockRoot.mode === "unlocking" ? 90 : 180
            easing.type: Easing.OutCubic
          }
        }
      }

      // Preserve existing delegates so typing animates only the newly added dot.
      Item {
        anchors.centerIn: parent
        width: capsule.width
        height: capsule.height
        clip: true

        Row {
          id: dotsRow
          anchors.centerIn: parent
          spacing: capsule.dotGap
          opacity: surface.lockRoot.dotsVisible ? 1 : 0

          Behavior on opacity {
            NumberAnimation {
              duration: 90
              easing.type: Easing.OutCubic
            }
          }

          Repeater {
            model: passwordDots

            delegate: Rectangle {
              width: capsule.dotSize
              height: capsule.dotSize
              radius: width / 2
              color: Colors.waybarActive
              opacity: 0
              NumberAnimation on opacity {
                from: 0
                to: 1
                duration: surface.lockRoot.preferences.capsuleAnimation ? 160 : 0
                easing.type: Easing.OutCubic
              }
            }
          }
        }
      }
    }
  }
}
