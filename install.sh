#!/usr/bin/env bash
# Install the use-gemini skill into a local Agent Skills directory.
#
# Usage:
#   ./install.sh                       # auto-detect: ~/.agents/skills then ~/.claude/skills
#   ./install.sh ~/.claude/skills      # explicit target skills dir
set -euo pipefail

SRC="$(cd "$(dirname "$0")/skills/use-gemini" && pwd)"
TARGET_DIR="${1:-}"

if [ -z "$TARGET_DIR" ]; then
  if [ -d "$HOME/.agents/skills" ]; then
    TARGET_DIR="$HOME/.agents/skills"
  elif [ -d "$HOME/.claude/skills" ]; then
    TARGET_DIR="$HOME/.claude/skills"
  else
    echo "No skills directory found. Select one:"
    echo "  1) $HOME/.agents/skills   (Codex / DSH / generic agents)"
    echo "  2) $HOME/.claude/skills   (Claude Code)"
    read -r -p "Enter 1 or 2 [1]: " pick
    case "${pick:-1}" in
      2) TARGET_DIR="$HOME/.claude/skills" ;;
      *) TARGET_DIR="$HOME/.agents/skills" ;;
    esac
  fi
fi

mkdir -p "$TARGET_DIR"
DEST="$TARGET_DIR/use-gemini"

if [ -e "$DEST" ]; then
  bak="$DEST.bak-$(date +%Y%m%d-%H%M%S)"
  echo "Existing skill found -> backing up to $bak"
  mv "$DEST" "$bak"
fi

cp -R "$SRC" "$DEST"
chmod +x "$DEST/scripts/"*.sh "$DEST/scripts/"*.py 2>/dev/null || true
echo "Installed: $DEST"
echo "Restart your agent so it rescans the skills directory."
