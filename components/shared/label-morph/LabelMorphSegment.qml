import "../../.."
import QtQuick

Item {
  id: segRoot

  property string segId: ""
  property string text: ""
  property string kind: "text"
  property bool isSlot: false
  property bool exiting: false
  property bool debug: false

  property real targetX: 0
  property real targetY: 0
  property real segWidth: 0
  property real lineHeight: 16

  property real flipOffsetX: 0
  property real flipOffsetY: 0
  property real innerOffsetY: 0
  property real segScale: 1
  property real segOpacity: 1
  property real groupOriginX: segWidth / 2
  property real groupOriginY: lineHeight / 2

  property bool useMono: false
  property real size: Typography.sizeSM
  property int weight: Font.Normal
  property color textColor: Colors.foreground
  property font textFont
  property int renderType: Text.QtRendering

  signal exited(Item segment)
  signal settled(Item segment)

  x: targetX + flipOffsetX
  y: targetY + flipOffsetY
  width: segWidth
  height: lineHeight
  clip: isSlot
  opacity: segOpacity

  transform: Scale {
    origin.x: segRoot.groupOriginX
    origin.y: segRoot.groupOriginY
    xScale: segRoot.segScale
    yScale: segRoot.segScale
  }

  Label {
    id: innerLabel
    x: 0
    y: segRoot.innerOffsetY
    text: segRoot.text === "\u00A0" ? " " : segRoot.text
    useMono: segRoot.useMono
    size: segRoot.size
    weight: segRoot.weight
    color: segRoot.textColor
    font: segRoot.textFont
    renderType: segRoot.renderType
  }

  Rectangle {
    visible: segRoot.debug
    anchors.fill: parent
    color: "transparent"
    border.width: 1
    border.color: segRoot.exiting ? Colors.red : (segRoot.isSlot ? Colors.blue : Colors.white)
  }

  ParallelAnimation {
    id: flipAnim
    NumberAnimation {
      id: flipXAnim
      target: segRoot
      property: "flipOffsetX"
      to: 0
    }
    NumberAnimation {
      id: flipYAnim
      target: segRoot
      property: "flipOffsetY"
      to: 0
    }
    onFinished: {
      if (!segRoot.exiting && !enterAnim.running) {
        segRoot.settled(segRoot)
      }
    }
  }

  ParallelAnimation {
    id: enterAnim
    NumberAnimation {
      id: enterInnerYAnim
      target: segRoot
      property: "innerOffsetY"
      to: 0
    }
    NumberAnimation {
      id: enterScaleAnim
      target: segRoot
      property: "segScale"
      to: 1
    }
    SequentialAnimation {
      PauseAnimation {
        id: enterFadeDelay
        duration: 0
      }
      NumberAnimation {
        id: enterFadeAnim
        target: segRoot
        property: "segOpacity"
        to: 1
        easing.type: Easing.Linear
      }
    }
    onFinished: {
      if (!segRoot.exiting && !flipAnim.running) {
        segRoot.settled(segRoot)
      }
    }
  }

  ParallelAnimation {
    id: exitAnim
    NumberAnimation {
      id: exitXAnim
      target: segRoot
      property: "flipOffsetX"
    }
    NumberAnimation {
      id: exitYAnim
      target: segRoot
      property: "flipOffsetY"
    }
    NumberAnimation {
      id: exitInnerYAnim
      target: segRoot
      property: "innerOffsetY"
    }
    NumberAnimation {
      id: exitScaleAnim
      target: segRoot
      property: "segScale"
    }
    NumberAnimation {
      id: exitFadeAnim
      target: segRoot
      property: "segOpacity"
      to: 0
      easing.type: Easing.Linear
    }
    onFinished: segRoot.exited(segRoot)
  }

  function stopAnimations() {
    flipAnim.stop()
    enterAnim.stop()
    exitAnim.stop()
  }

  function startFlip(dx, dy, duration, easingType) {
    flipOffsetX = dx
    flipOffsetY = dy
    if (Math.abs(dx) < 0.1 && Math.abs(dy) < 0.1) {
      flipOffsetX = 0
      flipOffsetY = 0
      return
    }
    flipXAnim.from = dx
    flipXAnim.to = 0
    flipXAnim.duration = duration
    flipXAnim.easing.type = easingType
    flipYAnim.from = dy
    flipYAnim.to = 0
    flipYAnim.duration = duration
    flipYAnim.easing.type = easingType
    flipAnim.start()
  }

  function runPersist(dx, dy, duration, easingType) {
    flipAnim.stop()
    startFlip(dx, dy, duration, easingType)
    if (!flipAnim.running && !enterAnim.running) {
      settled(segRoot)
    }
  }

  function runEnter(opts) {
    exiting = false
    stopAnimations()

    var duration = opts.duration
    var easingType = opts.easingType
    startFlip(opts.dx, opts.dy, duration, easingType)

    if (isSlot) {
      var slideDist = opts.slideDistance
      var startY = kind === "digit" ? -slideDist : slideDist
      innerOffsetY = startY
      enterInnerYAnim.from = startY
      enterInnerYAnim.to = 0
      enterInnerYAnim.duration = duration
      enterInnerYAnim.easing.type = easingType

      segScale = 1
      enterScaleAnim.from = 1
      enterScaleAnim.to = 1
      enterScaleAnim.duration = 0

      var slotStartOpacity = segOpacity >= 1 ? (opts.interrupted ? 0.35 : 0) : segOpacity
      segOpacity = slotStartOpacity
      enterFadeDelay.duration = 0
      enterFadeAnim.from = slotStartOpacity
      enterFadeAnim.to = 1
      enterFadeAnim.duration = Math.max(1, Math.round(duration * (opts.interrupted ? 0.12 : 0.25)))
    } else {
      innerOffsetY = 0
      enterInnerYAnim.from = 0
      enterInnerYAnim.to = 0
      enterInnerYAnim.duration = 0

      var startScale = opts.group ? 0.8 : (opts.enableScale ? 0.95 : 1)
      groupOriginX = opts.group ? opts.originX : segWidth / 2
      groupOriginY = opts.group ? opts.originY : lineHeight / 2
      segScale = startScale
      enterScaleAnim.from = startScale
      enterScaleAnim.to = 1
      enterScaleAnim.duration = duration
      enterScaleAnim.easing.type = easingType

      var textStartOpacity = segOpacity >= 1 ? 0 : segOpacity
      segOpacity = textStartOpacity
      enterFadeDelay.duration = opts.group ? 0 : Math.round(duration * 0.25)
      enterFadeAnim.from = textStartOpacity
      enterFadeAnim.to = 1
      enterFadeAnim.duration = Math.max(1, Math.round(duration * (opts.group ? 0.35 : 0.5)))
    }

    enterAnim.start()
  }

  function runExit(opts) {
    exiting = true
    stopAnimations()

    var duration = opts.duration
    var easingType = opts.easingType

    exitXAnim.from = flipOffsetX
    exitXAnim.to = flipOffsetX + opts.dx
    exitXAnim.duration = duration
    exitXAnim.easing.type = easingType

    exitYAnim.from = flipOffsetY
    exitYAnim.to = flipOffsetY + opts.dy
    exitYAnim.duration = duration
    exitYAnim.easing.type = easingType

    if (isSlot) {
      exitInnerYAnim.from = innerOffsetY
      exitInnerYAnim.to = opts.slideDistance
      exitInnerYAnim.duration = duration
      exitInnerYAnim.easing.type = easingType

      exitScaleAnim.from = segScale
      exitScaleAnim.to = segScale
      exitScaleAnim.duration = 0

      exitFadeAnim.from = segOpacity
      exitFadeAnim.to = 0
      exitFadeAnim.duration = Math.max(1, Math.round(duration * 0.45))
    } else {
      exitInnerYAnim.from = 0
      exitInnerYAnim.to = 0
      exitInnerYAnim.duration = 0

      var endScale = opts.group ? 0.8 : (opts.enableScale ? 0.95 : 1)
      groupOriginX = opts.group ? opts.originX : segWidth / 2
      groupOriginY = opts.group ? opts.originY : lineHeight / 2
      exitScaleAnim.from = segScale
      exitScaleAnim.to = endScale
      exitScaleAnim.duration = duration
      exitScaleAnim.easing.type = easingType

      exitFadeAnim.from = segOpacity
      exitFadeAnim.to = 0
      exitFadeAnim.duration = Math.max(1, Math.round(duration * (opts.group ? 0.45 : 0.25)))
    }

    exitAnim.start()
  }
}
