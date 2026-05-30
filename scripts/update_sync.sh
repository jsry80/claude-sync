#!/usr/bin/env bash
# Updates ~/.claude/sync_state.json after closing a task. Called by Claude
# (me) via Bash inside my turn — not for interactive user use.
#
# Usage (backward compatible):
#   update_sync.sh <event> "<reason>" [--domain X] [--pattern Y] [--vocab a,b] [--tech css-grid-fr,decimal-precision]
#
# Events:
#   clean     +5   task closed cleanly, zero back-and-forth
#   coaching  +3   closed with full coaching block (table + ideal prompt + template)
#   loop1     -5   1 minor clarification
#   loop2    -10   2 corrections
#   loop3    -15   3+ corrections, real friction
#   bug       -8   committed a known bug from memory (e.g. {# ... #} multiline)
#   reset    100   new session / "fresh start"
#
# Metadata flags (used for sync_report.sh recommendations):
#   --domain    ui | sql | math | debug | refactor | data | perf | general
#   --pattern   no_reference | no_scope | no_metric | no_repro | no_invariant | no_unit | assumed_language | other
#   --vocab     comma-separated list of vague words the user used ("centrar","optimizar")
#   --tech      comma-separated list of tech-gap keys (must match sync_resources.json)
#
# Score clamped [0, 100]. Honest, heuristic, recoverable.

set -e

EVENT=""
REASON=""
DOMAIN=""
PATTERN=""
VOCAB=""
TECH=""

# Parse args: first positional is EVENT, second is REASON, rest are flags
while [ $# -gt 0 ]; do
  case "$1" in
    --domain)  DOMAIN="$2";  shift 2 ;;
    --pattern) PATTERN="$2"; shift 2 ;;
    --vocab)   VOCAB="$2";   shift 2 ;;
    --tech)    TECH="$2";    shift 2 ;;
    --*)       echo "Unknown flag: $1" >&2; exit 1 ;;
    *)
      if [ -z "$EVENT" ]; then EVENT="$1"
      elif [ -z "$REASON" ]; then REASON="$1"
      else echo "Too many positional args: $1" >&2; exit 1
      fi
      shift
      ;;
  esac
done

STATE_FILE="$HOME/.claude/sync_state.json"

if [ -z "$EVENT" ]; then
  echo "Usage: update_sync.sh <event> [reason] [--domain X] [--pattern Y] [--vocab a,b] [--tech t1,t2]" >&2
  exit 1
fi

# Init if missing
if [ ! -f "$STATE_FILE" ]; then
  cat > "$STATE_FILE" <<JSON
{"score": 100, "trend": "─", "last_event": "init", "session_loops": 0, "session_clean_closes": 0, "session_started_at": "", "updated_at": "", "history": []}
JSON
fi

# Delta + trend per event
case "$EVENT" in
  loop1)    DELTA=-5;  TREND="↘" ;;
  loop2)    DELTA=-10; TREND="↘" ;;
  loop3)    DELTA=-15; TREND="↘" ;;
  bug)      DELTA=-8;  TREND="↘" ;;
  coaching) DELTA=3;   TREND="↗" ;;
  clean)    DELTA=5;   TREND="↗" ;;
  reset)    DELTA=0;   TREND="─" ;;
  *) echo "Unknown event: $EVENT" >&2; exit 1 ;;
esac

# Build vocab + tech as JSON arrays (empty if not provided)
build_array() {
  local csv="$1"
  if [ -z "$csv" ]; then echo "[]"; return; fi
  printf '%s' "$csv" | jq -R 'split(",") | map(. | gsub("^\\s+|\\s+$"; ""))'
}

VOCAB_JSON=$(build_array "$VOCAB")
TECH_JSON=$(build_array "$TECH")

NOW=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# Atomic update via jq
jq --argjson delta "$DELTA" \
   --arg event "$EVENT" \
   --arg trend "$TREND" \
   --arg reason "$REASON" \
   --arg domain "$DOMAIN" \
   --arg pattern "$PATTERN" \
   --argjson vocab "$VOCAB_JSON" \
   --argjson tech "$TECH_JSON" \
   --arg now "$NOW" '
  ( if $event == "reset" then 100 else (.score + $delta) end ) as $raw |
  ( if $raw > 100 then 100 elif $raw < 0 then 0 else $raw end ) as $new |
  .score = $new |
  .trend = $trend |
  .last_event = ($event + (if $reason != "" then ": " + $reason else "" end)) |
  .updated_at = $now |
  ( if .session_started_at == "" or $event == "reset" then .session_started_at = $now else . end ) |
  .session_loops = (if $event == "reset" then 0
                    elif ($event | startswith("loop")) then (.session_loops + 1)
                    else .session_loops end) |
  .session_clean_closes = (if $event == "reset" then 0
                           elif $event == "clean" then (.session_clean_closes + 1)
                           else .session_clean_closes end) |
  .history = (
    (if $event == "reset" then [] else .history end)
    + [{
        score: $new,
        delta: $delta,
        event: $event,
        reason: $reason,
        domain: $domain,
        pattern: $pattern,
        vocab: $vocab,
        tech: $tech,
        at: $now
      }]
    | .[-100:]
  )
' "$STATE_FILE" > "$STATE_FILE.tmp" && mv "$STATE_FILE.tmp" "$STATE_FILE"

# Compact echo for log
jq -c '{score, trend, last_event}' "$STATE_FILE"
