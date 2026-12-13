.pragma library

var GROUP_MIN = 6;
var MIN_SIMILARITY = 0.4;
var MAGNITUDE_JUMP = 3;
var MAX_MORPH_PAIRINGS = 2500;
var MAX_LCS_CELLS = 1000000;

var CORE_SEPARATORS = ".,'\u00A0\u202F\u2009\u2007";
var PREFIX_CHARS = "+-\u2212(#";
var SUFFIX_CHARS = "%.,!?:;)\"'\u201D\u2019";
var CURRENCY_RE = /\p{Sc}/u;

var _mintCounter = 0;
var _decimalCache = {};

function mintNumericId() {
  return "\u0000n" + (_mintCounter++);
}

function lcsIndices(a, b) {
  var m = a.length;
  var n = b.length;
  var ai = [];
  var bi = [];
  var prefix = 0;

  while (prefix < m && prefix < n && a[prefix] === b[prefix]) {
    ai.push(prefix);
    bi.push(prefix);
    prefix++;
  }
  if (prefix === m || prefix === n) return [ai, bi];

  var rows = m - prefix + 1;
  var cols = n - prefix + 1;
  var dp = new Uint32Array(rows * cols);

  for (var i = m - 1; i >= prefix; i--) {
    var row = (i - prefix) * cols;
    var next = row + cols;
    for (var j = n - 1; j >= prefix; j--) {
      var col = j - prefix;
      dp[row + col] = a[i] === b[j]
        ? dp[next + col + 1] + 1
        : Math.max(dp[next + col], dp[row + col + 1]);
    }
  }

  var ii = prefix;
  var jj = prefix;
  while (ii < m && jj < n) {
    if (a[ii] === b[jj]) {
      ai.push(ii);
      bi.push(jj);
      ii++;
      jj++;
    } else if (dp[(ii - prefix + 1) * cols + jj - prefix] >= dp[(ii - prefix) * cols + jj - prefix + 1]) {
      ii++;
    } else {
      jj++;
    }
  }

  return [ai, bi];
}

function createIdAllocator() {
  var used = {};
  return {
    reserve: function(id) {
      used[id] = true;
    },
    has: function(id) {
      return !!used[id];
    },
    take: function(base, held) {
      var free = function(id) {
        return !used[id] && (!held || !held[id]);
      };
      if (free(base)) {
        used[base] = true;
        return base;
      }
      var i = 1;
      while (!free(base + "~" + i)) i++;
      var id = base + "~" + i;
      used[id] = true;
      return id;
    }
  };
}

function isDigit(ch) {
  return ch >= "0" && ch <= "9";
}

function hasDigit(str) {
  for (var i = 0; i < str.length; i++) {
    if (isDigit(str[i])) return true;
  }
  return false;
}

function isAffix(ch, set) {
  return set.indexOf(ch) !== -1 || CURRENCY_RE.test(ch);
}

function isNumericWord(word) {
  var start = 0;
  var end = word.length;

  while (start < end && isAffix(word[start], PREFIX_CHARS)) start++;
  while (end > start && isAffix(word[end - 1], SUFFIX_CHARS)) end--;

  if (start >= end) return false;
  if (!isDigit(word[start]) || !isDigit(word[end - 1])) return false;

  for (var i = start; i < end; i++) {
    var ch = word[i];
    if (!isDigit(ch) && CORE_SEPARATORS.indexOf(ch) === -1) return false;
  }
  return true;
}

function numericSkeleton(word) {
  var out = "";
  for (var i = 0; i < word.length; i++) {
    var ch = word[i];
    if (!isDigit(ch) && CORE_SEPARATORS.indexOf(ch) === -1) out += ch;
  }
  return out;
}

function classifyKind(ch) {
  return isDigit(ch) ? "digit" : "symbol";
}

function decimalSeparator(locale) {
  var key = String(locale || "en");
  if (_decimalCache[key]) return _decimalCache[key];

  var sep = ".";
  try {
    if (typeof Intl !== "undefined" && typeof Intl.NumberFormat === "function") {
      var fmt = new Intl.NumberFormat(key);
      if (typeof fmt.formatToParts === "function") {
        var parts = fmt.formatToParts(1.1);
        for (var i = 0; i < parts.length; i++) {
          if (parts[i].type === "decimal") {
            sep = parts[i].value;
            break;
          }
        }
      }
    }
  } catch (e) {
    sep = ".";
  }

  _decimalCache[key] = sep;
  return sep;
}

