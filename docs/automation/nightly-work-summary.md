# Nightly Work-Summary Email

An autonomous weeknight job that emails Oscar a summary of everything **Claude** worked on that
weekday **across all surfaces — Claude Code, Claude Cowork, and Claude Chat** — with a
**Hermes-loadable Markdown memory file** and the day's **deliverable files** attached, so Hermes
Agent stays in the loop on everything done for him.

It is the evening bookend to the `daily-morning-briefing` (9 AM) job.

## What it does

Each weeknight at **8:00 PM Central**, a session runs the `nightly-work-summary` skill, which:

1. Derives the reporting day from the authoritative UTC clock, converted to `America/Chicago`
   (never assumes the UTC date equals the Chicago date — at 8 PM CT the UTC clock is already the
   next day).
2. Gathers the day's work from durable traces across every surface (each best-effort). There is no
   API for raw Chat/Cowork transcripts, so the job reconstructs from what those sessions leave
   behind, plus the running worklog:
   - **Claude Code** — `worklog/<date>.md`, git commits authored by `Claude`, and GitHub PRs/issues
     (via the GitHub API, no clone required).
   - **Claude Cowork & Chat — Notion** — pages created/edited today (meeting notes, briefs, memory
     pages).
   - **Claude Cowork & Chat — Outlook** — the reports Claude generated and sent today (Daily Brief,
     Treasury Snapshot, Meeting Prep Brief, FOB Daily Price Report, ELT Action Item Tracker, Daily
     Sales Report, etc.), distinguished from Oscar's own outbound correspondence.
   - **Claude Cowork & Chat — Google Drive** — files created/modified today (spreadsheets, PDFs,
     docs), via `search_files` (not `list_recent_files`, which can prompt for approval).
3. Writes `hermes-worklog-<date>.md` in the Hermes `memory/YYYY-MM-DD.md` format, grouped by surface.
4. Builds a paragraph-form email body per the `email-formatting` skill, signed
   `Oscar / CFO / Little Bear Produce`.
5. Sends it to `ogarcia@littlebearproduce.com` via the Composio Outlook connector, attaching the
   memory `.md` plus the day's deliverable files (files that are missing, over 3 MB, or fail to
   download are linked instead of attached).

If a genuinely quiet day has no tracked work, it sends a short honest note rather than nothing, and
never fabricates activity. Purely conversational Chat work that leaves no Notion/Drive/email/commit
trace is only captured if it was written to the shared worklog.

## Loading into Hermes Agent

The attached `hermes-worklog-<date>.md` is already in the Hermes memory format. Drop it into the
Hermes `memory/` directory (or import it via the memory UI) and Hermes picks it up as that day's
record. The email body is the human-readable version; the attachment is the machine-loadable one.

## Schedule

- **Routine:** `Nightly Work Summary — weeknights 8PM CT` (`trig_015u2dfLkNpyHPGV3UWi8AR3`)
- **Cron (UTC):** `0 1 * * 2-6` — 01:00 UTC Tue–Sat, which is 8:00 PM CT the preceding weekday
  evening (Mon–Fri).
- **Mode:** fresh session per fire (`create_new_session_on_fire`).

### Daylight-saving note

The cron is fixed in UTC. `0 1 * * 2-6` is 8:00 PM during **CDT** (mid-March–early-November) and
7:00 PM during **CST** (winter). To hold 8:00 PM year-round, switch the cron to `0 2 * * 2-6` when
CST begins and back to `0 1 * * 2-6` when CDT returns. The exact minute does not affect content
correctness — the skill always computes the correct Chicago reporting day.

## Where to host it: the account connectors decide

Comprehensive cross-surface capture depends on the account connectors — **Outlook, Notion, and
Google Drive** — the same ones that power the morning briefing and Oscar's other daily reports.
Those live in the **claude.ai Routines environment**. A Routine created from a Claude-Code-on-the-web
session via `create_trigger` may fire sessions that **do not carry those connectors** (the send and
the Cowork/Chat sweep both depend on them), so for the full picture the recurring job should be
hosted in the **claude.ai Routines UI**, alongside the morning briefing.

- **Recommended:** create the Routine in the claude.ai Routines UI — schedule weeknights 8 PM CT,
  and point it at the `nightly-work-summary` skill (in the shared skills library) or the standalone
  prompt. There it has Outlook + Notion + Drive + GitHub and captures Code, Cowork, and Chat.
- **Fallback:** the `create_trigger` Routine (`trig_015u2dfLkNpyHPGV3UWi8AR3`) is registered and will
  still send if its session happens to carry the connectors, but on its own it may only see the
  Claude Code surface.

The skill and delivery mechanism are validated by a live send; this constraint is only about which
scheduler hosts it and therefore which surfaces it can reach.

## Operating the Routine

- **Preview tonight's summary without sending:** run the `nightly-work-summary` skill interactively
  (or `/nightly-work-summary`). It builds the artifacts and asks before sending.
- **Change the time:** update the Routine's cron (see DST note above).
- **Pause / resume:** disable or enable the Routine (`trig_015u2dfLkNpyHPGV3UWi8AR3`).
- **Log work during the day:** `scripts/worklog.sh "what you did"` or just tell Claude
  "log that to the worklog."

## Files

- `skills/nightly-work-summary/SKILL.md` — the job (canonical copy; installed live at
  `~/.claude/skills/nightly-work-summary/`).
- `worklog/` — running per-day log and helper.
- This document.
