#!/usr/bin/env bash
# Read-only reporter over ~/.claude/sync_state.json + sync_resources.json.
# I call this when the user asks about our sync status. Output is plain text
# (with light ANSI) for me to relay/format.
#
# Modes:
#   now           default — score + trend + last event (1-3 lines)
#   session       events since session_started_at, with summary
#   task          last event only (or last loop+coaching pair)
#   history       full table of events with filters
#   recommend     analyze loops → study topics + vocab hints + tech gaps
#
# Filters (only affect history/recommend):
#   --domain ui|sql|math|debug|refactor|data|perf|general
#   --last N        limit to last N events
#   --since YYYY-MM-DD
#   --pattern X
#
# Examples:
#   sync_report.sh                            # quick status
#   sync_report.sh session                    # this session's activity
#   sync_report.sh history --domain ui        # only UI loops
#   sync_report.sh recommend                  # full recommendation set

set -e

STATE="$HOME/.claude/sync_state.json"
RES="$HOME/.claude/sync_resources.json"

# Defaults
MODE="now"
FILTER_DOMAIN=""
FILTER_PATTERN=""
FILTER_LAST=""
FILTER_SINCE=""

# Parse args
if [ $# -gt 0 ] && [[ ! "$1" =~ ^-- ]]; then
  MODE="$1"; shift
fi
while [ $# -gt 0 ]; do
  case "$1" in
    --domain)  FILTER_DOMAIN="$2";  shift 2 ;;
    --pattern) FILTER_PATTERN="$2"; shift 2 ;;
    --last)    FILTER_LAST="$2";    shift 2 ;;
    --since)   FILTER_SINCE="$2";   shift 2 ;;
    *) echo "Unknown flag: $1" >&2; exit 1 ;;
  esac
done

if [ ! -f "$STATE" ]; then
  echo "No sync state yet. Score: 100% 🟢 (fresh)"
  exit 0
fi

# Helper: filter expression for jq
build_filter() {
  local f='.'
  if [ -n "$FILTER_DOMAIN" ];  then f="$f | map(select(.domain == \"$FILTER_DOMAIN\"))"; fi
  if [ -n "$FILTER_PATTERN" ]; then f="$f | map(select(.pattern == \"$FILTER_PATTERN\"))"; fi
  if [ -n "$FILTER_SINCE" ];   then f="$f | map(select(.at >= \"$FILTER_SINCE\"))"; fi
  if [ -n "$FILTER_LAST" ];    then f="$f | .[-$FILTER_LAST:]"; fi
  echo "$f"
}

emoji_for() {
  local s=$1
  if   [ "$s" -ge 85 ]; then echo "🟢"
  elif [ "$s" -ge 75 ]; then echo "🟡"
  elif [ "$s" -ge 60 ]; then echo "🟠"
  elif [ "$s" -ge 40 ]; then echo "🔴"
  else                       echo "⚫"
  fi
}

