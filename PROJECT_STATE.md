---
project: HospitalIntelligenceR
type: project-state
date: 2026-08-28
---

# PROJECT_STATE.md

**HospitalIntelligenceR — Dashboard**
*Last Updated: August 28, 2026*

> **What This File Is.** A short, always-read-in-full dashboard: what's true right now, and what
> happens next. Confirmed Aug 2 (per Section 11 of `CLAUDE_WORKING_PREFERENCES.md`): this file is
> read automatically on the first message of every new thread, regardless of whether that opening
> message is generic or already names a specific task — no explicit ask needed. Session summaries
> still get written each session, but live in Obsidian/GitHub/local, not project knowledge — this
> file is the accessible handoff instead. Detail belongs in per-workstream state files
> (`MINUTES_STATE.md`, etc.), not here. If this file starts growing past a page or two again, split
> more detail out — don't let it re-absorb narrative. Overwrite each session; GitHub keeps the
> history.
>
> **What Changed August 28, 2026.** Re-parse of the Domain-Match Funnel's taxonomy, plus a review
> of the three TestCode scripts against it. Two real conflicts surfaced and were resolved with
> Skip's direction (not silently fixed) — this is the bulk of what changed:
> - **`board_taxonomy_reference.rds` re-parsed from `BoardDecisionTaxonomy.md` v2.** New parser
>   (`taxonomy_parse_v2.R`) — the old one is untraceable in project knowledge/`RESOURCES.md`, same
>   pattern already seen once with `minutes_analytical_master.R` (Aug 2). Tested end-to-end in a
>   sandboxed R session against the v2 draft text: 45 specific items across 9 domains parse
>   cleanly, Governance & Compliance splits 5 Compliance / 5 Oversight, the 4 Coding Rules and the
>   4-category Procedural Markers table extract into separate reference objects. Also produces
>   `board_taxonomy_procedural.rds` and `board_taxonomy_coding_rules.txt` (verbatim, ready to paste
>   into a Stage 2 prompt when Workstream C gets there).
> - **In-Camera / Closed Meeting conflict, resolved.** Stage 0's `PROCEDURAL_EXCLUDED_KEYWORDS` was
>   fully excluding "IN-CAMERA"/"IN CAMERA" units before Stage 2 ever saw them — but v2's own
>   Procedural Markers table never listed In-Camera as procedural, and the new taxonomy item
>   (Governance & Compliance → Oversight, Flag-Only) exists specifically to track *frequency* of
>   in-camera/closed-session mentions in the open minutes, not content (content was never extracted
>   from source in the first place, per the extraction mandate — this was never a confidentiality
>   question). Removed from the exclusion list in both `step0_extract_structure.R` and
>   `step2_domain_match_poc.R`'s read-only re-derivation of it.
> - **Domain-name canonicalization, locked down across all 9 domains — not just the one that
>   broke.** The known `Corporate/Constitutional` vs `Corporate / Constitutional` drift bug
>   (Coding Rule 4) turned out to be a symptom, not the root cause: two independently-maintained
>   files (`DOMAIN_KEYWORDS`, the taxonomy doc) were each hand-typing the same name and drifting.
>   Skip's direction: lock down an ASCII snake_case slug (`Corporate_Constitutional`, generated
>   once by the parser from the taxonomy heading, never hand-retyped) as the canonical/matching
>   identifier for **all nine domains**, with the original human-readable heading carried alongside
>   as `domain_display` for prose/chart/publication use only. `DOMAIN_KEYWORDS` updated to the same
>   nine slugs; verified programmatically (`identical()`, not eyeballed) that its keys now exactly
>   match `board_taxonomy_reference.rds`'s `domain` column. Added a runtime sanity check in
>   `step2_domain_match_poc.R` that warns (not hard-stops) if the two ever drift again.
> - **Workstream A's sign-off gate — CLOSED, same day.** Skip uploaded the real
>   `step2_domain_match_test_qwen3_32b.csv` from the Aug 24/26 TestCode run and we checked every
>   cited unit against its actual text. All of Coding Rule 1, the Oversight catch-all, the In-Camera
>   fix, the Community Relations & Partnerships routing, and the cross-domain rule confirmed against
>   real examples (full detail in `MINUTES_STATE.md`'s Domain-Match Funnel section). One methodology
>   finding: `unit_id` resets per meeting and isn't globally unique — any future "unit N" citation
>   needs a `meeting_id` attached. One follow-up flagged, not blocking: unit 17 / 952_2021-09-16 has
>   a Stage 0 heading/body mismatch worth a manual look. **Policy confirmed:** pure CEO/Chair
>   report-receipt reclassifies from Executive Leadership to Oversight even where the v1 answer
>   wasn't `NONE` — a real behavior change, not just a fix to missed cases. **Workstream B
>   (multi-domain output) and Workstream C (Coding Rules into the prompt) are now cleared to start.**
> - **Full review writeup:** `DomainMatchScriptsReview_2026-08-28.md` — its Scope note (Workstream
>   B/C "correctly gated") is now superseded by the sign-off above.
> - **Not yet done:** the revised scripts (`step0_extract_structure_REVISED.R`,
>   `step2_domain_match_poc_REVISED.R`) and the new taxonomy parser exist as delivered files —
>   Skip's local step to actually adopt them into `E:/HospitalIntelligenceR/roles/minutes/`
>   (replacing the pre-review copies) is not yet confirmed done, same as the still-open TestCode
>   physical migration below. Also not done: re-running the taxonomy parser against the
>   **authoritative saved repo copy** of the v2 markdown (today's parse ran against the
>   project-knowledge draft copy, which has some formatting artifacts the parser tolerates but
>   hasn't been cross-checked against Skip's actual local file) — and the full Workstream A gate
>   (sign-off against real flagged 100-unit sample rows) is *still* open; the re-parse closes half
>   of item 1 below, not the whole gate.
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
> **Reminder, carried forward.** The three-document close-out process introduced July 25-26, 2026
> is still overdue for review (deferred once already, Aug 1 → Aug 8; not reviewed as of Aug 27 or
> Aug 28). See `Project_monitoring_issues.md`.

---

## Next Session — Start Here

1. **Adopt today's revised scripts locally, or confirm they've already been adopted.** Three files
   were delivered this session as downloads, not written directly (no client-side file access):
   `taxonomy_parse_v2.R` (new parser), `step0_extract_structure_REVISED.R`,
   `step2_domain_match_poc_REVISED.R`. Confirm these have replaced the pre-review copies in
   `E:/HospitalIntelligenceR/roles/minutes/`, and re-run `taxonomy_parse_v2.R` against the
   **authoritative saved repo copy** of the v2 markdown (today's test run used the project-knowledge
   draft copy) to get a verified-against-the-real-file `board_taxonomy_reference.rds`.

2. ~~**Workstream A's full gate.**~~ **Closed Aug 28** — sign-off against real flagged 100-unit
   sample rows is done (checked against the actual `step2_domain_match_test_qwen3_32b.csv`, not
   just the taxonomy document's reasoning). **Workstream B (multi-domain output) and Workstream C
   (Coding Rules into the prompt) are cleared to start.** One follow-up surfaced, not blocking:
   unit 17 / meeting 952_2021-09-16 has a Stage 0 heading/body mismatch worth a manual look before
   trusting Coding Rule 1 to have resolved it. See `MINUTES_STATE.md`'s Domain-Match Funnel section
   for full findings, including the now-confirmed Executive Leadership → Oversight reclassification
   policy.

3. **Confirm physical TestCode migration status** — still not confirmed whether Skip has copied the
   ready-to-port scripts into `E:/HospitalIntelligenceR/roles/minutes/` and archived the superseded
   two-pass files, per the Migration Document's Sections 1-3. Unchanged since Aug 27.

4. **`Community_Relations_Partnerships`'s `DOMAIN_KEYWORDS` entries are a first guess** (`VOLUNTEER`,
   `LIAISON COMMITTEE`, `PARTNERSHIP`, `ONTARIO HEALTH`, `LHIN`) — not validated against the corpus.
   Review/adjust before trusting `domain_hint` coverage numbers for this domain.

5. **Save `BoardDecisionTaxonomy_v2_DRAFT.md` into the repo (replacing v1) and re-upload to project
   knowledge** — still not done, still Skip's manual step. `taxonomy_parse_v2.R`'s `TAXONOMY_MD`
   path is a placeholder (`BoardDecisionTaxonomy_v2.md`) — update it to match whatever filename the
   saved version actually gets.

6. **W1 descriptive review needs a look before it's called done.** Two scripts
   (`minutes_descriptive_review.R`, `minutes_wordcloud_toptrends.R`) are built and running clean,
   writing to `roles/minutes/outputs/figures/exploratory/`. Section 5 (known limitations) is
   intentionally still prose-only, not yet drafted — do that once the actual figures have been
   reviewed, not before. Full detail in `MINUTES_STATE.md` and `SessionSummary2026-08-02.md`.

7. **Kingston's `corpus`-column NA gap is patched, not fixed at the root.** 34 rows in
   `minutes_dedup_final.rds` still get their `corpus` value corrected inside
   `minutes_analytical_master.R` rather than upstream. Whatever script performed the Kingston
   merge into `minutes_dedup_final.rds` is itself one of the scripts flagged as unaccounted-for in
   `FILE_INVENTORY_CHECK.md` — the same recovery process that found `minutes_analytical_master.R`
   would be the way to find it too.

8. **Lakeridge (952) — still no word.** Registry's stored `minutes_url` is dead (confirmed HTTP
   404); the correct live page is
   `lh.ca/about-us/leadership-team/board-of-trustees/board-agendas-and-board-minutes/`. Note the
   dependency from item 2's workstream: Workstream A's later validation steps (re-running the
   100-unit sample, then the full-corpus run) should wait for the master rebuild that Lakeridge's
   response will trigger, not run before it.

