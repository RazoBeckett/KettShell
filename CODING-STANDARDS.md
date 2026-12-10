# Coding Standards

Keep QML compact, declarative, and consistent with existing components. Static rules (tokens, `qmldir`, indentation, imports, `Settings.qml` adapter boundaries) are enforced by `python3 tests/check_repo.py`.

## Judgment Calls & Patterns

- **Bar pills**: Icon-only pills are `Sizing.barHeight` squares with a 15px `Typography.icons` glyph, `Tooltip` (`tipText`, `tipHovered`, `barWindow`), and `WrapperMouseArea` (`cursorShape: Qt.PointingHandCursor`). Text pills size from content.
- **Corner scale (`Settings.rounding`)**:
  - `lg`: outer cards, popups, pills, settings shell.
  - `md`: tab highlights, device/stream cards, preview boxes, thumbs, mid-size buttons, slider thumbs.
  - `sm`: small controls (28px icon buttons, chips, toggle thumbs, slider tracks).
  - `xs`: tiny outlines and dots.
- **Clipping**: Use `ClippingRectangle` (`contentUnderBorder: true`) when children reach rounded edges (images, sidebar fills). Use `Rectangle { clip: true }` for simple cards.
- **Typography**: Use `Label` (`useMono`, `size`, `weight`) or set `font.family`, `font.pixelSize`, `font.weight` individually. Mono is for aligned numbers/clocks; sans for body/headings.
- **Interaction & Services**: Guard nullable service objects (`?.`, `??`) and check `ready` before reading. Clamp numeric writes; adjust wheel controls in 5% steps. Use `acceptedButtons: Qt.NoButton` for wheel-only areas.
- **Motion**: Animate one `0..1` driver with a `Behavior` and derive geometry/opacity from it. Keep idle hidden items slightly above `0` opacity if fade-in stutters.
- **Reloading**: Existing files hot-reload; adding/renaming files or editing `qmldir` requires a Quickshell restart.
