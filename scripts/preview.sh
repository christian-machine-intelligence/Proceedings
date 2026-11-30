#!/usr/bin/env bash
# Local preview: build the site without LaTeX and serve it at http://localhost:8787.
# Set DOVES_FONT_DIR to a folder with the licensed Doves Type files to see the real faces;
# the default is the ICMI design kit on a board member's machine, if it is there.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
KIT_FONTS="$HOME/.claude/skills/icmi-design/fonts"
if [ -z "${DOVES_FONT_DIR:-}" ] && [ -d "$KIT_FONTS" ]; then export DOVES_FONT_DIR="$KIT_FONTS"; fi
SKIP_PDF=1 bash "$SCRIPT_DIR/build-site.sh"
[ "${1:-}" = "--build-only" ] && exit 0
cd "$REPO_DIR/_site" && exec python3 -m http.server "${PORT:-8787}"
