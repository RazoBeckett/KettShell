# Project instructions

## Before editing

- Read `CODING-STANDARDS.md` for project-specific design conventions.
- Run `python3 tests/check_repo.py` after edits to verify `qmldir`, tokens, imports, and QML hygiene.

## Implementation

- Apply YAGNI, SOLID (when it reduces coupling), and DRY (at 3+ copies).
- Prefer Quickshell-native APIs; use `Process`/`execDetached` with POSIX `sh` only when no native service exists.
- Keep comments rare and focused on non-obvious platform constraints or rationale.
- Never include user-specific paths, hostnames, or device names in code or commits.
- If a project rule conflicts with the request, stop and ask the maintainer before editing.