9. **This session's housekeeping is not done yet** — session summary needs writing
   (`SessionSummary2026-08-28.md`), GitHub commit, Obsidian archive, and re-upload of touched
   documents to project knowledge are all still pending. See Session-End Checklist below.

Full step-by-step detail on today's taxonomy re-parse and script review is in
`DomainMatchScriptsReview_2026-08-28.md`. Full detail on the Domain-Match Funnel migration overall
is in `MINUTES_STATE.md`'s "Domain-Match Funnel" section and `SessionSummary2026-08-27.md`. Full
detail for the master rebuild, the Kingston patch diagnostic, and the W1 build is in
`MINUTES_STATE.md` and `SessionSummary2026-08-02.md`.

---

## Active Workstreams

| Workstream | State File | Status |
|---|---|---|
| Board Minutes | `roles/minutes/MINUTES_STATE.md` | `minutes_analytical_master.rds` rebuilt (3,510 rows, Kingston + Geraldton included); W1 descriptive review built; Lakeridge (952) still open; Kingston `corpus` gap patched downstream only |
| Domain-Match Funnel (Board Decision Taxonomy) | `roles/minutes/MINUTES_STATE.md` (new section) | Taxonomy v2 re-parsed (Aug 28); **Workstream A gate CLOSED same day** (sign-off against real 100-unit sample rows confirmed); Workstream B/C cleared to start; one follow-up open (952_2021-09-16 Stage 0 boundary issue); physical TestCode migration still not confirmed |
| Strategic Plans | *(not yet split out)* | Draft 7 in external review; not blocked by pipeline work |
| Governance Partnership Curation | *(tracked in MINUTES_STATE.md)* | Closed July 27; methodology write-up still pending |
| HIT Analytics | *(not yet split out)* | Dormant; `hit_02_strategy_join.R` and downstream in queue |
| Foundational Documents Role | *(not yet built)* | Gates Paper 3 |
| CIHI Role | *(not yet built)* | Gates Paper 5, heaviest lift |
| Project Process / Documentation | *(tracked in `Project_monitoring_issues.md`)* | Section 11 revised August 2; three-document definitions documented; August 8 review of the whole close-out process still pending, now a full session past its second deadline |