function isGrouping(ch, decimalChar) {
  return ch !== decimalChar && CORE_SEPARATORS.indexOf(ch) !== -1;
}

function keptIndices(chars, decimalChar) {
  var indices = [];
  for (var i = 0; i < chars.length; i++) {
    if (!isGrouping(chars[i], decimalChar)) indices.push(i);
  }
  return indices;
}

function groupingIndices(chars, decimalChar) {
  var indices = [];
  for (var i = 0; i < chars.length; i++) {
    if (isGrouping(chars[i], decimalChar)) indices.push(i);
  }
  return indices;
}

function findPivot(chars, start, end, decimalChar) {
  for (var i = end - 1; i >= start; i--) {
    if (chars[i] === decimalChar) return i;
  }
  return end;
}

function integerDigits(chars, start, pivot) {
  var count = 0;
  for (var i = start; i < pivot; i++) {
    if (isDigit(chars[i])) count++;
  }
  return count;
}

function digitIndices(chars, from, to) {
  var indices = [];
  for (var i = from; i < to; i++) {
    if (isDigit(chars[i])) indices.push(i);
  }
  return indices;
}

function cursorMatch(oldChars, newChars, cursor, decimalChar) {
  var matches = {};
  var oldKept = keptIndices(oldChars, decimalChar);
  var newKept = keptIndices(newChars, decimalChar);
  var pair = function(ni, oi) {
    matches[newKept[ni]] = oldKept[oi];
  };

  var keptCursor = 0;
  while (keptCursor < newKept.length && newKept[keptCursor] < cursor) keptCursor++;

  var lenDiff = newKept.length - oldKept.length;
  var i, oldIdx;

  if (lenDiff > 0) {
    var editStart = keptCursor - lenDiff;
    for (i = 0; i < editStart && i < oldKept.length; i++) pair(i, i);
    for (i = keptCursor; i < newKept.length; i++) {
      oldIdx = i - lenDiff;
      if (oldIdx >= 0 && oldIdx < oldKept.length) pair(i, oldIdx);
    }
  } else if (lenDiff < 0) {
    for (i = 0; i < keptCursor && i < newKept.length; i++) pair(i, i);
    for (i = keptCursor; i < newKept.length; i++) {
      oldIdx = i - lenDiff;
      if (oldIdx >= 0 && oldIdx < oldKept.length) pair(i, oldIdx);
    }
  } else {
    for (i = 0; i < newKept.length; i++) {
      if (newChars[newKept[i]] === oldChars[oldKept[i]]) pair(i, i);
    }
  }

  var oldSeps = groupingIndices(oldChars, decimalChar);
  var newSeps = groupingIndices(newChars, decimalChar);
  for (var k = 1; k <= oldSeps.length && k <= newSeps.length; k++) {
    var oi = oldSeps[oldSeps.length - k];
    var ni = newSeps[newSeps.length - k];
    if (oldChars[oi] === newChars[ni]) matches[ni] = oi;
  }

  return matches;
}

