# Coding Standards

Use these standards when designing and reviewing changes. Match the surrounding component's behavior as well as its appearance. Use [GLOSSARY.md](GLOSSARY.md) for domain terminology, especially the distinction between bar pills, popouts, and panels.

## Checks and review

Run `python3 tests/check_repo.py` after edits. Its source is the authority for mechanical rules covering registration, imports, theme literals, QML hygiene, and settings structure; keep new deterministic rules there rather than adding prose here. The command also runs `qmllint` when available.

Review behavior that static checks cannot establish: unavailable services, device changes, multiple screens, repeated input during transitions, and reopening a surface after dismissal. A passing checker establishes structural consistency; verify changed interactions in a running shell.

Existing files hot-reload. Adding or renaming files, or editing `qmldir`, requires a Quickshell restart before runtime verification.

## Ownership and state

- Keep system operations and shared domain state in services; keep presentation and temporary interaction state with the surface that owns them. Reuse controls from `components/shared` when their interaction contract fits.
- Treat service objects as replaceable and potentially unavailable. Guard nullable objects and, where exposed, readiness before reading or writing device state. Distinguish an unavailable device from a valid zero value.
- Preserve bindings for values supplied by a parent or service. Let reusable controls report user intent through signals, with the owner deciding how to apply it.
- Store user preferences in `Settings`; derive presentation values from them. Keep transient interaction state out of persisted preferences.
- Keep popout selection under shell ownership. Route opening and closing through the shell's existing coordination so switching controls or screens preserves the single active popout.
- Choose screen ownership explicitly. A surface may belong to its initiating screen or intentionally appear on multiple screens; keep shared state coordinated across replicas. Focus-dependent actions follow desktop focus. Review behavior when focus changes or a screen disappears.

## Visual consistency

- **Bar pills**: Icon-only pills use `Sizing.barHeight` squares with a 15px `Typography.icons` glyph. Provide a `Tooltip` with `tipText`, `tipHovered`, and `barWindow`, and a pointing cursor for clickable pills. Text pills size from content.
- **Corner scale (`Settings.rounding`)**: Use `lg` for outer cards, popouts, bar pills, and the settings shell; `md` for tab highlights, device and stream cards, previews, and slider thumbs; `sm` for small controls, chips, toggle thumbs, and slider tracks; `xs` for tiny outlines and dots.
- **Clipping**: Use `ClippingRectangle` with `contentUnderBorder: true` when children reach rounded edges, such as images or sidebar fills. Use `Rectangle { clip: true }` for simple rectangular clipping; it does not clip children to rounded corners.
- **Typography**: Prefer `Label` with `useMono`, `size`, and `weight`. For direct text items, set font properties individually. Use mono for aligned numbers and clocks, and sans for body text and headings.

## Input and feedback

- Clamp writes to the target control's supported range, including controls that permit values above 100%. Use 5% wheel steps for volume and brightness, retaining explicit fine adjustment where the control supports it.
- Keep wheel-only areas from claiming click input with `acceptedButtons: Qt.NoButton`. Review overlapping handlers so controls remain usable through transitions and overlays.
- Disable actions while their prerequisites are unavailable, and show the relevant unavailable, empty, or pending state. Keep service failures distinguishable from successful actions.

## Motion and lifecycle

- For a coordinated transition, prefer one `0..1` driver and derive geometry and opacity from it. Use explicit sequences when phases have different completion conditions or must occur in order.
- Define what repeated activation, reversal, dismissal, and reopening mean while an animation is running. Settle on the latest requested state and release input ownership when the surface closes.
- Keep a closing surface alive long enough to finish its exit animation, while controlling its input region separately from its visual extent.
- Use a small nonzero idle opacity only for a reproduced fade-in rendering issue, with a brief explanation of the constraint. Verify that visually hidden content cannot intercept input.
