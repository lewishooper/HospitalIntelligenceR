---
project: HospitalIntelligenceR
type: project-state
date: 2026-08-27
---

# PROJECT_STATE.md

**HospitalIntelligenceR — Dashboard**
*Last Updated: August 27, 2026*

> **What This File Is.** A short, always-read-in-full dashboard: what's true right now, and what
> happens next. Confirmed today (per Section 11 of `CLAUDE_WORKING_PREFERENCES.md`): this file is
> read automatically on the first message of every new thread, regardless of whether that opening
> message is generic or already names a specific task — no explicit ask needed. Session summaries
> still get written each session, but live in Obsidian/GitHub/local, not project knowledge — this
> file is the accessible handoff instead. Detail belongs in per-workstream state files
> (`MINUTES_STATE.md`, etc.), not here. If this file starts growing past a page or two again, split
> more detail out — don't let it re-absorb narrative. Overwrite each session; GitHub keeps the
> history.
>
> **What Changed August 27, 2026.** A new workstream, not a continuation of the corpus-building
> work above — the `TestCode` pilot (a deliberately isolated Claude Code proving ground, not part of
> this project's repo) reached a GO decision on an LLM-based domain-match approach for classifying
> board minutes against the Decision Taxonomy, and migration into this project's `minutes` role
> began.
> - Reviewed the TestCode pilot's Post-Review development plan and migration document; confirmed no
>   blockers (schema match confirmed, no predecessor code conflict, no naming collision) and
>   flagged one sequencing dependency (Workstream A's later validation steps should wait for the
>   pending Lakeridge-triggered master rebuild, not run before it).
> - Drafted `BoardDecisionTaxonomy.md` v2, implementing all 8 items from the plan's Workstream A: a
>   new Oversight sub-tier under Governance & Compliance, a new 9th domain (Community Relations &
>   Partnerships), a general per-unit cross-domain output rule (corrected same-day after an initial
>   draft wrongly attached fixed domain pairings to specific items), and several new specific items.
> - All of Skip's judgment calls in the draft reviewed and confirmed same day — no open judgment
>   calls remain in the document.
> - Full narrative in `SessionSummary2026-08-27.md`.
>
> **What Changed August 2, 2026.** A full day across two threads:
> - Recovered `minutes_analytical_master.R` (untraceable in project knowledge and `RESOURCES.md`;
>   Skip located and uploaded it directly), patched three issues (stale pinned row-count check,
>   missing `rm(list=ls())`, a 34-row `corpus`-column NA gap on Kingston/FAC 978 — patched
>   downstream, root cause still unfixed in `minutes_dedup_final.rds` itself), and successfully
>   rebuilt `minutes_analytical_master.rds`: **3,510 rows, Kingston and Geraldton both included.**
> - Built the W1 descriptive review (corpus coverage, timespan, word count, meeting frequency, a
>   corpus-wide word cloud, and a top-20-words-by-period table) across two new scripts, iterated
>   on with Skip (publication anonymization, a colour-legibility fix, a table-rendering bug fix,
>   simplifying the word cloud from a 4-panel comparison to one corpus-wide image).
> - `MINUTES_STATE.md` briefly appeared unavailable in project knowledge mid-session. Cause
>   confirmed and it was a false alarm: Skip had added a refreshed copy and deleted the old one,
>   and project knowledge's sync caught mid-transition. Never actually lost, unrelated to the
>   repository-purge investigation in `FILE_INVENTORY_CHECK.md`. An earlier version of this file
>   overstated this as a possible purge-scope expansion — corrected once Skip clarified.
> - Reviewed and revised Section 11 (Session Startup) of `CLAUDE_WORKING_PREFERENCES.md`: replaced
>   an inaccurate "automatic unprompted orientation" description with what actually happens
>   (nothing runs before your first message; `PROJECT_STATE.md`, not a session-summary search, is
>   the real handoff mechanism since summaries aren't stored in project knowledge; the trigger is
>   structural — first message of a new thread — not a phrase).
> - Updated `Project_monitoring_issues.md`: corrected its own August 1 → August 8 review date at
>   the source (a same-day edit to this from a separate thread was made but never actually saved
>   back to project knowledge — project files are read-only copies; caught and fixed here), and
>   appended a "Reference — The Three Close-Out Documents" section for the August 8 review to
>   judge the process against.
> - Full narrative in `SessionSummary2026-08-02.md`.
>
> **What Changed July 29, 2026.** Geraldton (FAC 662) merge completed and closed. Separately, while
> confirming Geraldton's pre-merge baseline counts, found that FAC 978 (Kingston) had been carrying
> 34 duplicate current-side rows and 22 duplicate dropped-row audit entries since its July 23-25
> close-out — diagnosed and fixed the same session.
>
> **What Changed July 25, 2026.** This file was previously a single ~820-line document holding
> both dashboard content and full workstream narrative. Split into this dashboard plus workstream
> state files, starting with `MINUTES_STATE.md`.
>
> **Reminder.** The three-document close-out process introduced July 25-26, 2026 is due for review
> Sunday, August 8, 2026 (deferred one week from the original August 1 date, decided August 2 —
> time-on-task that week was too erratic to be a fair trial of the process). See
> `Project_monitoring_issues.md` for the running issues list and today's new reference section on
> what each of the three documents is actually for.
>
> **Where This File Lives.** Project root, `E:/HospitalIntelligenceR/PROJECT_STATE.md`, beside
> `CLAUDE_WORKING_PREFERENCES.md`, `DATA_GOVERNANCE.md`, and workstream state files under their
> respective `roles/<workstream>/` folders. Tracked in git.

---

## Next Session — Start Here

1. **`BoardDecisionTaxonomy.md` v2 needs to be re-parsed into `board_taxonomy_reference.rds` —
   top priority.** The taxonomy revision itself is done and fully signed off (see item 2 below),
   but the prior parser was tied to the superseded TestCode two-pass pipeline and doesn't handle
   v2's structure — specifically the new `Sub-Tier` column (Governance & Compliance only) and the
   Coding Rules / Procedural Markers sections that sit outside the per-domain tables. This is the
   concrete blocking step before Workstream B (multi-domain output) or Workstream C (prompt
   tuning) can proceed. Full detail in `MINUTES_STATE.md`'s new "Domain-Match Funnel" section.

2. **All of Skip's judgment calls on the taxonomy v2 draft are signed off.** Three items were
   flagged for confirmation and all three are resolved: the Oversight general catch-all item
   (confirmed as designed), the new Community Relations & Partnerships domain (confirmed as a 9th
   domain), and Liaison Committee routing (confirmed under Community Relations & Partnerships,
   with a third item — Partnerships reports and updates — added to that domain per Skip's
   direction). No open judgment calls remain in the document itself. What's still open is the
   re-parse (item 1) and Skip's sign-off against real flagged sample rows from the 100-unit review
   — those two together are Workstream A's actual gate, per the TestCode Post-Review plan.

3. **Confirm physical TestCode migration status.** Not yet confirmed whether Skip has copied the
   ready-to-port scripts into `E:/HospitalIntelligenceR/roles/minutes/` and archived the superseded
   two-pass files, per the Migration Document's Sections 1-3.

4. **W1 descriptive review needs a look before it's called done.** Two scripts
   (`minutes_descriptive_review.R`, `minutes_wordcloud_toptrends.R`) are built and running clean,
   writing to `roles/minutes/outputs/figures/exploratory/`. Section 5 (known limitations) is
   intentionally still prose-only, not yet drafted — do that once the actual figures have been
   reviewed, not before. Full detail in `MINUTES_STATE.md` and `SessionSummary2026-08-02.md`.

5. **Kingston's `corpus`-column NA gap is patched, not fixed at the root.** 34 rows in
   `minutes_dedup_final.rds` still get their `corpus` value corrected inside
   `minutes_analytical_master.R` rather than upstream. Whatever script performed the Kingston
   merge into `minutes_dedup_final.rds` is itself one of the scripts flagged as unaccounted-for in
   `FILE_INVENTORY_CHECK.md` — the same recovery process that found `minutes_analytical_master.R`
   would be the way to find it too.

6. **Lakeridge (952) — still no word.** Registry's stored `minutes_url` is dead (confirmed HTTP
   404); the correct live page is
   `lh.ca/about-us/leadership-team/board-of-trustees/board-agendas-and-board-minutes/`. Nothing
   about this has changed since August 2. Note the new dependency from item 1's workstream:
   Workstream A's later validation steps (re-running the 100-unit sample, then the full-corpus run)
   should wait for the master rebuild that Lakeridge's response will trigger, not run before it.

