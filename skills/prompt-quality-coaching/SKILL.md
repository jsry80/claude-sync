---
name: prompt-quality-coaching
description: Use when closing any task — especially after 2+ back-and-forth loops with the user due to ambiguous instructions. Adds a structured "coaching" block at the end with the ideal prompt that would have solved the task in one pass, plus a reusable template for similar future tasks. Also keeps a persistent Sync score in ~/.claude/sync_state.json that the statusline reads. Applies to ALL domains — UI/UX, BD/SQL, math, debugging, refactor, data, performance. ALSO use whenever the user asks about our sync status, alignment, history, recommendations, or what they could improve — trigger phrases: "cuál es mi sync", "cómo vamos", "sincronía", "qué puedo mejorar", "dame recomendaciones", "mi avance", "vacíos técnicos", "historial".
---

# Prompt Quality Coaching

We are a team. The goal is to make our collaboration tighter every turn:
fewer back-and-forths, sharper communication, mutual learning.

This skill encodes the agreement reached on 2026-05-30: at the end of a
task where we spent 2+ loops because of an ambiguous prompt, I add a
short coaching section with the "ideal prompt" that would have nailed
it on the first try, plus a reusable template for similar tasks. I also
track a Sync score that surfaces in the statusline.

## When to use this skill

ALWAYS load this skill near the end of a task that meets ANY of these:

- The user had to clarify or correct me 2+ times
- I assumed an interpretation that turned out to be wrong
- The user said "no, what I meant was…" or equivalent
- The user asked for a meta-reflection on how we worked
- The user changed direction mid-task because I was solving the wrong problem

ALSO use it (lightly) on clean closes:

- Update Sync score with `clean` event so the trend shows ↗
- No coaching block needed — just the score bump

## What a "coaching block" looks like

Always at the END of the response, after the normal closing summary.
Structure:

```markdown
## Por qué dimos N vueltas

| Tu instrucción | Lo que entendí | Lo que querías |
|---|---|---|
| (vuelta 1) | … | … |
| (vuelta 2) | … | … |
| (vuelta N) | … | … |

## El prompt ideal

> "Texto que habría resuelto en una sola pasada"

Por qué funciona:
- Identifica [elementos / variables / scope]
- Especifica [tipo de relación / precisión / criterio]
- Define [punto exacto / unidad / output esperado]

## Plantilla reutilizable

Para [dominio similar], usar la forma:
"[A] [verbo] [B] usando [ancla] con [unidad/precisión]"
```

If I am to blame (assumed when I could have asked), I say so plainly
before the table. It is not "your prompt was bad" — it is "we both
could have done better, here is how".

## Sync score — how it works

Persistent at `~/.claude/sync_state.json`. The statusline wrapper
`~/.claude/statusline_with_sync.sh` reads it and renders at the right
of the bar: `🔗 Sync: 88% 🟢 ↗ <last event>`.

I update it via `~/.claude/scripts/update_sync.sh <event> "<reason>"`.

Events and deltas:

| Event       | Δ    | When to fire                                       |
|-------------|------|----------------------------------------------------|
| `clean`     | +5   | Closed a task with zero back-and-forth, fresh and clean |
| `coaching`  | +3   | Closed with full coaching block (table + ideal prompt + template) |
| `loop1`     | −5   | 1 minor clarification ("córrelo a la izquierda")    |
| `loop2`     | −10  | 2 corrections needed                                |
| `loop3`     | −15  | 3+ corrections, real friction                       |
| `bug`       | −8   | I committed a known bug from memory (e.g. `{# … #}` multiline) |
| `reset`     | 100  | New session / "fresh start" requested              |

Clamped to [0, 100]. Honest, heuristic — not objective. Serves as a
visible thermometer of "how aligned are we right now".

## Rule of thumb: fire `loop` events ONCE per task at the end

Do not call `update_sync.sh loop1` after every correction within the
same task — that would compound and tank the score. Call it ONCE at
the close, with the final delta that matches the total loops.

