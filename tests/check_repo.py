#!/usr/bin/env python3
"""Static lints and structural tests replacing enforceable prose rules."""

from __future__ import annotations

import pathlib
import re
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
QML_DIRS = ["components", "services", "states", "theme"]


def iter_qml_files() -> list[pathlib.Path]:
    files = [ROOT / "shell.qml"]
    for d in QML_DIRS:
        base = ROOT / d
        if base.exists():
            files.extend(sorted(base.rglob("*.qml")))
    return [f for f in files if f.exists()]


def strip_comments(text: str) -> str:
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
    text = re.sub(r"//[^\n]*", "", text)
    return text


def check_qmldir(errors: list[str]) -> None:
    qmldir = ROOT / "qmldir"
    if not qmldir.exists():
        errors.append("qmldir: missing root qmldir")
        return

    registered: dict[str, tuple[bool, pathlib.Path]] = {}
    for lineno, raw in enumerate(qmldir.read_text().splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if parts[0] == "singleton" and len(parts) == 4:
            is_singleton, name, _, rel_path = True, parts[1], parts[2], parts[3]
        elif len(parts) == 3:
            is_singleton, name, _, rel_path = False, parts[0], parts[1], parts[2]
        else:
            errors.append(f"qmldir:{lineno}: malformed entry: {raw}")
            continue

        target = ROOT / rel_path
        if not target.exists():
            errors.append(f"qmldir:{lineno}: missing file {rel_path}")
            continue
        if target.stem != name:
            errors.append(f"qmldir:{lineno}: type {name} != filename {target.stem}")
        if not name[0].isupper():
            errors.append(f"qmldir:{lineno}: type {name} must be PascalCase")

        has_pragma = "pragma Singleton" in strip_comments(target.read_text())
        if is_singleton != has_pragma:
            errors.append(
                f"qmldir:{lineno}: {name} singleton mismatch "
                f"(qmldir={is_singleton}, pragma={has_pragma})"
            )
        registered[str(target.relative_to(ROOT))] = (is_singleton, target)

    for d in QML_DIRS:
        base = ROOT / d
        if not base.exists():
            continue
        for f in sorted(base.rglob("*.qml")):
            rel = str(f.relative_to(ROOT))
            # components/Background.qml is imported directly via `import "components"` in shell.qml
            if rel == "components/Background.qml":
                continue
            if rel not in registered:
                errors.append(f"{rel}: component not registered in qmldir")


def check_qml_files(errors: list[str]) -> None:
    hex_re = re.compile(r'["\']#[0-9a-fA-F]{3,8}["\']')
    radius_re = re.compile(r"\bradius\s*:\s*([0-9]+(?:\.[0-9]+)?)\b")
    pixel_re = re.compile(r"\bfont\.pixelSize\s*:\s*([0-9]+(?:\.[0-9]+)?)\b")
    home_re = re.compile(r"/home/[a-zA-Z0-9._-]+")
    bash_re = re.compile(r"""["']bash["']|\bbash\s+-c\b""")

    for path in iter_qml_files():
        rel = str(path.relative_to(ROOT))
        raw = path.read_text()
        clean = strip_comments(raw)
        lines = raw.splitlines()

        if "\t" in raw:
            errors.append(f"{rel}: contains tab characters (use 2-space indent)")

        if "root:/" in clean:
            errors.append(f"{rel}: legacy 'root:/' import forbidden")

        if home_re.search(raw):
            errors.append(f"{rel}: contains machine-specific /home/<user> path")

        if bash_re.search(clean):
            errors.append(f"{rel}: use POSIX sh instead of bash")

        for lineno, line in enumerate(lines, 1):
            for ch in line:
                cp = ord(ch)
                if 0xE000 <= cp <= 0xF8FF or 0xF0000 <= cp <= 0x10FFFF:
                    errors.append(
                        f"{rel}:{lineno}: raw private-use glyph U+{cp:04X}; "
                        "use String.fromCodePoint(...) or ligature"
                    )
                    break

            code_part = line.split("//", 1)[0]
            if rel != "theme/Colors.qml" and hex_re.search(code_part):
                errors.append(f"{rel}:{lineno}: hard-coded color; use theme/Colors.qml")

            m_rad = radius_re.search(code_part)
            if m_rad and float(m_rad.group(1)) != 0.0:
                errors.append(
                    f"{rel}:{lineno}: literal radius {m_rad.group(1)}; "
                    "use Settings.rounding.{lg,md,sm,xs}"
                )

            if rel != "theme/Typography.qml":
                m_px = pixel_re.search(code_part)
                if m_px:
                    ctx_start = max(0, lineno - 6)
                    ctx_end = min(len(lines), lineno + 3)
                    ctx = "\n".join(lines[ctx_start:ctx_end])
                    if "Typography.icons" not in ctx and "scale-exempt" not in ctx:
                        errors.append(
                            f"{rel}:{lineno}: literal font.pixelSize {m_px.group(1)}; "
                            "use Typography scale or mark scale-exempt"
                        )

        if re.search(r"\bfont\s*:\s*Typography\.\w+", clean):
            # Check same-line or block-local font.* override
            for m in re.finditer(r"\{[^{}]*\bfont\s*:\s*Typography\.\w+[^{}]*\}", clean):
                block = m.group(0)
                if re.search(r"\bfont\.\w+\s*:", block):
                    errors.append(
                        f"{rel}: grouped 'font: Typography.*' paired with 'font.*' override"
                    )

        if "Pipewire.defaultAudioSink" in clean and "PwObjectTracker" not in clean:
            errors.append(f"{rel}: Pipewire.defaultAudioSink requires PwObjectTracker")


def check_settings(errors: list[str]) -> None:
    settings_file = ROOT / "services/Settings.qml"
    clean = strip_comments(settings_file.read_text())
    adapter_idx = clean.find("JsonAdapter")
    if adapter_idx == -1:
        errors.append("services/Settings.qml: missing JsonAdapter")
        return
    adapter_body = clean[adapter_idx:]
    if re.search(r"\bQtObject\s*\{\s*[^}]*\blg\s*:", adapter_body, flags=re.DOTALL):
        errors.append("services/Settings.qml: derived 'rounding' QtObject must stay outside JsonAdapter")

    # Settings tabs must import "../.." and never import sibling tabs
    for tab in sorted((ROOT / "components/settings").glob("*Tab.qml")):
        rel = str(tab.relative_to(ROOT))
        t_clean = strip_comments(tab.read_text())
        if 'import "../.."' not in t_clean:
            errors.append(f"{rel}: settings tab must import \"../..\"")
        if re.search(r'import\s+"\."', t_clean):
            errors.append(f"{rel}: settings tab must not import sibling directory '.'")

    # SettingsMenu tabsModel count must match instantiated *Tab count
    menu = ROOT / "components/settings/SettingsMenu.qml"
    m_clean = strip_comments(menu.read_text())
    m_tabs = re.search(r"tabsModel\s*:\s*\[(.*?)\]", m_clean, flags=re.DOTALL)
    if not m_tabs:
        errors.append("components/settings/SettingsMenu.qml: missing tabsModel")
    else:
        model_count = len(re.findall(r"\{[^{}]*\bname\s*:", m_tabs.group(1)))
        inst_tabs = re.findall(r"\b([A-Z]\w*Tab)\s*\{", m_clean)
        if model_count != len(inst_tabs):
            errors.append(
                f"components/settings/SettingsMenu.qml: tabsModel has {model_count} "
                f"entries but {len(inst_tabs)} *Tab instances ({inst_tabs})"
            )


def check_qmllint(errors: list[str]) -> None:
    qmllint = shutil.which("qmllint") or "/usr/lib/qt6/bin/qmllint"
    if not pathlib.Path(qmllint).exists():
        return
    qml_files = [str(f) for f in iter_qml_files()]
    res = subprocess.run(
        [qmllint, "-I", str(ROOT), *qml_files],
        capture_output=True,
        text=True,
    )
    if res.returncode != 0:
        out = (res.stderr or res.stdout).strip().splitlines()[:20]
        errors.append("qmllint failed:\n" + "\n".join(out))


def main() -> int:
    errors: list[str] = []
    check_qmldir(errors)
    check_qml_files(errors)
    check_settings(errors)
    check_qmllint(errors)

    if errors:
        for err in errors:
            print(f"FAIL: {err}", file=sys.stderr)
        print(f"\n{len(errors)} check(s) failed.", file=sys.stderr)
        return 1

    print(f"OK: {len(iter_qml_files())} QML files and qmldir passed all checks.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
