# Worklog

A durable, day-by-day record of what Claude / Cowork worked on **for Oscar**. It is the primary
input to the **nightly work-summary email** (weeknights, 8:00 PM CT), which merges this log with
auto-detected git, GitHub, and Google Drive activity and emails Oscar a summary plus a
Hermes-loadable memory file. See `docs/automation/nightly-work-summary.md`.

## Why this exists

The nightly summary runs as a **fresh, isolated session**. It can auto-detect durable signals on
its own (commits authored by `Claude`, PRs/issues touched today, files recently modified in Google
Drive), but it cannot see conversational work that left no commit or file behind. This worklog is
where that intent gets captured so nothing important is lost.

## Convention

- One Markdown file per **Chicago calendar day**: `worklog/YYYY-MM-DD.md`.
- Append a short bullet whenever a meaningful piece of work is done. Terse and factual beats
  complete sentences. Link deliverables (Drive/PR/repo) where you can.
- Optional headings within a day: `## Highlights`, `## Deliverables`, `## Notes & Follow-ups`.
  The nightly job reads the whole file regardless of structure, so headings are convenience only.
- Copy `TEMPLATE.md` to start a new day, or just let `scripts/worklog.sh` create it.

## Easiest way to append

```
scripts/worklog.sh "Consolidated 3 Amegy activity exports into the monthly workbook (Drive: <link>)"
```

That appends a timestamped bullet to today's file, creating it from the template if needed.
You can also just tell Claude in any session: *"log that to the worklog"* — it will append here.

## What the nightly job does with it

At 8:00 PM CT on weeknights the job reads `worklog/<today>.md`, folds in git/PR/Drive activity,
writes `hermes-worklog-<today>.md` (Hermes memory format), and emails it to Oscar with the day's
deliverable files attached. The worklog files themselves stay in the repo as the running history.