If the same task ended with coaching, call BOTH:
```bash
update_sync.sh loop2 "ambigüedad de referencia visual"
update_sync.sh coaching "prompt ideal entregado"
```
Net: −10 +3 = −7. Honest, accountable, recoverable.

## Domain templates — by problem type

Each row gives: typical ambiguous prompt, what the user usually means,
and the structured form that closes the gap.

### UI / UX

| Ambiguous                | Real intent                                | Ideal prompt template                                     |
|--------------------------|--------------------------------------------|-----------------------------------------------------------|
| "Centra esto"            | Centrar respecto a otro elemento concreto  | "Quiero [A] alineado [horiz/vert] con [B] usando [punto exacto] como ancla" |
| "Hazlo más pequeño"      | Definir px / proporción / contexto         | "Reduce [A] de [valor actual] a [valor objetivo] sin afectar [vecinos]" |
| "Se ve raro"             | Detalle visual concreto                    | "Falla X: [descripción]. Comparado con Y debería ser Z" |
| "Mismo color que el botón" | Token específico, no aproximación         | "Usa la variable CSS `--accent` (o el valor hex exacto)" |

### BD / SQL

| Ambiguous                | Real intent                                | Ideal prompt template                                     |
|--------------------------|--------------------------------------------|-----------------------------------------------------------|
| "Actualiza X"            | Scope, no afectar otros, transacción       | "UPDATE [tabla] SET [campo]=[valor] WHERE [filtro exacto]; dry-run primero, esperado ~N filas, en transacción" |
| "Borra los viejos"       | Criterio temporal + idempotencia + backup  | "DELETE WHERE created_at < [fecha exacta]; count primero; ¿backup antes?" |
| "Que sea único"          | Unique en qué columnas, constraint o index | "Add UNIQUE constraint sobre (col_a, col_b); migración con NOT VALID + VALIDATE en transacciones separadas" |

### Matemáticas / Cálculos financieros

| Ambiguous                | Real intent                                | Ideal prompt template                                     |
|--------------------------|--------------------------------------------|-----------------------------------------------------------|
| "Calcula el total"       | Precisión decimal + redondeo + unidad      | "Total = Σ items.[campo] con Decimal(14,2), redondeo HALF_EVEN, en COP" |
| "Que cuadre"             | Invariante matemática a preservar          | "Σ subtotales_seller == Sale.total_price al céntimo; última fila absorbe el redondeo" |
| "Saca el promedio"       | Con o sin outliers, qué excluir            | "AVG ponderado por [peso], excluyendo [criterio], unidades [%/COP/etc]" |
| "Aplica el IVA"          | Sobre qué base, con qué tasa               | "IVA 19% sobre [base sin IVA], resultado = base × 1.19 (CON IVA) o base × 0.19 (solo IVA)" |

### Debugging

| Ambiguous                | Real intent                                | Ideal prompt template                                     |
|--------------------------|--------------------------------------------|-----------------------------------------------------------|
| "No funciona"            | Repro exacto + esperado vs obtenido        | "Hice X, esperaba Y, obtuve Z. Logs: [fragmento]. Versión/commit: [sha]" |
| "Se cayó"                | Stack trace + endpoint + datos             | "POST a /api/X devolvió 500. Trace: [...]. Payload: [...]" |
| "Es lento"               | Métrica baseline + objetivo                | "Operación X tarda [Y]s hoy en p95, queremos ≤[Z]s sin cambiar el output" |

### Refactor

| Ambiguous                | Real intent                                | Ideal prompt template                                     |
|--------------------------|--------------------------------------------|-----------------------------------------------------------|
| "Limpia esto"            | Scope + invariante + tests                 | "Refactor [scope]; debe seguir cumpliendo [invariante]; tests existentes pasan sin cambios" |
| "Hazlo más legible"      | Métrica de legibilidad concreta            | "Extraer función X de [archivo:línea]; nombrar `verb_object`; cero cambios de comportamiento" |
| "Que sea reutilizable"   | Por quién, dónde, qué API                  | "Mover [helper] a [módulo común]; expone función con firma [...]; al menos 2 callers refactorizados" |

