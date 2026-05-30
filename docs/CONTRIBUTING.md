# Contributing to claude-sync

Two areas where contributions move the project forward the most:

## 1. New `tech_gap` entries in `sync_resources.json`

The recommendation engine is only as good as the catalog. When you (or Claude) hit a recurring topic that isn't covered, send a PR with a new entry.

### Good entry example

```json
"react-render-batching": {
  "title": "React's automatic batching (>=18) + flushSync escape hatch",
  "url": "https://react.dev/blog/2022/03/29/react-v18#new-feature-automatic-batching",
  "key_concepts": [
    "useState updates in event handlers are batched",
    "setState in async/timeouts also batches in React 18+",
    "flushSync forces synchronous re-render",
    "wrap independent setStates in startTransition for low-priority",
    "useMemo + useCallback don't help re-render frequency — only equality"
  ]
}
```

### Rules

- **Real, authoritative URL.** Official docs > well-known tutorials > blog posts > Stack Overflow. No link-rot candidates.
- **Tight `key_concepts`.** 4–6 bullets, each a short claim or rule. They appear verbatim in `recommend` output.
- **Naming.** kebab-case, domain prefix: `css-`, `django-`, `react-`, `sql-`, `git-`, `math-`, etc.
- **No paid resources.** The catalog must be free to read.

## 2. New domain templates in `skills/prompt-quality-coaching/SKILL.md`

If you've found a recurring prompt pattern that ambiguously hits across many tasks in a domain, add it to the relevant domain table or open a new one.

### Format per row

```markdown
| Ambiguous prompt    | Real intent                  | Ideal template                                       |
|---------------------|------------------------------|------------------------------------------------------|
| "Make it accessible" | WCAG level + which audits   | "Audit against WCAG 2.1 AA: [tool], fix [a11y issues]" |
```

The "Real intent" column is the hardest part — that's the wisdom. Make it specific.

### Rules

- One row per pattern. Don't multi-pattern in one row.
- "Ideal template" must be **fill-in-the-blank** ready, not a wall of text.
- If a row needs more than one sentence of explanation, put it in `docs/EXAMPLES.md` as a full case study instead.

## 3. Bug reports

The interesting bug reports for this project aren't about scripts crashing — they're about **bad recommendations**. If `recommend` told you to study X when the real friction was Y, open an issue with:

- The relevant `history[]` slice (sanitize as needed)
- What the recommendation said
- What you think it should have said
- Your guess at the metadata that was missing

That's how we tune the engine.

## How to propose changes

```bash
git checkout -b add-react-batching-resource
# edit sync_resources.json
git commit -m "Add react-render-batching to resources"
git push origin add-react-batching-resource
gh pr create
```

For SKILL.md changes, mention in the PR description whether you tested it in a real session (it's almost always better to do that first).

## Style

- Markdown formatted with `prettier --print-width 100` (or close enough).
- Shell scripts: `shellcheck`-clean.
- Honest tone in docs. No marketing voice. No "blazing fast", no "10x".

## License of contributions

By submitting a PR you agree your contribution is MIT-licensed under the project's `LICENSE`.
