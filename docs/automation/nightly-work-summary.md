# Nightly Work-Summary Email

An autonomous weeknight job that emails Oscar a summary of everything Claude / Cowork worked on
that weekday, with a **Hermes-loadable Markdown memory file** and the day's **deliverable files**
attached — so Hermes Agent stays in the loop on everything done for him.

It is the evening bookend to the `daily-morning-briefing` (9 AM) job.

## What it does

Each weeknight at **8:00 PM Central**, a fresh session runs the `nightly-work-summary` skill, which:

1. Derives the reporting day from the authoritative UTC clock, converted to `America/Chicago`
   (never assumes the UTC date equals the Chicago date — at 8 PM CT the UTC clock is already the
   next day).
2. Gathers the day's work from durable sources (each best-effort):
   - **Running worklog** — `worklog/<date>.md` (see `worklog/README.md`). Primary signal.
   - **Git** — commits authored by `Claude` today, across all branches, and the files touched.
   - **GitHub** — PRs/issues created or updated today (via the GitHub MCP).
   - **Google Drive** — files created/modified today (via the Google Drive MCP): the actual
     spreadsheets, PDFs, and docs produced for Oscar.
3. Writes `hermes-worklog-<date>.md` in the Hermes `memory/YYYY-MM-DD.md` format.
4. Builds a paragraph-form email body per the `email-formatting` skill, signed
   `Oscar / CFO / Little Bear Produce`.
5. Sends it to `ogarcia@littlebearproduce.com` via the Composio Outlook connector, attaching the
   memory `.md` plus the day's deliverable files (files that are missing, over 3 MB, or fail to
   download are linked instead of attached).

If a genuinely quiet day has no tracked work, it sends a short honest note rather than nothing, and
never fabricates activity.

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

## Known constraint: connectors in scheduled sessions

Routines created from a Claude-Code-on-the-web session via `create_trigger` may fire sessions that
**do not carry the Outlook/Drive MCP connectors**, which the email send depends on. If the nightly
email stops arriving, this is the most likely cause. Two remedies:

1. **Host the Routine in the claude.ai Routines UI** (where account connectors attach reliably) —
   the same place the morning briefing runs. Use the skill name `nightly-work-summary` (available
   in the shared skills library) or paste the standalone prompt stored on the Routine.
2. Re-create the trigger from a session that holds the connectors.

The skill itself is delivery-mechanism-correct and has been validated by a live send; this
constraint is only about which scheduler hosts it.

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
