# Examples — coaching blocks from real sessions

Each example shows what the user actually typed, what Claude assumed, and
the ideal prompt that would have closed the gap in one pass. These are
distilled from real sessions where the score moved.

---

## Example 1 — UI alignment without a visual anchor

**Loops:** 3 · **Δ:** −15 (loop3) · **Domain:** ui · **Pattern:** no_reference

| Turn | User said | Claude did | Result |
|---|---|---|---|
| 1 | "Can you center the stepper inside its container?" | Centered within the grid column with `align-items: center`. | "That's the right direction but move it left." |
| 2 | "Move it a bit to the left." | Switched to `align-items: flex-start`. | Closer but still wrong. |
| 3 | "The midpoint between 'Picked up' and 'In transit' should be under the truck icon above." | Now obvious — used a symmetric grid `1fr auto 1fr` matching the card above. | ✓ |

**Ideal prompt for next time:**

> "Align the horizontal center of the stepper in the guide card with the truck icon in the route card above. Both should sit on the same vertical axis."

**Reusable template:**

> "Align [element A] [vertically|horizontally] with [element B] using [center|left edge|first item] as the anchor."

**Why the original prompt failed:** "Center it in its container" has ≥4 valid interpretations (within the grid column, within the card, within the page, against another element). Without specifying which, Claude has to guess — and the guess that's correct in 80% of cases (the column) was wrong here.

---

## Example 2 — Financial calculation without rounding strategy

**Loops:** 2 · **Δ:** −10 (loop2) · **Domain:** math · **Pattern:** no_unit

| Turn | User said | Claude did | Result |
|---|---|---|---|
| 1 | "Calculate the total of all orders." | Summed `unit_price × quantity` per row using floats. | Total was off by 0.03 vs the user's spreadsheet. |
| 2 | "It doesn't match." | Switched to `Decimal` but with `ROUND_HALF_UP`. | Closer — off by 0.01 on the last cent. |
| 3 | (User explains the spreadsheet uses banker's rounding) | Switched to `ROUND_HALF_EVEN`. | ✓ |

**Ideal prompt:**

> "Total = Σ (unit_price × quantity) using `Decimal(14,2)` with `ROUND_HALF_EVEN`, in USD. Must match the figure in [spreadsheet/system X]."

**Reusable template:**

> "Calculate [field] = [formula] with [precision], rounding [strategy], unit [currency/%/etc]. Should match [reference]."

**Why the original failed:** "Calculate the total" doesn't specify (a) precision (cents matter), (b) rounding rule (banker's vs commercial), (c) the reference it must match. Floats happily eat tiny errors that compound on large sums.

---

## Example 3 — Mass deletion without a backup conversation

**Loops:** 1 · **Δ:** −5 (loop1) · **Domain:** sql · **Pattern:** no_scope

| Turn | User said | Claude did | Result |
|---|---|---|---|
| 1 | "Delete the old orders." | Asked clarifying questions first instead of running DELETE. | (No actual loop — Claude correctly paused.) |

This one's an **anti-example**: Claude saw the missing scope and asked rather than guessing. The "loop" here is purely on the prompt side — the user's first message wasn't enough.

**Ideal prompt:**

> "DELETE FROM orders WHERE created_at < '2023-01-01' AND status = 'cancelled'. Run a SELECT COUNT(\*) first to confirm row count. Do not back up — these are already in cold storage. Run in a transaction so I can review with `\\timing` before COMMIT."

**Reusable template:**

> "[DELETE|UPDATE] FROM [table] WHERE [exact filter]. [Verification step]. [Backup yes/no + why]. [Transaction yes/no]."

**Why the original was risky:** "The old orders" is intentionally vague — old by what date? Status? Both? A confident interpretation would have nuked real data. The right move (which Claude made here) is to ask before acting.

---

## Example 4 — Debugging without reproduction

**Loops:** 2 · **Δ:** −10 (loop2) · **Domain:** debug · **Pattern:** no_repro

| Turn | User said | Claude did | Result |
|---|---|---|---|
| 1 | "The payment isn't going through." | Asked which endpoint, which gateway, which payload. | (User responds with one piece.) |
| 2 | "It's the credit card flow." | Started reading the credit card adapter without a stack trace. | Found a plausible issue that wasn't the actual bug. |
| 3 | User shares a screenshot of the actual error. | Bug located in 30 seconds. | ✓ |

**Ideal prompt:**

> "POST to `/api/checkout/wompi` returns 500 when using card `4242 4242 4242 4242` in sandbox. Stack trace: [paste]. Payload: [paste]. Commit on the deployed env: `abc123`."

**Reusable template:**

> "[Action that triggered it] returned [observed behavior]. Expected: [what should have happened]. Logs/trace: [paste or path]. Environment/commit: [identifier]."

**Why the original failed:** "Doesn't work" has no information density. Stack trace + exact repro + commit SHA = 80% of bugs solved on the first read.

---

## A "clean close" looks like this

When everything goes right (no loops), Claude logs:

```bash
~/.claude/scripts/update_sync.sh clean "fixed payment timeout bug + added retry"
```

…and the score nudges +5. No coaching block needed — the prompt was good enough that we didn't have to talk about how we talk about it.

The goal isn't to maximize clean closes by tip-toeing. It's to make the friction visible when it happens, so we can learn from it together.