function placeMatch(oldChars, newChars, decimalChar) {
  var matches = {};
  var start = 0;
  while (
    start < oldChars.length &&
    start < newChars.length &&
    oldChars[start] === newChars[start] &&
    !isDigit(oldChars[start])
  ) {
    matches[start] = start;
    start++;
  }

  var oldEnd = oldChars.length;
  var newEnd = newChars.length;
  while (
    oldEnd > start &&
    newEnd > start &&
    oldChars[oldEnd - 1] === newChars[newEnd - 1] &&
    !isDigit(oldChars[oldEnd - 1])
  ) {
    matches[newEnd - 1] = oldEnd - 1;
    oldEnd--;
    newEnd--;
  }

  var oldPivot = findPivot(oldChars, start, oldEnd, decimalChar);
  var newPivot = findPivot(newChars, start, newEnd, decimalChar);

  var oldDigits = integerDigits(oldChars, start, oldPivot);
  var newDigits = integerDigits(newChars, start, newPivot);

  if (oldDigits > 0 && newDigits > 0 && Math.abs(oldDigits - newDigits) >= MAGNITUDE_JUMP) {
    return matches;
  }

  function matchSeparator(oldIndex, newIndex) {
    var ch = oldChars[oldIndex];
    if (isDigit(ch)) return;
    if (ch === newChars[newIndex]) matches[newIndex] = oldIndex;
  }

  function matchDigits(oldFrom, oldTo, newFrom, newTo, towardsPivot) {
    var oldIndices = digitIndices(oldChars, oldFrom, oldTo);
    var newIndices = digitIndices(newChars, newFrom, newTo);

    if (oldIndices.length === newIndices.length || !towardsPivot) {
      var pairs = Math.min(oldIndices.length, newIndices.length);
      for (var k = 0; k < pairs; k++) {
        var oi = oldIndices[k];
        var ni = newIndices[k];
        if (oldChars[oi] === newChars[ni]) matches[ni] = oi;
      }
      return false;
    }

    var oldRun = oldIndices.map(function(idx) { return oldChars[idx]; }).reverse();
    var newRun = newIndices.map(function(idx) { return newChars[idx]; }).reverse();
    var res = lcsIndices(oldRun, newRun);
    var ai = res[0];
    var bi = res[1];

    for (var k2 = 0; k2 < ai.length; k2++) {
      var oi2 = oldIndices[oldIndices.length - 1 - ai[k2]];
      var ni2 = newIndices[newIndices.length - 1 - bi[k2]];
      matches[ni2] = oi2;
    }
    return ai.length > 0;
  }

  var reshaped = matchDigits(start, oldPivot, start, newPivot, true);
  if (!reshaped) {
    for (var k = 1; oldPivot - k >= start && newPivot - k >= start; k++) {
      matchSeparator(oldPivot - k, newPivot - k);
    }
  }

  if (oldPivot < oldEnd && newPivot < newEnd) {
    matches[newPivot] = oldPivot;
    for (var k2 = 1; oldPivot + k2 < oldEnd && newPivot + k2 < newEnd; k2++) {
      matchSeparator(oldPivot + k2, newPivot + k2);
    }
    matchDigits(oldPivot + 1, oldEnd, newPivot + 1, newEnd, false);
  }

  return matches;
}

function segmentNumber(value, prevSegments, cursorIndex, decimalChar, mint) {
  var dec = decimalChar || ".";
  var mintFn = mint || mintNumericId;
  var chars = value.split("");

  if (!prevSegments || prevSegments.length === 0) {
    return chars.map(function(ch) {
      return {
        id: mintFn(),
        string: ch === " " ? "\u00A0" : ch,
        kind: classifyKind(ch)
      };
    });
  }

  var oldChars = prevSegments.map(function(s) {
    return s.string === "\u00A0" ? " " : s.string;
  });

  var matches = cursorIndex != null
    ? cursorMatch(oldChars, chars, cursorIndex, dec)
    : placeMatch(oldChars, chars, dec);

  var usedIds = {};
  for (var niKey in matches) {
    usedIds[prevSegments[matches[niKey]].id] = true;
  }

  var result = [];
  for (var i = 0; i < chars.length; i++) {
    var ch = chars[i];
    var kind = classifyKind(ch);
    var displayChar = ch === " " ? "\u00A0" : ch;

    if (Object.prototype.hasOwnProperty.call(matches, i)) {
      result.push({
        id: prevSegments[matches[i]].id,
        string: displayChar,
        kind: kind
      });
    } else {
      var id = mintFn();
      while (usedIds[id]) id = mintFn();
      usedIds[id] = true;
      result.push({ id: id, string: displayChar, kind: kind });
    }
  }

  return result;
}

function groupIntoWords(segments) {
  var groups = [];
  var current = [];

  var flush = function() {
    if (current.length === 0) return;
    groups.push({
      word: current.map(function(s) { return s.string; }).join(""),
      segments: current
    });
    current = [];
  };

  for (var i = 0; i < segments.length; i++) {
    var seg = segments[i];
    if (seg.string === "\u00A0" || seg.string === "\n") flush();
    else current.push(seg);
  }
  flush();
  return groups;
}

function allocSegmentId(part, index, alloc) {
  return alloc.has(part) ? alloc.take(part + "-" + index) : alloc.take(part);
}

function segmentsFallback(value, byWord, offset, alloc) {
  var parts = byWord ? value.split(" ") : value.split("");
  var segments = [];
  var index = offset;

  for (var i = 0; i < parts.length; i++) {
    var part = parts[i];
    if (byWord && i > 0) {
      segments.push({ id: alloc.take("space-" + index), string: "\u00A0", kind: "text" });
      index += 1;
    }
    if (part.length > 0) {
      segments.push({ id: allocSegmentId(part, index, alloc), string: part, kind: "text" });
      index += part.length;
    }
  }
  return segments;
}