*Workstream state files are created lazily — only split out once a workstream's detail starts
crowding this dashboard, the way it happened organically with minutes.*

---

## Five-Paper Roadmap (settled order, unchanged)

1. **Ontario Hospital Strategic Plans** — Draft 7 in external review
2. **Strategy and Board Decisions** — needs W6A/W6B linkage; minutes analytical master is now
   current (3,510 rows, Kingston + Geraldton included) as of August 2, 2026. Domain-Match Funnel's
   roadmap placement (Paper 2 addition vs. standalone) is still an open cross-workstream question.
3. **MVV, Strategy, and the Board** — gated on foundational documents role (not yet built)
4. **Executive Turnover in Ontario Hospitals** — gated on integration into HospitalIntelligenceR scheme
5. **Do Board Decisions Drive Financial or Quality Change** — gated on CIHI role (not yet built), heaviest lift

*Note: `minutes_analytical_master_gov_v2.rds` (the partnership-governance variant, also needed for
Paper 2) has NOT been rebuilt — only the base `minutes_analytical_master.rds` was rebuilt August 2.
Confirm whether `_gov_v2` needs the same treatment before Paper 2 work resumes.*

---

## Environment Quick Reference

- **Project root:** `E:/HospitalIntelligenceR/`
- **Registry:** `E:/HospitalIntelligenceR/registry/hospital_registry.yaml` — 138 hospitals, always
  this explicit path in scripts. Close in RStudio before any patch script runs. FAC 952's
  `minutes_url` is known-dead and still needs correcting — top task for the Lakeridge work.