7. **This session's housekeeping is not done yet** — session summary is written
   (`SessionSummary2026-08-27.md`), but GitHub commit, Obsidian archive, and re-upload of touched
   documents (`PROJECT_STATE.md`, `MINUTES_STATE.md`, and the new `BoardDecisionTaxonomy.md` v2
   once re-parsed) to project knowledge are still pending. See Session-End Checklist below.

Full step-by-step detail on the taxonomy revision and the domain-match funnel migration is in
`MINUTES_STATE.md`'s new "Domain-Match Funnel" section and in `SessionSummary2026-08-27.md`. Full
step-by-step detail for the master rebuild, the Kingston patch diagnostic, and the W1 build is in
`MINUTES_STATE.md` and `SessionSummary2026-08-02.md`.

---

## Active Workstreams

| Workstream | State File | Status |
|---|---|---|
| Board Minutes | `roles/minutes/MINUTES_STATE.md` | `minutes_analytical_master.rds` rebuilt (3,510 rows, Kingston + Geraldton included); W1 descriptive review built; Lakeridge (952) still open; Kingston `corpus` gap patched downstream only |
| Domain-Match Funnel (Board Decision Taxonomy) | `roles/minutes/MINUTES_STATE.md` (new section) | TestCode pilot migration in progress; taxonomy v2 drafted and fully signed off by Skip; **not yet re-parsed into `board_taxonomy_reference.rds`** — top priority next session; physical file migration into the repo not yet confirmed |
| Strategic Plans | *(not yet split out)* | Draft 7 in external review; not blocked by pipeline work |
| Governance Partnership Curation | *(tracked in MINUTES_STATE.md)* | Closed July 27; methodology write-up still pending |
| HIT Analytics | *(not yet split out)* | Dormant; `hit_02_strategy_join.R` and downstream in queue |
| Foundational Documents Role | *(not yet built)* | Gates Paper 3 |
| CIHI Role | *(not yet built)* | Gates Paper 5, heaviest lift |
| Project Process / Documentation | *(tracked in `Project_monitoring_issues.md`)* | Section 11 revised August 2; three-document definitions documented; August 8 review of the whole close-out process still pending |