case "$MODE" in

  now)
    score=$(jq -r '.score' "$STATE")
    trend=$(jq -r '.trend' "$STATE")
    last=$(jq -r '.last_event' "$STATE")
    loops=$(jq -r '.session_loops' "$STATE")
    cleans=$(jq -r '.session_clean_closes' "$STATE")
    em=$(emoji_for "$score")
    echo "🔗 Sync ahora: ${score}% ${em} ${trend}"
    echo "   Último evento: ${last}"
    echo "   Sesión: ${loops} loops · ${cleans} cierres limpios"
    ;;

  session)
    started=$(jq -r '.session_started_at // "—"' "$STATE")
    echo "🔗 Sesión iniciada: ${started}"
    echo ""
    jq -r '.history | map(select(.at >= (.["session_started_at"] // "1970-01-01")))' "$STATE" >/dev/null 2>&1 || true
    # Simplified: take last 20 events as session window
    jq -r '
      .history[-20:][] |
      "  \(.at[11:19])  \(.event | tonumber? // .event)\t\(.delta | tostring | (if startswith("-") then . else "+" + . end))\t" +
      "score=\(.score)\t" +
      (if .domain != "" then "[\(.domain)] " else "" end) +
      "\(.reason // "")"
    ' "$STATE"
    echo ""
    # Summary
    n_loops=$(jq -r '.history[-20:] | map(select(.event | startswith("loop"))) | length' "$STATE")
    n_clean=$(jq -r '.history[-20:] | map(select(.event == "clean")) | length' "$STATE")
    n_coach=$(jq -r '.history[-20:] | map(select(.event == "coaching")) | length' "$STATE")
    n_bug=$(jq -r '.history[-20:] | map(select(.event == "bug")) | length' "$STATE")
    echo "   Resumen sesión: ${n_loops} loops · ${n_clean} clean · ${n_coach} coaching · ${n_bug} bugs"
    ;;

  task)
    # Last entry, with context if it was a coaching after loop
    last_event=$(jq -r '.history[-1].event' "$STATE")
    if [ "$last_event" = "coaching" ]; then
      jq -r '.history[-2:] | .[] |
        "[\(.at[11:19])] \(.event)\t\(.delta | tostring)\tscore→\(.score)\n  reason: \(.reason // "—")\n  domain: \(.domain // "—")\tpattern: \(.pattern // "—")"
      ' "$STATE"
    else
      jq -r '.history[-1] |
        "[\(.at[11:19])] \(.event)\t\(.delta | tostring)\tscore→\(.score)\n  reason: \(.reason // "—")\n  domain: \(.domain // "—")\tpattern: \(.pattern // "—")"
      ' "$STATE"
    fi
    ;;

  history)
    FILTER=$(build_filter)
    echo "Histórico (filtros: domain=${FILTER_DOMAIN:-*}, pattern=${FILTER_PATTERN:-*}, last=${FILTER_LAST:-all})"
    echo ""
    printf "  %-19s  %-9s  %5s  %5s  %-10s  %-15s  %s\n" "fecha" "event" "Δ" "score" "domain" "pattern" "reason"
    printf "  %s\n" "──────────────────────────────────────────────────────────────────────────────────"
    jq -r ".history | $FILTER | .[] |
      \"  \(.at[0:19] | gsub(\"T\"; \" \"))  \(.event | (. + (\"             \" | .[length:13])))  \(.delta | tostring | . + \"        \" | .[0:5])  \(.score | tostring | . + \"     \" | .[0:5])  \(.domain // \"-\" | . + \"          \" | .[0:10])  \(.pattern // \"-\" | . + \"               \" | .[0:15])  \(.reason // \"\")\"
    " "$STATE"
    ;;

  recommend)
    echo "🔗 Análisis y recomendaciones"
    echo ""
    score=$(jq -r '.score' "$STATE")
    trend=$(jq -r '.trend' "$STATE")
    em=$(emoji_for "$score")
    echo "Estado: ${score}% ${em} ${trend}"
    echo ""

    # Loops por dominio (todo el history)
    echo "━━ Dominios con más fricción ━━"
    jq -r '
      .history
      | map(select((.event // "") | startswith("loop")))
      | group_by(.domain // "general")
      | map({domain: .[0].domain, count: length, total_delta: (map(.delta) | add)})
      | sort_by(-.count)
      | .[]
      | "  · \(.domain // "general"):\t\(.count) loops, Δ \(.total_delta)"
    ' "$STATE" 2>/dev/null || echo "  (sin loops registrados)"
    echo ""

    # Patrones de ambigüedad más comunes
    echo "━━ Patrones de ambigüedad recurrentes ━━"
    jq -r '
      [.history[] | select(((.event // "") | startswith("loop")) and ((.pattern // "") != ""))]
      | group_by(.pattern)
      | map({pattern: .[0].pattern, count: length})
      | sort_by(-.count)
      | if length == 0 then "  (sin patrones clasificados)" else (.[] | "  · \(.pattern):\t\(.count) veces") end
    ' "$STATE" 2>/dev/null
    echo ""

    # Vocabulario vago repetido
    echo "━━ Vocabulario vago observado ━━"
    jq -r '
      [.history[] | select(.vocab) | .vocab[]?]
      | group_by(.)
      | map({word: .[0], count: length})
      | map(select(.count >= 1))
      | sort_by(-.count)
      | .[]
      | "  · \"\(.word)\":\t\(.count) veces — sugiere ancla concreta antes de usarlo"
    ' "$STATE" 2>/dev/null
    echo ""

    # Tech gaps → resources
    echo "━━ Recursos de estudio sugeridos ━━"
    tech_keys=$(jq -r '[.history[] | .tech[]?] | unique | .[]' "$STATE" 2>/dev/null)
    if [ -z "$tech_keys" ]; then
      echo "  (sin tech_gaps detectados)"
    else
      while IFS= read -r key; do
        [ -z "$key" ] && continue
        title=$(jq -r --arg k "$key" '.resources[$k].title // empty' "$RES")
        url=$(jq -r --arg k "$key" '.resources[$k].url // empty' "$RES")
        if [ -n "$title" ]; then
          echo "  · [${key}]"
          echo "    ${title}"
          [ -n "$url" ] && echo "    📚 ${url}"
          # Key concepts
          jq -r --arg k "$key" '.resources[$k].key_concepts[]? | "      - " + .' "$RES" 2>/dev/null
          echo ""
        else
          echo "  · [${key}] (sin recurso curado todavía — agregar a sync_resources.json)"
        fi
      done <<< "$tech_keys"
    fi
    ;;

  *)
    echo "Unknown mode: $MODE" >&2
    echo "Modes: now | session | task | history | recommend" >&2
    exit 1
    ;;
esac