- **Legacy source material:** `E:\Governancefiles` — the origin of the legacy corpus; also home to
  the board-foci taxonomy and NRC EmoLex lexicons (Skip's own prior published work).
- **Standing governance documents:** project root — `PROJECT_STATE.md` (this file),
  `CLAUDE_WORKING_PREFERENCES.md`, `DATA_GOVERNANCE.md`, `Project_monitoring_issues.md`.
- **Session summaries:** `docs/SessionSummaries/SessionSummary[YYYY-MM-DD].md`. Live in
  Obsidian/GitHub/local, not project knowledge — `PROJECT_STATE.md`, not a session-summary search,
  is the actual thread-startup mechanism (Section 11 of `CLAUDE_WORKING_PREFERENCES.md`).
  `SessionSummary2026-08-27.md` written; `SessionSummary2026-08-28.md` still pending (see
  Session-End Checklist).
- **File inventory / gap-hunt:** `FILE_INVENTORY_CHECK.md` (delivered to Skip, not itself a repo
  file) — working checklist for reconciling project knowledge against the local repo after a
  suspected purge. One recovery confirmed so far (`minutes_analytical_master.R`); the
  Kingston/Geraldton/partnership-dedup script chain remains unaccounted-for. The taxonomy parser
  that predates today's rebuild is a second confirmed case of an untraceable script — not
  recovered, rebuilt fresh instead (see `DomainMatchScriptsReview_2026-08-28.md`).
- **On "LH":** earlier documents referred to a collaborator, LH, holding prior published work. Skip
  is LH. Not an external dependency — the prior work is simply available, not awaited.
- **Domain-identifier convention (new, Aug 28):** all 9 Board Decision Taxonomy domains now have a
  canonical ASCII snake_case slug (e.g. `Corporate_Constitutional`) used for anything code-facing
  (matching, joins, dictionary keys, LLM enum), with the original human-readable heading carried
  separately as `domain_display` for prose/chart/publication output only. Generated once in
  `taxonomy_parse_v2.R`; never hand-retype a domain identifier into another file — copy it from
  `board_taxonomy_reference.rds`'s `domain` column.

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

**August 28, 2026 session — new parser (`taxonomy_parse_v2.R`) and two revised scripts
(`step0_extract_structure_REVISED.R`, `step2_domain_match_poc_REVISED.R`) delivered as downloads;
`PROJECT_STATE.md` and `MINUTES_STATE.md` updated; new standalone review doc
(`DomainMatchScriptsReview_2026-08-28.md`) not yet a tracked project document.**

- [ ] Write the session summary to `docs/SessionSummaries/SessionSummary2026-08-28.md`
- [ ] Adopt the three delivered script files into `E:/HospitalIntelligenceR/roles/minutes/`,
      replacing the pre-review copies — **not yet confirmed done**
- [ ] Re-run `taxonomy_parse_v2.R` against the authoritative saved repo copy of the v2 markdown
      (today's test run used the project-knowledge draft copy only) — **not yet done**
- [ ] Save `BoardDecisionTaxonomy_v2_DRAFT.md` into the repo (replacing v1) and re-upload to project
      knowledge — **still not done, carried forward from Aug 27**
- [ ] Save `DomainMatchScriptsReview_2026-08-28.md` into the repo and re-upload to project knowledge
- [ ] Update `MINUTES_STATE.md`'s Domain-Match Funnel section with today's resolution — **done**
- [ ] Update this file (`PROJECT_STATE.md`) — overwrite, dashboard only — **done**
- [ ] Confirm physical TestCode migration into `E:/HospitalIntelligenceR/roles/minutes/` per the
      Migration Document — **not confirmed done, carried forward from Aug 27**
- [ ] Review/adjust `Community_Relations_Partnerships`'s proposed `DOMAIN_KEYWORDS` entries against
      real corpus examples before trusting its `domain_hint` coverage numbers
- [ ] Archive dated copies of `MINUTES_STATE.md` and `PROJECT_STATE.md` to Obsidian
- [ ] Commit today's files to GitHub
- [ ] Re-upload `MINUTES_STATE.md` and `PROJECT_STATE.md` to project knowledge
- [x] Confirm `hospital_registry.yaml` is closed in RStudio before any patch run *(N/A — no scripts
      run against it this session)*
- [x] Confirm `TEST_FAC` / `TARGET_FAC` / `TEST_FILENAME` are `NULL` in any script queued for a batch
      run *(N/A — no batch scripts run this session)*
- [ ] Review the three-document close-out process itself, originally due Sunday August 8, 2026
      (deferred from August 1) — **overdue by a full session now; flag again for the next session
      regardless of today's other work.**
