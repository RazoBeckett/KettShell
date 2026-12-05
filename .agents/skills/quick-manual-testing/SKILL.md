---
name: quick-manual-testing
description: manually test this Quickshell project with simulated mouse and keyboard input.
---

Use this skill for live manual testing in this project. Use simulated pointer
and keyboard events instead of physical input. Do not use it for general test
planning.

## Find targets

Inspect live layer surfaces and windows with:

```sh
hyprctl layers -j
hyprctl clients -j
```

When a target's exact position is unclear, add temporary QML logging around
the item:

```qml
let point = window.contentItem.mapFromItem(item, 0, 0)
console.log("click target", name, Math.round(point.x), Math.round(point.y),
  Math.round(item.width), Math.round(item.height))
```

Reload by making an in-place change that Quickshell watches, then remove the
logging before finishing.

Move the simulated cursor to a target with:

```sh
hyprctl dispatch 'hl.dsp.cursor.move({x=400, y=200})'
```

Replace the coordinates with the target's coordinates.

## Send simulated pointer input

Use the virtual mouse helper and its FIFO. It sends pointer events to the
Wayland session without physical mouse input:

```sh
rm -f /tmp/opencode/vmouse.fifo
mkfifo /tmp/opencode/vmouse.fifo
/tmp/opencode/vmoused < /tmp/opencode/vmouse.fifo &
mouse_pid=$!
exec 3>/tmp/opencode/vmouse.fifo

echo click >&3
sleep 0.7
echo click >&3

echo quit >&3
exec 3>&-
wait "$mouse_pid"
```

Move the cursor before clicking a different target:

```sh
hyprctl dispatch 'hl.dsp.cursor.move({x=700, y=300})'
echo click >&3
```

Use a short delay such as `0.15` for rapid-click testing and a longer delay
such as `0.7` for normal interaction testing.

## Send simulated keyboard input

Use `wtype` for key presses:

```sh
wtype -k Escape
```

Use the key name understood by `wtype` for other keys. Keep the target window
focused before sending keyboard input.

## Check the result

Inspect layer surfaces after an interaction:

```sh
hyprctl layers -j | python3 -c '
import json, sys
print("surface-open" if any(
    item.get("namespace") == "quickshell" and item.get("h", 0) > 100
    for monitor in json.load(sys.stdin).values()
    for items in monitor.get("levels", {}).values()
    for item in items
) else "surface-closed")
'
```
