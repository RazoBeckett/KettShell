// Based on Torph by Lochie Axon (https://torph.lochie.me/)
import "../../.."
import QtQuick
import "label-morph-engine.js" as Engine

Item {
  id: root

  property alias text: baseLabel.text
  property alias useMono: baseLabel.useMono
  property alias size: baseLabel.size
  property alias weight: baseLabel.weight
  property alias color: baseLabel.color
  property alias font: baseLabel.font
  property alias horizontalAlignment: baseLabel.horizontalAlignment
  property alias verticalAlignment: baseLabel.verticalAlignment
  property alias elide: baseLabel.elide
  property alias wrapMode: baseLabel.wrapMode
  property alias maximumLineCount: baseLabel.maximumLineCount
  property alias lineHeight: baseLabel.lineHeight
  property alias lineHeightMode: baseLabel.lineHeightMode
  property alias renderType: baseLabel.renderType
  property alias textFormat: baseLabel.textFormat
  readonly property alias contentWidth: baseLabel.contentWidth
  readonly property alias contentHeight: baseLabel.contentHeight
  readonly property alias truncated: baseLabel.truncated

  property int duration: 400
  property int easingType: Easing.OutExpo
  property bool interruptOnUpdate: false
  property string locale: "en"
  property bool disabled: false
  property bool animateSize: true
  property bool enableNumbers: true
  property bool enableGroups: true
  property bool enableScale: true
  property bool debug: false
  property int cursorIndex: -1

  readonly property bool morphing: _morphing

  signal animationStarted()
  signal animationCompleted()
  signal animationCancelled()

  property bool _ready: false
  property bool _morphing: false
  property string _lastText: ""
  property string _pendingText: ""
  property bool _hasPending: false
  property var _prevSegments: []
  property var _prevMeasures: ({})
  property var _activeItems: ({})
  property var _exitingItems: []
  property int _pendingCount: 0
  property int _generation: 0

  implicitWidth: baseLabel.implicitWidth
  implicitHeight: baseLabel.implicitHeight

  Behavior on implicitWidth {
    enabled: root._ready && root.animateSize && !root.disabled
    NumberAnimation {
      duration: root.duration
      easing.type: root.easingType
    }
  }

  Behavior on implicitHeight {
    enabled: root._ready && root.animateSize && !root.disabled
    NumberAnimation {
      duration: root.duration
      easing.type: root.easingType
    }
  }

  Label {
    id: baseLabel
    anchors.fill: parent
    opacity: root._morphing ? 0 : 1
  }

  FontMetrics {
    id: fontMetrics
    font: baseLabel.font
  }

  Item {
    id: segmentsLayer
    anchors.fill: parent
  }

  Component {
    id: segmentComponent
    LabelMorphSegment {}
  }

  Timer {
    id: settleTimer
    repeat: false
    onTriggered: root.finishMorph()
  }

  Timer {
    id: coalesceTimer
    interval: 16
    repeat: false
    onTriggered: {
      if (!root._hasPending) return
      var next = root._pendingText
      root._hasPending = false
      if (next !== root._lastText && !root.disabled && root.visible) {
        root.startMorph(next)
      }
    }
  }

  Component.onCompleted: {
    _lastText = root.text
    _ready = true
  }

  Component.onDestruction: clearSegments()

  onTextChanged: {
    if (!_ready) return
    if (disabled || !visible) {
      _hasPending = false
      coalesceTimer.stop()
      if (text === _lastText) return
      cancelMorph()
      _lastText = text
      _prevSegments = []
      _prevMeasures = ({})
      return
    }
    if (_morphing) {
      if (interruptOnUpdate) {
        _hasPending = false
        coalesceTimer.stop()
        startMorph(text)
        return
      }
      _pendingText = text
      _hasPending = true
      if (!coalesceTimer.running) coalesceTimer.start()
      return
    }
    if (text === _lastText) return
    startMorph(text)
  }

  function update(newText) {
    text = String(newText)
  }

  function clearSegments() {
    settleTimer.stop()
    coalesceTimer.stop()
    _hasPending = false
    for (var id in _activeItems) {
      if (_activeItems[id]) _activeItems[id].destroy()
    }
    for (var i = 0; i < _exitingItems.length; i++) {
      if (_exitingItems[i]) _exitingItems[i].destroy()
    }
    _activeItems = ({})
    _exitingItems = []
    _pendingCount = 0
  }

  function cancelMorph() {
    if (_morphing) {
      _generation++
      clearSegments()
      _morphing = false
      animationCancelled()
    }
  }

  function finishMorph() {
    if (!_morphing) return
    if (_hasPending) {
      var next = _pendingText
      _hasPending = false
      coalesceTimer.stop()
      if (next !== _lastText && !disabled && visible) {
        startMorph(next)
        return
      }
    }
    clearSegments()
    _morphing = false
    animationCompleted()
  }

  function onSegmentSettled(seg) {
    if (!seg || seg.exiting) return
    _pendingCount = Math.max(0, _pendingCount - 1)
    if (_pendingCount === 0 && _exitingItems.length === 0) {
      finishMorph()
    }
  }

  function onSegmentExited(seg) {
    var idx = _exitingItems.indexOf(seg)
    if (idx !== -1) _exitingItems.splice(idx, 1)
    if (seg) seg.destroy()
    if (_pendingCount === 0 && _exitingItems.length === 0) {
      finishMorph()
    }
  }

  function measureSegments(segments) {
    var lines = []
    var currentLine = []
    for (var i = 0; i < segments.length; i++) {
      var seg = segments[i]
      if (seg.string === "\n") {
        lines.push(currentLine)
        currentLine = []
      } else {
        currentLine.push(seg)
      }
    }
    lines.push(currentLine)

    var stepH = baseLabel.lineHeightMode === Text.FixedHeight
      ? baseLabel.lineHeight
      : fontMetrics.height * baseLabel.lineHeight
    if (stepH <= 0) stepH = fontMetrics.height

    var totalH = lines.length * stepH
    var containerW = Math.max(root.width, baseLabel.implicitWidth)
    var containerH = Math.max(root.height, baseLabel.implicitHeight)

    var topY = 0
    if (root.verticalAlignment === Text.AlignVCenter) {
      topY = (containerH - totalH) / 2
    } else if (root.verticalAlignment === Text.AlignBottom) {
      topY = containerH - totalH
    }

    var measures = ({})
    for (var li = 0; li < lines.length; li++) {
      var lineSegs = lines[li]
      var lineStr = ""
      for (var k = 0; k < lineSegs.length; k++) {
        lineStr += lineSegs[k].string === "\u00A0" ? " " : lineSegs[k].string
      }
      var lineW = fontMetrics.advanceWidth(lineStr)
      var startX = 0
      if (root.horizontalAlignment === Text.AlignHCenter) {
        startX = (containerW - lineW) / 2
      } else if (root.horizontalAlignment === Text.AlignRight) {
        startX = containerW - lineW
      }

      var offset = 0
      var y = topY + li * stepH
      for (var j = 0; j < lineSegs.length; j++) {
        var s = lineSegs[j]
        var str = s.string === "\u00A0" ? " " : s.string
        var x1 = fontMetrics.advanceWidth(lineStr.slice(0, offset))
        var x2 = fontMetrics.advanceWidth(lineStr.slice(0, offset + str.length))
        measures[s.id] = {
          x: startX + x1,
          y: y,
          w: Math.max(0, x2 - x1),
          h: stepH
        }
        offset += str.length
      }
    }
    return measures
  }

  function findNearestDelta(targetMeasure, anchors) {
    if (!anchors || anchors.length === 0) return { x: 0, y: 0 }
    var bestDist = Infinity
    var best = anchors[0]
    var tx = targetMeasure.x + targetMeasure.w / 2
    var ty = targetMeasure.y + targetMeasure.h / 2
    for (var i = 0; i < anchors.length; i++) {
      var a = anchors[i]
      var ax = a.x + a.w / 2
      var ay = a.y + a.h / 2
      var d = (tx - ax) * (tx - ax) + (ty - ay) * (ty - ay)
      if (d < bestDist) {
        bestDist = d
        best = a
      }
    }
    return { x: best.dx, y: best.dy }
  }

  function computeGroupOrigins(runIds, measureMap) {
    var left = Infinity
    var right = -Infinity
    var top = Infinity
    var bottom = -Infinity
    for (var i = 0; i < runIds.length; i++) {
      var m = measureMap[runIds[i]]
      if (!m) continue
      if (m.x < left) left = m.x
      if (m.x + m.w > right) right = m.x + m.w
      if (m.y < top) top = m.y
      if (m.y + m.h > bottom) bottom = m.y + m.h
    }
    var cx = (left + right) / 2
    var cy = (top + bottom) / 2
    var origins = ({})
    for (var j = 0; j < runIds.length; j++) {
      var id = runIds[j]
      var r = measureMap[id]
      if (r) origins[id] = { x: cx - r.x, y: cy - r.y }
    }
    return origins
  }

  function createSegmentItem(seg, measure) {
    var isSlot = root.enableNumbers && (seg.kind === "digit" || seg.kind === "symbol")
    var item = segmentComponent.createObject(segmentsLayer, {
      segId: seg.id,
      text: seg.string,
      kind: seg.kind || "text",
      isSlot: isSlot,
      debug: root.debug,
      targetX: measure.x,
      targetY: measure.y,
      segWidth: measure.w,
      lineHeight: measure.h,
      useMono: Qt.binding(function() { return root.useMono }),
      size: Qt.binding(function() { return root.size }),
      weight: Qt.binding(function() { return root.weight }),
      textColor: Qt.binding(function() { return root.color }),
      textFont: Qt.binding(function() { return root.font }),
      renderType: Qt.binding(function() { return root.renderType })
    })
    item.settled.connect(root.onSegmentSettled)
    item.exited.connect(root.onSegmentExited)
    return item
  }

  function startMorph(newText) {
    var wasMorphing = _morphing
    if (wasMorphing) {
      animationCancelled()
    }
    _generation++
    settleTimer.stop()

    while (_exitingItems.length > 8) {
      var stale = _exitingItems.shift()
      if (stale) {
        stale.stopAnimations()
        stale.destroy()
      }
    }

    var opts = {
      enableNumbers: root.enableNumbers,
      cursorIndex: root.cursorIndex >= 0 ? root.cursorIndex : null
    }

    if (_prevSegments.length === 0) {
      _prevSegments = Engine.segmentText(_lastText, root.locale, opts)
      _prevMeasures = measureSegments(_prevSegments)
    }

    // Snapshot live positions of currently animating segments before diffing
    var liveSnapshot = ({})
    for (var activeId in _activeItems) {
      var activeItem = _activeItems[activeId]
      if (activeItem && !activeItem.exiting) {
        liveSnapshot[activeId] = {
          x: activeItem.x,
          y: activeItem.y,
          w: activeItem.segWidth,
          h: activeItem.lineHeight,
          opacity: activeItem.segOpacity,
          scale: activeItem.segScale
        }
      }
    }

    var diff = Engine.diffSegments(_prevSegments, newText, root.locale, opts)
    var newSegments = diff.segments
    var splits = diff.splits
    var newMeasures = measureSegments(newSegments)

    // Transfer split word items into per-character items
    for (var splitWordId in splits) {
      var charSegs = splits[splitWordId]
      var wordItem = _activeItems[splitWordId]
      var wordMeasure = liveSnapshot[splitWordId] || _prevMeasures[splitWordId]
      if (wordMeasure) {
        var wordStr = ""
        for (var ci = 0; ci < charSegs.length; ci++) wordStr += charSegs[ci].string
        var charOffset = 0
        for (var cj = 0; cj < charSegs.length; cj++) {
          var cs = charSegs[cj]
          var cx1 = fontMetrics.advanceWidth(wordStr.slice(0, charOffset))
          var cx2 = fontMetrics.advanceWidth(wordStr.slice(0, charOffset + cs.string.length))
          var charM = {
            x: wordMeasure.x + cx1,
            y: wordMeasure.y,
            w: Math.max(0, cx2 - cx1),
            h: wordMeasure.h
          }
          _prevMeasures[cs.id] = charM
          if (wordItem) {
            liveSnapshot[cs.id] = {
              x: charM.x,
              y: charM.y,
              w: charM.w,
              h: charM.h,
              opacity: wordItem.segOpacity,
              scale: wordItem.segScale
            }
          }
          charOffset += cs.string.length
        }
      }
      if (wordItem) {
        wordItem.stopAnimations()
        wordItem.destroy()
        delete _activeItems[splitWordId]
      }
    }

    var newIdSet = ({})
    for (var ni = 0; ni < newSegments.length; ni++) {
      newIdSet[newSegments[ni].id] = true
    }

    var oldIdSet = ({})
    for (var oi = 0; oi < _prevSegments.length; oi++) {
      oldIdSet[_prevSegments[oi].id] = true
    }

    var anchors = []
    var prevIds = []
    var exitingIds = ({})
    for (var pi = 0; pi < _prevSegments.length; pi++) {
      var pSeg = _prevSegments[pi]
      if (pSeg.string === "\n") continue
      prevIds.push(pSeg.id)
      if (newIdSet[pSeg.id]) {
        var pm = liveSnapshot[pSeg.id] || _prevMeasures[pSeg.id]
        var nm = newMeasures[pSeg.id]
        if (pm && nm && pSeg.string !== "\u00A0") {
          anchors.push({
            x: pm.x,
            y: pm.y,
            w: pm.w,
            h: pm.h,
            dx: nm.x - pm.x,
            dy: nm.y - pm.y
          })
        }
      } else if (pSeg.string !== "\u00A0") {
        exitingIds[pSeg.id] = true
      }
    }

    var newIds = []
    var enteringIds = ({})
    for (var nIdx = 0; nIdx < newSegments.length; nIdx++) {
      var nSeg = newSegments[nIdx]
      if (nSeg.string === "\n") continue
      newIds.push(nSeg.id)
      if (!oldIdSet[nSeg.id] && nSeg.string !== "\u00A0") {
        enteringIds[nSeg.id] = true
      }
    }

    var enterGroupOrigins = ({})
    var exitGroupOrigins = ({})
    if (root.enableGroups) {
      var enterRuns = Engine.replacedRuns(newIds, enteringIds)
      for (var eri = 0; eri < enterRuns.length; eri++) {
        if (enterRuns[eri].length >= Engine.GROUP_MIN) {
          var eOrig = computeGroupOrigins(enterRuns[eri], newMeasures)
          for (var eid in eOrig) enterGroupOrigins[eid] = eOrig[eid]
        }
      }
      var exitRuns = Engine.replacedRuns(prevIds, exitingIds)
      for (var xri = 0; xri < exitRuns.length; xri++) {
        if (exitRuns[xri].length >= Engine.GROUP_MIN) {
          var xOrig = computeGroupOrigins(exitRuns[xri], _prevMeasures)
          for (var xid in xOrig) exitGroupOrigins[xid] = xOrig[xid]
        }
      }
    }

    var slideDist = Math.max(fontMetrics.height, fontMetrics.ascent + fontMetrics.descent)
    var nextActive = ({})
    _pendingCount = 0

    // Exit old segments not in newSegments
    for (var oldIdx = 0; oldIdx < _prevSegments.length; oldIdx++) {
      var oldSeg = _prevSegments[oldIdx]
      if (oldSeg.string === "\n" || newIdSet[oldSeg.id]) continue

      var oldItem = _activeItems[oldSeg.id]
      var oldM = liveSnapshot[oldSeg.id] || _prevMeasures[oldSeg.id]
      if (!oldM) continue

      if (!oldItem) {
        oldItem = createSegmentItem(oldSeg, oldM)
      }
      delete _activeItems[oldSeg.id]
      _exitingItems.push(oldItem)

      var exitDelta = findNearestDelta(oldM, anchors)
      var exitGroup = exitGroupOrigins[oldSeg.id]
      oldItem.runExit({
        dx: exitDelta.x,
        dy: exitDelta.y,
        duration: root.duration,
        easingType: root.easingType,
        slideDistance: slideDist,
        enableScale: root.enableScale,
        group: !!exitGroup,
        originX: exitGroup ? exitGroup.x : 0,
        originY: exitGroup ? exitGroup.y : 0
      })
    }

    // Enter or persist new segments
    for (var segIdx = 0; segIdx < newSegments.length; segIdx++) {
      var seg = newSegments[segIdx]
      if (seg.string === "\n") continue
      var nm2 = newMeasures[seg.id]
      if (!nm2) continue

      var existing = _activeItems[seg.id]
      var isPersist = !!oldIdSet[seg.id]

      if (existing) {
        var snap = liveSnapshot[seg.id]
        existing.targetX = nm2.x
        existing.targetY = nm2.y
        existing.segWidth = nm2.w
        existing.lineHeight = nm2.h
        var pDx = snap ? snap.x - nm2.x : 0
        var pDy = snap ? snap.y - nm2.y : 0
        nextActive[seg.id] = existing
        _pendingCount++
        existing.runPersist(pDx, pDy, root.duration, root.easingType)
      } else if (isPersist) {
        var pm2 = _prevMeasures[seg.id]
        var pItem = createSegmentItem(seg, nm2)
        nextActive[seg.id] = pItem
        _pendingCount++
        var dx2 = pm2 ? pm2.x - nm2.x : 0
        var dy2 = pm2 ? pm2.y - nm2.y : 0
        pItem.runPersist(dx2, dy2, root.duration, root.easingType)
      } else {
        var eItem = createSegmentItem(seg, nm2)
        nextActive[seg.id] = eItem
        _pendingCount++
        var enterDelta = findNearestDelta(nm2, anchors)
        var enterGroup = enterGroupOrigins[seg.id]
        eItem.runEnter({
          dx: -enterDelta.x,
          dy: -enterDelta.y,
          duration: root.duration,
          easingType: root.easingType,
          slideDistance: slideDist,
          enableScale: root.enableScale,
          interrupted: wasMorphing,
          group: !!enterGroup,
          originX: enterGroup ? enterGroup.x : 0,
          originY: enterGroup ? enterGroup.y : 0
        })
      }
    }

    _activeItems = nextActive
    _prevSegments = newSegments
    _prevMeasures = newMeasures
    _lastText = newText
    _morphing = true

    animationStarted()
    settleTimer.interval = Math.max(50, root.duration + 120)
    settleTimer.restart()
  }
}
