#!/usr/bin/env bash
# Gemini connectivity health check for AI coding agents.
#
# Tests, in order:
#   1) Direct connection to the Gemini OpenAI-compatible endpoint (expected to
#      time out/blocked in mainland China without a proxy).
#   2) Connection through HTTPS_PROXY (expected: HTTP 401/404 without a key is
#      already proof that network + TLS + proxy work).
#   3) If GEMINI_API_KEY/GOOGLE_API_KEY is set, a real minimal chat completion.
#
# Usage:
#   ./check-gemini.sh                 # auto: uses HTTPS_PROXY from env if present
#   HTTPS_PROXY=http://127.0.0.1:7890 ./check-gemini.sh
set -uo pipefail

BASE="https://generativelanguage.googleapis.com/v1beta/openai"
TIMEOUT=15
KEY="${GEMINI_API_KEY:-${GOOGLE_API_KEY:-}}"

green() { printf '\033[32m%s\033[0m\n' "$*"; }
red()   { printf '\033[31m%s\033[0m\n' "$*"; }
yellow(){ printf '\033[33m%s\033[0m\n' "$*"; }
info()  { printf '\033[36m• %s\033[0m\n' "$*"; }

code_of(){
  # $1 = extra curl args (as string), echoes HTTP status or "000"
  local args="$1"
  # shellcheck disable=SC2086
  curl -sS -o /dev/null -m "$TIMEOUT" -w '%{http_code}' $args "$BASE/models" 2>/dev/null || echo "000"
}

info "Endpoint: $BASE/models"
info "Proxy in env: ${HTTPS_PROXY:-<none>}"

echo
info "1) Direct connection (proxy disabled) ..."
DIRECT="$(code_of '--noproxy *')"
case "$DIRECT" in
  000) yellow "   direct failed/blocked (expected in mainland China without proxy)" ;;
  200|401|403|404) green "   direct reachable (HTTP $DIRECT)" ;;
  429) yellow "   direct reachable but rate-limited (429)" ;;
  *) yellow "   direct returned HTTP $DIRECT" ;;
esac

echo
if [ -z "${HTTPS_PROXY:-}${https_proxy:-}" ]; then
  yellow "2) No HTTPS_PROXY in environment — skipping proxied test."
  yellow "   Retry with: HTTPS_PROXY=http://127.0.0.1:<port> $0"
else
  info "2) Connection through proxy ($HTTPS_PROXY) ..."
  PROXIED="$(code_of '')"
  case "$PROXIED" in
    200|401|403|404)
      green "   proxy path works (HTTP $PROXIED — 401/404 without key is NORMAL: network OK)" ;;
    429)
      yellow "   proxy works but Google returned 429 (quota/rate limit, not a network issue)" ;;
    000)
      red   "   proxy path FAILED — check proxy port, that the proxy app is running, and try a browser via the same proxy" ;;
    *)
      yellow "   unexpected HTTP $PROXIED through proxy" ;;
  esac
fi

echo
if [ -n "$KEY" ]; then
  info "3) Authenticated minimal chat completion (stream off) ..."
  RESP="$(curl -sS -m 60 -w '\n%{http_code}' "$BASE/chat/completions" \
      -H "Authorization: Bearer $KEY" -H 'Content-Type: application/json' \
      -d '{"model":"gemini-2.5-flash","messages":[{"role":"user","content":"reply with: OK"}],"max_tokens":16,"stream":false}' 2>/dev/null || echo)"
  HTTP_CODE="$(printf '%s' "$RESP" | tail -n1)"
  if [ "$HTTP_CODE" = "200" ]; then
    green "   authenticated call succeeded (HTTP 200) 🎉"
  else
    red   "   authenticated call failed (HTTP ${HTTP_CODE:-000})"
    printf '%s\n' "$RESP" | head -c 600; echo
  fi
else
  yellow "3) No GEMINI_API_KEY/GOOGLE_API_KEY in env — skipping authenticated call."
fi

echo
info "NO_PROXY sanity: ${NO_PROXY:-<empty>}"
case ",${NO_PROXY:-}," in
  *,::1,*|*,\[::1\],*) red "   DANGER: NO_PROXY contains a bare ::1 — this crashes Python httpx gateways. Remove it (keep localhost,127.0.0.1)." ;;
  *) green "   no bare ::1 in NO_PROXY" ;;
esac