*Workstream state files are created lazily — only split out once a workstream's detail starts
crowding this dashboard, the way it happened organically with minutes.*

---

## Five-Paper Roadmap (settled order, unchanged)

1. **Ontario Hospital Strategic Plans** — Draft 7 in external review
2. **Strategy and Board Decisions** — needs W6A/W6B linkage; minutes analytical master is now
   current (3,510 rows, Kingston + Geraldton included) as of August 2, 2026
3. **MVV, Strategy, and the Board** — gated on foundational documents role (not yet built)
4. **Executive Turnover in Ontario Hospitals** — gated on integration into HospitalIntelligenceR scheme
5. **Do Board Decisions Drive Financial or Quality Change** — gated on CIHI role (not yet built), heaviest lift

*Note: `minutes_analytical_master_gov_v2.rds` (the partnership-governance variant, also needed for
Paper 2) has NOT been rebuilt — only the base `minutes_analytical_master.rds` was rebuilt this
session. Confirm whether `_gov_v2` needs the same treatment before Paper 2 work resumes.*

---

## Environment Quick Reference

- **Project root:** `E:/HospitalIntelligenceR/`
- **Registry:** `E:/HospitalIntelligenceR/registry/hospital_registry.yaml` — 138 hospitals, always
  this explicit path in scripts. Close in RStudio before any patch script runs. FAC 952's
  `minutes_url` is known-dead and still needs correcting — top task for the Lakeridge work.
