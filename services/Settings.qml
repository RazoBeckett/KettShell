pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

/*
 * User preferences persisted to kettshell.json under the shell state path.
 * Adapter initializers are the factory defaults; missing keys fall back to them.
 */
Singleton {
  id: root

  readonly property string statePath: Quickshell.statePath("kettshell.json")

  readonly property alias wallpaper: adapter.wallpaper
  readonly property alias ui: adapter.ui
  readonly property alias ai: adapter.ai
  readonly property alias lockscreen: adapter.lockscreen

  readonly property var lockscreenDefaults: ({
    source: "snapshot", image: "", backgroundColor: "", blurPasses: 2,
    blurSize: 4, dimAmount: 55, clockAnimation: true, springFeel: "bouncy",
    fadeDuration: 250, capsuleAnimation: true
  })

  function restoreLockscreenDefaults(): void {
    for (let key of Object.keys(lockscreenDefaults)) lockscreen[key] = lockscreenDefaults[key]
  }

  function lockscreenPreferences() {
    return {
      source: ["snapshot", "image", "solid"].includes(lockscreen.source) ? lockscreen.source : "snapshot",
      image: lockscreen.image,
      backgroundColor: lockscreen.backgroundColor,
      blurPasses: Math.max(0, lockscreen.blurPasses),
      blurSize: Math.max(1, Math.min(16, lockscreen.blurSize)),
      dimAmount: Math.max(0, Math.min(80, lockscreen.dimAmount)),
      clockAnimation: lockscreen.clockAnimation,
      springFeel: lockscreen.springFeel,
      fadeDuration: Math.max(100, Math.min(500, lockscreen.fadeDuration)),
      capsuleAnimation: lockscreen.capsuleAnimation
    }
  }

  // Corner scale, derived from the saved value by φ. Lives outside the
  // adapter so it never leaks into kettshell.json.
  readonly property QtObject rounding: QtObject {
    readonly property real phi: 1.618
    readonly property int lg: adapter.ui.rounding
    readonly property int md: Math.max(0, Math.round(adapter.ui.rounding / phi))
    readonly property int sm: Math.max(0, Math.round(adapter.ui.rounding / (phi * phi)))
    readonly property int xs: Math.max(0, Math.round(adapter.ui.rounding / (phi * phi * phi)))
  }

  FileView {
    path: root.statePath
    watchChanges: true
    printErrors: false

    onFileChanged: reload()
    onAdapterUpdated: writeAdapter()

    JsonAdapter {
      id: adapter

      property JsonObject wallpaper: JsonObject {
        property string directory: "~/Pictures/wallpapers"
        property string current: ""
        property int wipeDeg: 30
      }

      property JsonObject ui: JsonObject {
        property int rounding: 5
        property string fontFamily: "SF Pro Text"
        property string monoFamily: "JetBrains Mono"
        property real fontScale: 13
      }

      property JsonObject lockscreen: JsonObject {
        property string source: root.lockscreenDefaults.source
        property string image: root.lockscreenDefaults.image
        property string backgroundColor: root.lockscreenDefaults.backgroundColor
        property int blurPasses: root.lockscreenDefaults.blurPasses
        property int blurSize: root.lockscreenDefaults.blurSize
        property int dimAmount: root.lockscreenDefaults.dimAmount
        property bool clockAnimation: root.lockscreenDefaults.clockAnimation
        property string springFeel: root.lockscreenDefaults.springFeel
        property int fadeDuration: root.lockscreenDefaults.fadeDuration
        property bool capsuleAnimation: root.lockscreenDefaults.capsuleAnimation
      }

      property JsonObject ai: JsonObject {
        property string provider: "deepgram"
        property string elevenlabsKey: ""
        property string elevenlabsModel: "scribe_v3_live"
        property string deepgramKey: ""
        property string model: "nova-3"
        property string language: "en"
        property bool smartFormat: true
        property bool punctuate: true
        property bool autoCopy: false
        property int retentionDays: 30
      }
    }
  }
}
