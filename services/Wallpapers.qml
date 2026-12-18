pragma Singleton

import ".."
import "PathUtil.js" as PathUtil
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  readonly property string home: PathUtil.homeDir(Quickshell.env("HOME"), Quickshell.env("USER"))

  readonly property string expandedWallDir: PathUtil.normalize(Settings.wallpaper.directory, home)

  property var scanResult: ({ state: "scanning", files: [], lower: [] })
  readonly property string directoryState: scanResult.state
  readonly property bool scanning: directoryState === "scanning"
  readonly property bool directoryExists: directoryState === "ok"
  readonly property list<string> all: scanResult.files

  property int requestedGeneration: 0
  property var activeScan: null

  Timer {
    id: debounce
    interval: 250
    onTriggered: root.startScan()
  }

  function requestScan(delayed: bool): void {
    requestedGeneration++
    scanResult = { state: "scanning", files: [], lower: [] }
    if (delayed) debounce.restart()
    else {
      debounce.stop()
      Qt.callLater(root.startScan)
    }
  }

  function startScan(): void {
    if (activeScan || debounce.running || !scanning) return
    activeScan = {
      generation: requestedGeneration,
      path: expandedWallDir,
      nohome: expandedWallDir === "" && Settings.wallpaper.directory.trim().length > 0
    }
    scanProc.running = true
  }

  function finishScan(success: bool, output: string): void {
    const request = activeScan
    if (!request) return
    activeScan = null
    if (request.generation === requestedGeneration) {
      const lines = output.split("\n")
      let state = success ? lines.shift() : "scanError"
      if (state === "empty" && request.nohome) state = "nohome"
      if (["empty", "nohome", "missing", "notADir", "noPerm", "ok"].indexOf(state) < 0) state = "scanError"
      const files = state === "ok" ? lines.filter(path => path !== "") : []
      const lower = files.map(path => fileName(path).toLowerCase())
      scanResult = { state: state, files: files, lower: lower }
      if (!Settings.wallpaper.current && files.length > 0) Settings.wallpaper.current = files[0]
    }
    Qt.callLater(root.startScan)
  }

  readonly property string current: Settings.wallpaper.current

  function fileName(path: string): string {
    let i = path.lastIndexOf("/")

    return i >= 0
      ? path.slice(i + 1)
      : path
  }

  function toFileUrl(absPath: string): string {
    return PathUtil.toFileUrl(absPath)
  }

  // Fuzzy score expects already lowercased pattern/text. Higher is better, 0 = no match.
  function fuzzyScore(pattern: string, text: string): real {
    if (!pattern || pattern.length === 0) return 1
    let pLen = pattern.length
    let tLen = text.length
    if (pLen > tLen) return 0
    let idx = text.indexOf(pattern)
    if (idx !== -1) {
      return 100 - idx
    }
    let score = 0
    let prev = -1
    let consecutive = 0
    for (let i = 0; i < pLen; i++) {
      let ch = pattern[i]
      let found = text.indexOf(ch, prev + 1)
      if (found === -1) return 0
      if (prev !== -1 && found === prev + 1) {
        consecutive++
        score += 8 + consecutive * 2
      } else {
        consecutive = 0
        let gap = found - prev - 1
        score -= gap * 1.5
        if (found === 0 || text[found - 1] === "_" || text[found - 1] === "-" || text[found - 1] === " " || text[found - 1] === "." || text[found - 1] === "/") {
          score += 6
        }
      }
      if (i === 0 && found === 0) score += 10
      prev = found
    }
    return score > 0 ? score : 0.5
  }

  function query(filter: string): list<string> {
    const result = scanResult
    if (!filter || filter.trim() === "")
      return result.files
    let q = filter.trim().toLowerCase()
    let scored = []
    for (let i = 0; i < result.files.length; i++) {
      let s = fuzzyScore(q, result.lower[i])
      if (s > 0) scored.push([result.files[i], s])
    }
    scored.sort((a, b) => b[1] - a[1])
    let out = []
    for (let i = 0; i < scored.length; i++) out.push(scored[i][0])
    return out
  }

  function setWallpaper(path: string): void {
    if (!path)
      return

    Settings.wallpaper.current = path
  }

  function refresh(): void {
    requestScan(false)
  }

  Process {
    id: scanProc

    // Capture find's status before sorting so partial scans cannot look successful.
    command: [
      "sh", "-c", `
        if [ -z "$1" ]; then echo empty
        elif [ ! -e "$1" ]; then echo missing
        elif [ ! -d "$1" ]; then echo notADir
        elif [ ! -r "$1" ] || [ ! -x "$1" ]; then echo noPerm
        else
          echo ok
          files=$(find -L "$1" -type f ! -name "$(printf '*\\n*')" \\
            \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o \\
               -iname '*.webp' -o -iname '*.bmp' -o -iname '*.gif' \\) 2>/dev/null) || exit 1
          printf '%s\\n' "$files" | sort
        fi
      `,
      "scan-wallpapers",
      root.activeScan ? root.activeScan.path : ""
    ]

    stdout: StdioCollector { id: scanOutput }

    // Process finishes its collectors before emitting exited.
    onExited: (exitCode, exitStatus) => root.finishScan(exitCode === 0 && exitStatus === 0, scanOutput.text)
    onRunningChanged: {
      if (running || !root.activeScan) return
      const request = root.activeScan
      Qt.callLater(() => {
        if (!scanProc.running && root.activeScan === request) root.finishScan(false, "")
      })
    }
  }

  Component.onCompleted: root.requestScan(false)
  Connections {
    target: Settings.wallpaper
    function onDirectoryChanged() { root.requestScan(true) }
  }

  /*
   * IPC
   */
  IpcHandler {
    target: "wallpaper"

    function list(): string {
      return root.all.join("\n")
    }

    function get(): string {
      return root.current
    }

    function set(path: string): void {
      root.setWallpaper(path)
    }

    function refresh(): void {
      root.refresh()
    }
  }
}