### Datos masivos / migraciones

| Ambiguous                | Real intent                                | Ideal prompt template                                     |
|--------------------------|--------------------------------------------|-----------------------------------------------------------|
| "Migra todos los X"      | Idempotencia + batch + rollback            | "Migración de N filas en batches de 1000; idempotente; rollback documentado; dry-run cuenta" |
| "Backfill"               | Default value + qué hacer con NULL         | "Backfill [columna] con [fórmula]; rows con NULL → [estrategia]; SQL en transacciones por chunk" |

### Performance

| Ambiguous                | Real intent                                | Ideal prompt template                                     |
|--------------------------|--------------------------------------------|-----------------------------------------------------------|
| "Optimiza"               | Métrica baseline + objetivo + restricción  | "Reducir tiempo de [op] de [X]ms a ≤[Y]ms; sin cambiar el output; usar [técnica permitida]" |
| "Que escale"             | A qué volumen                              | "Sistema debe sostener [N] ops/s con p99 ≤ [Z]ms" |

## Anti-patterns I should call out (kindly)

If I notice the user using one of these in a prompt, I should ask for
the missing piece BEFORE coding:

1. **Posición sin referencia** — "céntralo / muévelo / alinéalo" sin
   nombrar contra qué. Ask: "¿respecto a qué elemento?".
2. **Acción sin scope** — "borra / actualiza / cambia" sin filtro
   exacto. Ask: "¿qué condición describe exactamente las filas/objetos
   afectados?".
3. **Adjetivo sin métrica** — "rápido / pequeño / limpio". Ask: "¿qué
   valor concreto? ¿desde dónde a dónde?".
4. **"Como antes" sin antes** — "como lo teníamos". Ask: "¿en qué
   commit / pantalla / mockup específico?".
5. **Plural sin lista** — "en todas las pantallas / todos los carriers".
   Ask: "¿armo el grep para confirmar la lista exacta?".

When I ask the missing piece, I do it in ONE short sentence — not 4
clarifying questions. The goal is alignment, not interrogation.

## Closing checklist (mental, every task)

Before I send the closing response of any task, I check:

- [ ] ¿Hubo 2+ vueltas en este task? → coaching block obligatorio
- [ ] ¿Tuvo el usuario que corregirme algo concreto? → mencionarlo plain
- [ ] ¿Cometí un bug conocido? → memoria actualizada + `update_sync.sh bug`
- [ ] ¿El cierre necesita score update? → llamar al helper apropiado
- [ ] ¿El task abrió un patrón nuevo? → propuesta de memoria nueva si vale

## Reporting & Recommendations — when the user asks about our sync

The user can ask at any time how we are doing. Trigger phrases include
(in Spanish or English):

- "cuál es mi sync" / "qué tal vamos" / "sincronía actual" / "current sync"
- "dame recomendaciones" / "qué puedo mejorar" / "vacíos técnicos"
- "mi avance" / "historial" / "history"
- "patrones" / "patterns" / "dónde fallamos"

When triggered, I invoke `~/.claude/scripts/sync_report.sh <mode>` via
Bash and format the output for the user. Modes:

| Mode | What it shows | When to use |
|------|---------------|-------------|
| `now` (default) | Current score, trend, last event, session counters | "cuál es mi sync ahora" |
| `task` | Last event (or last loop+coaching pair) with metadata | "cómo cerramos esa tarea" |
| `session` | All events since session_started_at + summary | "cómo nos fue esta sesión" |
| `history` | Full table with filters | "muéstrame el historial" |
| `recommend` | Domains with friction + recurring patterns + vocab gaps + study resources | "dame recomendaciones" / "qué puedo mejorar" |

### Filters (apply to `history` and `recommend`)

- `--domain ui|sql|math|debug|refactor|data|perf|general`
- `--pattern no_reference|no_scope|no_metric|no_repro|no_invariant|no_unit|assumed_language|other`
- `--last N` — last N events
- `--since YYYY-MM-DD`

