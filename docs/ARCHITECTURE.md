# Architecture

## File layout after install

```
~/.claude/
├── skills/prompt-quality-coaching/
│   └── SKILL.md                    # Discovered by Claude — defines triggers + templates
├── scripts/
│   ├── update_sync.sh               # WRITES to sync_state.json
│   └── sync_report.sh               # READS sync_state.json + sync_resources.json
├── statusline_with_sync.sh          # Wraps your existing statusline
├── sync_state.json                  # State: score, trend, history[]
├── sync_resources.json              # Catalog: tech_gap → study resource
└── settings.json                    # Has statusLine.command pointing to the wrapper
```

## Data flow

```
                  User asks something
                          │
                          ▼
              Claude processes the turn
                          │
                          ▼
                    Task closes
                          │
        ┌─────────────────┼──────────────────┐
        │                                    │
        ▼                                    ▼
  (clean close)                       (≥1 corrections)
        │                                    │
        ▼                                    ▼
update_sync.sh clean         Skill activates: writes coaching block
        │                    + update_sync.sh loop<N> [+ coaching]
        │                                    │
        └────────────────┬───────────────────┘
                         │
                         ▼
              sync_state.json updated
                         │
        ┌────────────────┼──────────────────┐
        │                                   │
        ▼                                   ▼
Next turn's statusline           User asks about sync
shows new badge                  Claude calls sync_report.sh
                                 + reformats output
```

## sync_state.json schema

```jsonc
{
  "score": 88,                          // current score [0, 100]
  "trend": "↗",                          // last delta direction
  "last_event": "coaching: ideal prompt entregado",
  "session_loops": 2,                   // # of loop events this session
  "session_clean_closes": 1,            // # of clean closes this session
  "session_started_at": "2026-05-30T16:21:40Z",
  "updated_at": "2026-05-30T16:33:01Z",
  "history": [                          // append-only, capped at 100 entries
    {
      "score": 88,                      // score AFTER this event
      "delta": -5,                      // change from previous
      "event": "loop1",                 // event type
      "reason": "asumí inglés sin preguntar",
      "domain": "general",              // ui|sql|math|debug|refactor|data|perf|general
      "pattern": "assumed_language",    // see ambiguity patterns below
      "vocab": [],                      // vague words observed
      "tech": ["skill-conventions"],    // keys into sync_resources.json
      "at": "2026-05-30T16:33:01Z"
    }
    // ...
  ]
}
```

## sync_resources.json schema

```jsonc
{
  "_doc": "Curated library of study resources mapped to tech_gap keys...",
  "resources": {
    "<tech_gap_key>": {
      "title": "Short human-readable title",
      "url": "https://...",                    // real, authoritative URL
      "key_concepts": [                        // bullets shown in `recommend`
        "concept 1",
        "concept 2",
        "..."
      ]
    }
  }
}
```

## Events and deltas

| Event       | Δ score  | Cumulative cap | Use when |
|-------------|----------|----------------|----------|
| `clean`     | +5       | ≤ 100          | Task closed with no friction |
| `coaching`  | +3       | ≤ 100          | Coaching block delivered after a loop |
| `loop1`     | −5       | ≥ 0            | 1 minor clarification |
| `loop2`     | −10      | ≥ 0            | 2 corrections |
| `loop3`     | −15      | ≥ 0            | 3+ corrections |
| `bug`       | −8       | ≥ 0            | Known-repeated bug shipped |
| `reset`     | =100     | =100           | Fresh start; also clears `history[]` |

Important: **fire the loop event ONCE per task at close**, not after each individual correction during the task. Otherwise the score compounds artificially.

If a task ends with both a loop and a coaching block (which is the recommended pattern), call both:

```bash
update_sync.sh loop2 "ambiguity in UI reference" --domain ui --pattern no_reference
update_sync.sh coaching "ideal prompt delivered"
```

Net: `-10 +3 = -7`. Honest, recoverable.

## Ambiguity patterns

Used in the `pattern` field of a loop entry:

| Pattern              | Meaning |
|----------------------|---------|
| `no_reference`       | Position/alignment instruction without naming a reference element |
| `no_scope`           | Action instruction without precise filter / target set |
| `no_metric`          | Adjective-based instruction without measurable target ("fast", "clean") |
| `no_repro`           | Debug request without reproduction steps |
| `no_invariant`       | Refactor without stating what must remain true |
| `no_unit`            | Math request without precision / rounding / unit |
| `assumed_language`   | Creator (me) assumed user's language for new docs without asking |
| `other`              | Something else worth recording |

## Statusline wrapper

The wrapper at `~/.claude/statusline_with_sync.sh` does the following on each statusline render:

1. Reads `stdin` (Claude Code passes session JSON).
2. Forwards to the **original** statusline command (whatever you had configured).
3. Reads `~/.claude/sync_state.json` if present.
4. Appends a colored Sync badge to the end of the statusline output.
5. Falls back silently to the original output if anything fails.

The original statusline script lives where it was; the wrapper doesn't modify it.

## Why a wrapper instead of a fork

Many people run a custom statusline already (catppuccin-themed, with git/version/MCP widgets). Forking would mean each user has to migrate. The wrapper composes — your existing setup keeps working, with `🔗 Sync: NN%` appended.

If you don't have a statusline yet, the wrapper still works (the prefix is empty).

## Recommendation engine

`sync_report.sh recommend` runs five passes over `history[]`:

1. **Group loops by `domain`**, sorted by count → "Where did we struggle most?"
2. **Group loops by `pattern`**, sorted by count → "What kind of ambiguity recurs?"
3. **Flatten and count `vocab[]`** values → "Which vague words showed up multiple times?"
4. **Collect unique `tech[]` keys** → "What technical gaps did we observe?"
5. **Cross `tech[]` against `sync_resources.json`** → render the resource card per gap.

If a tech_gap key is observed but doesn't exist in the catalog yet, the report prints a hint to add it.

## Extending the seed catalog

When Claude logs a loop with a `--tech` key that's not yet in `sync_resources.json`, the next `recommend` will show:

```
· [your-new-key] (no curated resource yet — add to sync_resources.json)
```

That's your cue to PR a new entry (or do it locally). Keep entries tight: ~5 key_concepts, real authoritative URL (MDN, official docs, well-known tutorials — not blog posts that link-rot).

## Limitations

- **Single user.** The state is per-machine. Teams aren't supported (and probably shouldn't be — alignment is personal).
- **Single session at a time.** Two Claude Code instances writing the same `sync_state.json` could race. The writes are atomic (jq rewrites the whole file), but the reads of a stale state could happen briefly. Not a problem in practice.
- **No backup of `history[]`.** Capped at 100 entries; older ones are dropped. If you want long-term analytics, write a cron job to dump `sync_state.json` daily.
- **Bash/jq only.** Windows = WSL or contribute a PowerShell port.
