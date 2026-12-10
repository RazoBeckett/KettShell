# Settings menu notes

- `SettingsRow` slots are right-aligned `RowLayout`s (240px wide): size child controls with `Layout.preferredWidth`/`Layout.preferredHeight`, not `anchors`.
- `WallpaperTab` uses an inline text field instead of a native folder picker because Qt's non-GTK fallback dialog misbehaves on Wayland overlays.
- `SettingsWindow` relies on Hyprland window rules (`modules/windowrule.conf` / `modules/windowrule.lua`) to float and center (`880x600`, class `org.quickshell`, title `Settings`).
- Adding/removing a tab or editing `qmldir` requires restarting Quickshell (`qs kill`); adding/removing a `SettingsRow` hot-reloads.