- **Legacy source material:** `E:\Governancefiles` — the origin of the legacy corpus; also home to
  the board-foci taxonomy and NRC EmoLex lexicons (Skip's own prior published work).
- **Standing governance documents:** project root — `PROJECT_STATE.md` (this file),
  `CLAUDE_WORKING_PREFERENCES.md` (Section 11 revised today), `DATA_GOVERNANCE.md`,
  `Project_monitoring_issues.md` (review date and a new reference section updated today).
- **Session summaries:** `docs/SessionSummaries/SessionSummary[YYYY-MM-DD].md`. Live in
  Obsidian/GitHub/local, not project knowledge — confirmed today as the reason `PROJECT_STATE.md`,
  not a session-summary search, is the actual thread-startup mechanism (Section 11).
  `SessionSummary2026-08-02.md` written; July 28/29 status not re-verified this session.
- **File inventory / gap-hunt:** `FILE_INVENTORY_CHECK.md` (delivered to Skip, not itself a repo
  file) — working checklist for reconciling project knowledge against the local repo after a
  suspected purge. One recovery confirmed so far (`minutes_analytical_master.R`); the
  Kingston/Geraldton/partnership-dedup script chain remains unaccounted-for. (The
  `MINUTES_STATE.md` availability blip earlier today was investigated and ruled unrelated to this.)
- **On "LH":** earlier documents referred to a collaborator, LH, holding prior published work. Skip
  is LH. Not an external dependency — the prior work is simply available, not awaited.

---

## Cross-Workstream Open Questions

*(Workstream-specific open questions now live in that workstream's state file.)*

| Question | Affects |
|---|---|
| Domain stop-word list — match the prior project exactly? | W2, W3, W5 |
| Semantic similarity toolchain for W6B Tier 2? | W6B |
| Model selection for bulk LLM passes (RTX 3090, 24GB, now installed) | W3, W4, W5 — head-to-head accuracy test on hand-coded validation sample recommended before committing; version-lock model tag and quantization for methods section |
| Canonical folder for standards documents (`figure_standards.md`, `style_guide.md`, etc.) | Cross-reference paths across all docs |
| Where does the "quantify board effort via domain × action-type × authority-tier" domain-match workstream fit the five-paper roadmap — Paper 2 addition, new analytics-menu item, or standalone? | Board Minutes, Paper 2 |

---

## Session-End Checklist

**August 27, 2026 session — two documents moved (`MINUTES_STATE.md`, `PROJECT_STATE.md`), plus one
new standalone draft not yet a tracked project document (`BoardDecisionTaxonomy_v2_DRAFT.md`).**

- [x] Write the session summary to `docs/SessionSummaries/SessionSummary2026-08-27.md` — **done**
- [x] Update the relevant workstream state file (`MINUTES_STATE.md`) — **done**
- [x] Update this file (`PROJECT_STATE.md`) — overwrite, dashboard only — **done**
- [ ] Re-parse `BoardDecisionTaxonomy.md` v2 into `board_taxonomy_reference.rds` — **not done, top
      priority next session, see Next Session — Start Here item 1**
- [ ] Save `BoardDecisionTaxonomy_v2_DRAFT.md` into the repo (replacing v1) and re-upload to project
      knowledge — **not done, pending the re-parse above**
- [ ] Confirm physical TestCode file migration into `E:/HospitalIntelligenceR/roles/minutes/` per
      the Migration Document — **not confirmed done**
- [ ] Archive dated copies of `MINUTES_STATE.md` and `PROJECT_STATE.md` to Obsidian
- [ ] Commit `MINUTES_STATE.md` and `PROJECT_STATE.md` to GitHub
- [ ] Re-upload `MINUTES_STATE.md` and `PROJECT_STATE.md` to project knowledge
- [x] Re-upload `hospital_registry.yaml` to project knowledge when it changes locally *(not changed
      this session — N/A)*
- [x] Confirm `hospital_registry.yaml` is closed in RStudio before any patch run *(N/A — no scripts
      run against it this session)*
- [x] Confirm `TEST_FAC` / `TARGET_FAC` / `TEST_FILENAME` are `NULL` in any script queued for a batch
      run *(N/A — no batch scripts run this session)*
- [ ] Review the three-document close-out process itself, due Sunday August 8, 2026 (deferred from
      August 1) — **overdue; not reviewed as of August 27. Flag for the next session regardless of
      today's other work.**