function expandClaims(segments, enableNumbers, alloc) {
  if (!enableNumbers) return segments;
  var out = [];
  var run = [];

  var flush = function() {
    if (run.length === 0) return;
    var word = run.map(function(s) { return s.string; }).join("");
    if (isNumericWord(word)) {
      var numSegs = segmentNumber(word, null, null, ".", function() {
        return alloc.take(mintNumericId());
      });
      for (var i = 0; i < numSegs.length; i++) out.push(numSegs[i]);
    } else {
      for (var j = 0; j < run.length; j++) out.push(run[j]);
    }
    run = [];
  };

  for (var i = 0; i < segments.length; i++) {
    var seg = segments[i];
    if (seg.string === "\u00A0" || seg.string === "\n") {
      flush();
      out.push(seg);
    } else {
      run.push(seg);
    }
  }
  flush();
  return out;
}

function segmentText(value, locale, options) {
  var opts = options || {};
  var enableNumbers = opts.enableNumbers !== false;
  var hasNewlines = value.indexOf("\n") !== -1;
  var byWord = value.indexOf(" ") !== -1 || hasNewlines;
  var alloc = createIdAllocator();

  if (hasNewlines) {
    var lines = value.split("\n");
    var allSegments = [];
    var offset = 0;

    for (var li = 0; li < lines.length; li++) {
      var line = lines[li];
      if (li > 0) {
        allSegments.push({ id: alloc.take("newline-" + offset), string: "\n", kind: "text" });
        offset += 1;
      }
      if (line.length > 0) {
        var lineSegs = segmentsFallback(line, true, offset, alloc);
        for (var k = 0; k < lineSegs.length; k++) allSegments.push(lineSegs[k]);
      }
      offset += line.length;
    }
    return expandClaims(allSegments, enableNumbers, alloc);
  }

  var segs = segmentsFallback(value, byWord, 0, alloc);
  return expandClaims(segs, enableNumbers, alloc);
}

function charSimilarity(a, b) {
  if (a.length === 0 || b.length === 0) return 0;
  var matched = lcsIndices(a.split(""), b.split(""))[0];
  return matched.length / Math.max(a.length, b.length);
}

function pairAffinity(enableNumbers, a, b) {
  if (enableNumbers && (hasDigit(a) || hasDigit(b)) && numericSkeleton(a) === numericSkeleton(b)) {
    return 1;
  }
  return charSimilarity(a, b);
}

function gapIndices(count, matchedSet) {
  var gaps = [];
  var anchors = 0;
  for (var i = 0; i < count; i++) {
    gaps.push(anchors);
    if (matchedSet[i]) anchors++;
  }
  return gaps;
}

function splitIntoChars(oldGroup, splits, takeFn) {
  var out = [];
  for (var i = 0; i < oldGroup.segments.length; i++) {
    var seg = oldGroup.segments[i];
    if (seg.string.length <= 1) {
      out.push(seg);
      continue;
    }
    var chars = seg.string.split("");
    var charSegs = [];
    for (var c = 0; c < chars.length; c++) {
      charSegs.push({
        id: takeFn(seg.id + ":" + c),
        string: chars[c],
        kind: "text"
      });
    }
    splits[seg.id] = charSegs;
    for (var j = 0; j < charSegs.length; j++) out.push(charSegs[j]);
  }
  return out;
}

function asNumberSegments(segments) {
  return segments.map(function(seg) {
    return {
      id: seg.id,
      string: seg.string,
      kind: (seg.kind === "digit" || seg.kind === "symbol") ? seg.kind : classifyKind(seg.string)
    };
  });
}

