#!/usr/bin/env bash
# Permanently add HTTP(S)_PROXY to your shell rc on macOS/Linux for AI coding agents.
# Usage:
#   ./setup-proxy-unix.sh http://127.0.0.1:7890
#   ./setup-proxy-unix.sh --clear
#
# Safe: idempotent managed block, no bare ::1 in NO_PROXY (breaks Python httpx).
set -euo pipefail

MARK_BEGIN="# >>> use-gemini proxy >>>"
MARK_END="# <<< use-gemini proxy <<<"

rc_file() {
  case "${SHELL:-}" in
    */zsh) echo "$HOME/.zshrc" ;;
    *)     echo "$HOME/.bashrc" ;;
  esac
}

RC="$(rc_file)"
[ -f "$RC" ] || touch "$RC"

clear_block() {
  tmp="$(mktemp)"
  sed "/$MARK_BEGIN/,/$MARK_END/d" "$RC" > "$tmp" && cat "$tmp" > "$RC"
  rm -f "$tmp"
  echo "Removed managed proxy block from $RC"
}

if [ "${1:-}" = "--clear" ]; then
  clear_block
  echo "Open a new shell to apply."
  exit 0
fi

PROXY="${1:-http://127.0.0.1:7890}"
case "$PROXY" in
  http://*|https://*) ;;
  *) echo "Proxy must start with http:// or https:// (got: $PROXY)" >&2; exit 2 ;;
esac

# Loopback via hostnames only -- never a bare ::1 (httpx Invalid port ':1]').
NO_PROXY_VALUE="localhost,127.0.0.1,volceapi.com,aliyuncs.com,myqcloud.com,tencentcloudapi.com,deepseek.com"

clear_block
cat >> "$RC" <<EOF
$MARK_BEGIN
export HTTP_PROXY="$PROXY"
export HTTPS_PROXY="$PROXY"
export http_proxy="$PROXY"
export https_proxy="$PROXY"
export NO_PROXY="$NO_PROXY_VALUE"
export no_proxy="$NO_PROXY_VALUE"
$MARK_END
EOF

echo "Wrote managed proxy block to $RC"
echo "  HTTPS_PROXY=$PROXY"
echo "  NO_PROXY=$NO_PROXY_VALUE"
echo "Open a new shell (or: source \"$RC\") and restart your agent."
