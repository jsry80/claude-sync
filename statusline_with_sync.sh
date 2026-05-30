#!/usr/bin/env bash
# Wrapper sobre el statusline.js original (proyecto open source
# pradeeppeddineni/claude-statusline). Llama al statusline original, y le
# concatena al final el widget "Sync: X% emoji (motivo)" leído de
# ~/.claude/sync_state.json.
#
# Diseño: NO modifica el statusline.js. Si se actualiza upstream, este
# wrapper sigue funcionando sin tocar.
#
# Si el JSON no existe o jq no está instalado, degrada silencioso al
# statusline original sin Sync.

ORIGINAL="$HOME/.claude/statusline/statusline.js"
STATE="$HOME/.claude/sync_state.json"

# Capturamos stdin una sola vez (Claude Code lo manda con info de sesión)
input=$(cat)

# 1) Statusline original
original_out=$(echo "$input" | node "$ORIGINAL" 2>/dev/null || true)

# 2) Calculamos el sufijo Sync (si tenemos jq + el archivo)
sync_suffix=""
if command -v jq >/dev/null 2>&1 && [ -f "$STATE" ]; then
  score=$(jq -r '.score // 100' "$STATE" 2>/dev/null || echo 100)
  trend=$(jq -r '.trend // "─"' "$STATE" 2>/dev/null || echo "─")
  reason=$(jq -r '.last_event // ""' "$STATE" 2>/dev/null | cut -c1-50)

  # Emoji según rango (10 niveles para que sea sensible)
  if   [ "$score" -ge 95 ]; then emoji="🟢"
  elif [ "$score" -ge 85 ]; then emoji="🟢"
  elif [ "$score" -ge 75 ]; then emoji="🟡"
  elif [ "$score" -ge 60 ]; then emoji="🟠"
  elif [ "$score" -ge 40 ]; then emoji="🔴"
  else                           emoji="⚫"
  fi

  # Colores ANSI (Catppuccin-ish para matchear el statusline original)
  if   [ "$score" -ge 85 ]; then color_score="\033[38;2;166;227;161m"   # verde
  elif [ "$score" -ge 75 ]; then color_score="\033[38;2;249;226;175m"   # amarillo
  elif [ "$score" -ge 60 ]; then color_score="\033[38;2;250;179;135m"   # naranja
  else                           color_score="\033[38;2;243;139;168m"   # rojo
  fi
  color_label="\033[38;2;205;214;244m"  # texto base
  color_dim="\033[38;2;127;132;156m"     # gris
  reset="\033[0m"
  sep_color="\033[38;2;69;71;90m"        # mismo separador del statusline original
  sep="${sep_color}│${reset}"

  if [ -n "$reason" ] && [ "$reason" != "init" ]; then
    sync_suffix=" ${sep} ${color_label}🔗 Sync:${reset} ${color_score}${score}%${reset} ${emoji} ${color_dim}${trend} ${reason}${reset}"
  else
    sync_suffix=" ${sep} ${color_label}🔗 Sync:${reset} ${color_score}${score}%${reset} ${emoji}"
  fi
fi

# 3) Emitimos statusline original + sufijo Sync
# Usamos printf para que los códigos ANSI del sufijo se interpreten
printf "%s%b\n" "$original_out" "$sync_suffix"