function diffSegments(oldSegments, newText, locale, options) {
  var opts = options || {};
  var enableNumbers = opts.enableNumbers !== false;
  var newHasSpaces = /[ \u00A0]/.test(newText);
  var newHasNewlines = newText.indexOf("\n") !== -1;
  var oldWords = groupIntoWords(oldSegments);

  var token = function(word) {
    if (enableNumbers && isNumericWord(word)) return "\u0000pnum\u0000#";
    return word;
  };

  var involved = enableNumbers && (
    hasDigit(newText) ||
    oldWords.some(function(g) { return hasDigit(g.word); })
  );

  if (oldWords.length <= 1 && !newHasSpaces && !newHasNewlines && !involved) {
    return {
      segments: segmentText(newText, locale, opts),
      splits: {}
    };
  }

  var newWordStrings = [];
  var newSeparators = [];
  var parts = newText.split(/( |\u00A0|\n)/);
  var pendingSeps = [];

  for (var p = 0; p < parts.length; p++) {
    var part = parts[p];
    if (part === " " || part === "\u00A0" || part === "\n") {
      pendingSeps.push(part);
    } else if (part.length > 0) {
      newSeparators.push(pendingSeps);
      newWordStrings.push(part);
      pendingSeps = [];
    }
  }
  var trailingSeparators = pendingSeps;
  var oldWordStrings = oldWords.map(function(g) { return g.word; });

  if (oldWordStrings.length * newWordStrings.length > MAX_LCS_CELLS) {
    return {
      segments: segmentText(newText, locale, opts),
      splits: {}
    };
  }

  var lcs = lcsIndices(oldWordStrings.map(token), newWordStrings.map(token));
  var oldLcsIdx = lcs[0];
  var newLcsIdx = lcs[1];
  var oldMatchedSet = {};
  var newMatchedSet = {};
  var newToOldWord = {};

  for (var k = 0; k < newLcsIdx.length; k++) {
    oldMatchedSet[oldLcsIdx[k]] = true;
    newMatchedSet[newLcsIdx[k]] = true;
    newToOldWord[newLcsIdx[k]] = oldLcsIdx[k];
  }

  var oldUnmatched = [];
  var newUnmatched = [];
  for (var oi = 0; oi < oldWordStrings.length; oi++) {
    if (!oldMatchedSet[oi]) oldUnmatched.push(oi);
  }
  for (var ni = 0; ni < newWordStrings.length; ni++) {
    if (!newMatchedSet[ni]) newUnmatched.push(ni);
  }

  var exactUsed = {};
  for (var ui = 0; ui < newUnmatched.length; ui++) {
    var nIdx = newUnmatched[ui];
    for (var uj = 0; uj < oldUnmatched.length; uj++) {
      var oIdx = oldUnmatched[uj];
      if (exactUsed[oIdx]) continue;
      if (token(newWordStrings[nIdx]) === token(oldWordStrings[oIdx])) {
        newToOldWord[nIdx] = oIdx;
        exactUsed[oIdx] = true;
        break;
      }
    }
  }

  oldUnmatched = oldUnmatched.filter(function(i) { return !exactUsed[i]; });
  newUnmatched = newUnmatched.filter(function(i) { return !Object.prototype.hasOwnProperty.call(newToOldWord, i); });

  var morphPairs = {};
  var usedOld = {};
  var oldGaps = gapIndices(oldWordStrings.length, oldMatchedSet);
  var newGaps = gapIndices(newWordStrings.length, newMatchedSet);

  if (oldUnmatched.length * newUnmatched.length <= MAX_MORPH_PAIRINGS) {
    for (var mi = 0; mi < newUnmatched.length; mi++) {
      var mNew = newUnmatched[mi];
      var bestOi = -1;
      var bestSim = MIN_SIMILARITY;

      for (var mj = 0; mj < oldUnmatched.length; mj++) {
        var mOld = oldUnmatched[mj];
        if (usedOld[mOld]) continue;
        if (oldGaps[mOld] !== newGaps[mNew]) continue;
        var sim = pairAffinity(enableNumbers, oldWordStrings[mOld], newWordStrings[mNew]);
        if (sim > bestSim) {
          bestSim = sim;
          bestOi = mOld;
        }
      }

      if (bestOi >= 0) {
        morphPairs[mNew] = bestOi;
        usedOld[bestOi] = true;
      }
    }
  }

  var plans = [];
  for (var pi = 0; pi < newWordStrings.length; pi++) {
    var hasLcs = Object.prototype.hasOwnProperty.call(newToOldWord, pi);
    var pOi = hasLcs ? newToOldWord[pi] : morphPairs[pi];
    if (pOi === undefined) {
      plans.push({ mode: "fresh" });
    } else if (enableNumbers && isNumericWord(newWordStrings[pi])) {
      plans.push({ mode: "number", oi: pOi });
    } else {
      plans.push({ mode: hasLcs ? "reuse" : "morph", oi: pOi });
    }
  }

  var alloc = createIdAllocator();
  for (var r = 0; r < plans.length; r++) {
    var plan = plans[r];
    if (plan.mode === "fresh") continue;
    var oldGroup = oldWords[plan.oi];
    if (plan.mode !== "reuse" && oldGroup.segments.length === 1) continue;
    for (var s = 0; s < oldGroup.segments.length; s++) {
      alloc.reserve(oldGroup.segments[s].id);
    }
  }

  var splits = {};
  var held = {};
  for (var h = 0; h < oldSegments.length; h++) held[oldSegments[h].id] = true;

  var cuts = {};
  var cut = function(oi) {
    if (!cuts[oi]) {
      cuts[oi] = splitIntoChars(oldWords[oi], splits, function(base) {
        return alloc.take(base, held);
      });
    }
    return cuts[oi];
  };
  for (var cIdx = 0; cIdx < plans.length; cIdx++) {
    if (plans[cIdx].mode === "morph") cut(plans[cIdx].oi);
  }

  var segments = [];
  var charOffset = 0;

  function pushSeparators(seps) {
    for (var si = 0; si < seps.length; si++) {
      var sep = seps[si];
      if (sep === "\n") {
        segments.push({ id: alloc.take("newline-" + charOffset), string: "\n", kind: "text" });
      } else {
        segments.push({ id: alloc.take("space-" + charOffset), string: "\u00A0", kind: "text" });
      }
      charOffset++;
    }
  }

  var decSep = decimalSeparator(locale);

  for (var wi = 0; wi < newWordStrings.length; wi++) {
    pushSeparators(newSeparators[wi] || (wi > 0 ? [" "] : []));
    var wPlan = plans[wi];
    var newWord = newWordStrings[wi];

    if (wPlan.mode === "reuse") {
      var reuseSegs = oldWords[wPlan.oi].segments;
      for (var rs = 0; rs < reuseSegs.length; rs++) segments.push(reuseSegs[rs]);
    } else if (wPlan.mode === "number") {
      var prevNum = asNumberSegments(cut(wPlan.oi));
      var numSegs = segmentNumber(newWord, prevNum, opts.cursorIndex != null ? opts.cursorIndex - charOffset : null, decSep, function() {
        return alloc.take(mintNumericId());
      });
      for (var ns = 0; ns < numSegs.length; ns++) segments.push(numSegs[ns]);
    } else if (wPlan.mode === "morph") {
      var oldCharSegs = cut(wPlan.oi);
      var oldChars = oldWords[wPlan.oi].word.split("");
      var newChars = newWord.split("");
      var charLcs = lcsIndices(oldChars, newChars);
      var oldCharLcs = charLcs[0];
      var newCharLcs = charLcs[1];

      var newCharToOldSeg = {};
      for (var ck = 0; ck < newCharLcs.length; ck++) {
        var oldSeg = oldCharSegs[oldCharLcs[ck]];
        if (oldSeg) newCharToOldSeg[newCharLcs[ck]] = oldSeg;
      }

      for (var ci = 0; ci < newChars.length; ci++) {
        if (newCharToOldSeg[ci]) {
          segments.push({ id: newCharToOldSeg[ci].id, string: newChars[ci], kind: "text" });
        } else {
          segments.push({ id: alloc.take(newWord + "~" + ci), string: newChars[ci], kind: "text" });
        }
      }
    } else if (enableNumbers && isNumericWord(newWord)) {
      var freshNum = segmentNumber(newWord, null, null, decSep, function() {
        return alloc.take(mintNumericId());
      });
      for (var fns = 0; fns < freshNum.length; fns++) segments.push(freshNum[fns]);
    } else {
      segments.push({ id: alloc.take(newWord), string: newWord, kind: "text" });
    }

    charOffset += newWord.length;
  }

  pushSeparators(trailingSeparators);
  return { segments: segments, splits: splits };
}

function replacedRuns(allIds, movingIdSet) {
  var runs = [];
  var run = [];
  var flush = function() {
    if (run.length > 0) runs.push(run);
    run = [];
  };
  for (var i = 0; i < allIds.length; i++) {
    var id = allIds[i];
    if (movingIdSet[id]) run.push(id);
    else flush();
  }
  flush();
  return runs;
}