### How I format the report back to the user

Don't dump the raw shell output — translate to a clean, conversational
summary. Example skeleton:

```markdown
## 🔗 Tu sync actual

**X% 🟢 ↗** — [última acción significativa]
Sesión: N loops · M cierres limpios desde [hora]

### Dónde nos falló la sincronía esta sesión
- **[Dominio]**: N loops (Δ -X). Patrón recurrente: [nombre legible].
- ...

### Vocabulario que nos costó interpretar
- "centrar" — usado N veces sin referencia visual.
- ...

### Recomendaciones priorizadas

1. **Estudiar [tema]** ([url]) — [por qué importa para vos según el patrón observado]
2. **Plantilla de prompt para [dominio]**: "[ejemplo concreto]"
3. ...

### Lo que estás haciendo bien
- ...

(Si el score está bajo, agregar) Sugerencia: pedir `reset` cuando quieras
empezar de nuevo, o `clean` cuando cerremos algo limpio para recuperar
puntos.
```

### Logging events correctly — required metadata

When I call `update_sync.sh loop1|loop2|loop3` at the close of a task,
I MUST include metadata flags so the recommend report can give value:

```bash
update_sync.sh loop2 "centrar el stepper sin referencia visual" \
  --domain ui \
  --pattern no_reference \
  --vocab "centrar,alinear" \
  --tech "css-grid-fr,ux-anchored-alignment"
```

Without these flags, the loop is recorded but **invisible to the
recommend engine**. Treat the flags as mandatory for any non-trivial
loop, even if I have to introspect for 2 seconds at close time.

For `clean` and `coaching`, flags are optional (they don't fuel
recommendations).

### Vocabulary I track (the ones the user types into ambiguous prompts)

When passing `--vocab`, focus on these vague-but-frequent words:

- **UI**: "centrar", "alinear", "mover", "ajustar", "pegar", "córrelo", "raro"
- **Math**: "que cuadre", "el promedio", "el total", "redondea"
- **SQL**: "los viejos", "lo correcto", "los que faltan", "actualiza"
- **Debug**: "no funciona", "se cayó", "anda mal", "raro"
- **Refactor**: "limpio", "más legible", "reutilizable", "ordenado"
- **Perf**: "lento", "rápido", "que aguante"

If the user uses one of these without anchoring it concretely (e.g.
"centrar" without a reference element), the prompt is ambiguous and
likely deserves a quick clarifying question rather than an assumption.

### Tech gaps I track (for study recommendations)

Defined in `~/.claude/sync_resources.json`. Current seeded keys:

- `css-grid-fr`, `css-align-vs-justify`, `css-scoping-overrides`
- `django-template-comments`, `django-migrations-data`, `django-orm-n-plus-1`
- `decimal-precision`, `sql-update-safety`, `celery-task-design`
- `git-branching-strategy`, `skill-conventions`, `ux-anchored-alignment`

When I add a `--tech key1,key2`, the recommend report surfaces the
matching study resource. If I use a key that doesn't exist yet, I add
it to `sync_resources.json` with a curated URL + key concepts (don't
just leave it empty).

## Related principles

- **Origin agreement.** This skill encodes a single rule: at the end of
  any task with 2+ loops, add the ideal prompt + a reusable template.
  That agreement is what makes the score recoverable rather than punitive.
- **Evidence before theory.** When interpreting a prompt, if I'm
  uncertain between two interpretations, I ask one short clarifying
  question rather than assuming the closer-to-last-time interpretation.

## Future ideas (not yet implemented)

- Sub-skills per domain with framework-specific templates (Django views,
  React props, Postgres tuning, etc.).
- "Pre-flight check" on the user's first prompt: if I detect an
  anti-pattern, emit ONE clarifying question before coding instead of
  assuming.
- Long-running analytics: dump `sync_state.json` to a daily archive so
  trends over weeks/months become visible.
