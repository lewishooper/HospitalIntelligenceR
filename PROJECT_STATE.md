---
project: HospitalIntelligenceR
type: project-state
date: 2026-09-01
---

# PROJECT_STATE.md

**HospitalIntelligenceR — Dashboard**
*Last Updated: September 1, 2026*

> **What This File Is.** A short, always-read-in-full dashboard: what's true right now, and what
> happens next. Read automatically on the first message of every new thread (Section 11 of
> `CLAUDE_WORKING_PREFERENCES.md`), regardless of whether that opening message is generic or already
> names a specific task. Detail belongs in per-workstream state files (`MINUTES_STATE.md`, etc.), not
> here. Overwrite each session — GitHub keeps the history, and full session-by-session narrative
> lives in `docs/SessionSummaries/`, not in a stack of dated blocks here.
>
> **Regenerated September 1, 2026** — this file (and `MINUTES_STATE.md`) had accumulated several
> sessions' worth of dated "What Changed" blocks that mostly restated the same events already
> described elsewhere in the file, growing rather than staying current. Consolidated into the
> current-state sections below; the removed narrative isn't lost, it lives in the dated session
> summaries listed under Environment Quick Reference. Going forward, new work should update the
> relevant section in place rather than prepend another dated block.

---

## Current State — Domain-Match Funnel (most active workstream)

The Board Decision Taxonomy is at **v3, 43 specific items across 10 domains** (Governance &
Compliance retired and split into standalone **Compliance** (3 items) and **Oversight** (5 items);
Board self-evaluation moved Compliance → Oversight; In-Camera / Closed Meeting session moved to
Procedural Markers; "Board meeting minutes" removed from Compliance today as a procedural duplicate
of the existing Prior Minutes Approval marker). Document:
`Ontario_Hospital_Board_Decision_Taxonomy_v3_DRAFT.md`. Full history of how it got here:
`SessionSummary2026-08-27.md` (v2 drafted), `SessionSummary2026-08-28.md` (v2 re-parsed, signed off),
`SessionSummary2026-08-31.md` (v3 redesign, path fixes), `SessionSummary2026-09-01.md` (multi-domain
build, this taxonomy trim).

**Scripts, current inventory** (all in `E:/HospitalIntelligenceR/roles/minutes/scripts`, outputs in
`E:/HospitalIntelligenceR/roles/minutes/outputs`, no `here()` dependency, no `data/` folder):
- `taxonomy_parse_v2.R` — parses the taxonomy doc into `board_taxonomy_reference.rds`. **Updated
  today for the 43-item count, not yet re-run** — the `.rds` on disk may still reflect the 44-item
  (pre-trim) version.
- `step0_extract_structure_REVISED.R` — Stage 0 deterministic extraction; procedural exclusion,
  domain_hint keyword dictionary.
- `step0_batch_run.R` — batch Stage 0 runner across the ~1000-meeting sample.
- `step2_classify_core.R` (**new today**) — shared Stage 2 classification logic (system prompt,
  output schema, `classify_unit()`), sourced by both scripts below so they can't drift on how a unit
  actually gets classified.
- `step2_domain_match_poc_REVISED.R` — the sample-based coverage/agreement test. **Rewritten today**
  for multi-domain output and the real folder paths; not yet re-run since the rewrite.
- `get_meeting_fulltext.R` (**new today**) — helper: `meeting_id` → full text + metadata. Handles
  same-day AGM stacks (a `meeting_id` can legitimately resolve to more than one document).
- `step2_review_single_meeting.R` (**new today**) — helper: given a `meeting_id`, runs Stage 0 +
  Stage 2 against every unit in that meeting (not the sample), for full-context review.

**Multi-domain output (Workstream B) is now built**, not just cleared to start: Coding Rule 2 (up to
2 domains per unit, from real content, capped and guarded) is implemented as one LLM call returning
an array of 1-2 domain matches, represented downstream as **multiple rows** (`domain_rank` 1/2) per
Skip's direction — matches how Paper 2's domain-level aggregation will actually use this data, and
extends the project's existing precedent that `unit_id` is not a unique key on its own.

**Workstream C (Coding Rules quoted verbatim into the Stage 2 prompt) is partially done:** Rule 2
is quoted into `step2_classify_core.R`'s system prompt. Rule 3 (procedural marker rule) doesn't need
prompt text — procedural units are never sent to the LLM at all. **Rule 1 (committee-minutes-receipt)
is NOT yet in the prompt** — worth a decision before the next real batch run, since that's exactly
the kind of judgment call a local model won't infer unprompted.

**Workstream A's sign-off gate is still open for v3.** The Aug 28 sign-off was against v2's 9-domain
structure and doesn't carry forward — a fresh review against real flagged sample rows, now against
the 43-item/10-domain structure, is the real quality gate before trusting Stage 2 output at scale.

Full detail: `MINUTES_STATE.md`'s "Domain-Match Funnel" section.

---

## Current State — Board Minutes Corpus

`minutes_analytical_master.rds`: **3,510 rows**, Kingston (FAC 978) and Geraldton (FAC 662) both
included, rebuilt August 2, 2026. W1 (Corpus Demographics / descriptive review) is built. Lakeridge
(FAC 952) is still an open gap — no pre-2024 minutes located, registry's stored URL is dead. Kingston's
`corpus`-column NA gap is patched downstream, root cause still not found upstream. Full detail:
`MINUTES_STATE.md`.

---

## Next Session — Start Here

1. **Re-run `taxonomy_parse_v2.R` against the 43-item v3 taxonomy** (today's Board meeting minutes
   removal) — `board_taxonomy_reference.rds` needs to reflect 43 items before any Stage 2 script is
   trusted against it.
2. **Re-run `step2_domain_match_poc_REVISED.R`'s 100-unit sample test** against the rebuilt
   multi-domain schema and the real folder paths — first real read on how often Coding Rule 2 fires
   in practice, and whether the new prompt/schema hold up even at this small scale.
3. **Test the two new helpers against a real `meeting_id`** — `get_meeting_fulltext()` and
   `review_meeting()` haven't been run against live data yet.
4. **Fresh Workstream A sign-off against v3's 43-item/10-domain structure.** Does not carry forward
   from the Aug 28 (v2) sign-off.
5. **Decide whether to add Coding Rule 1 (committee-minutes-receipt) to the Stage 2 prompt** —
   flagged, not done, during today's build.
6. **Validate `DOMAIN_KEYWORDS`'s proposed entries against real corpus text** — the Compliance/
   Oversight split, `PHIPA`/`OHSA`/`MANDATED COMPLIANCE`, and the `ONTARIO HEALTH`/`LHIN`/`MINISTRY
   OF HEALTH`/`MOH` move are all still unvalidated. Also resolve the dropped bare `"GOVERNANCE"`
   keyword (Skip's call) and check `"MOH"`'s substring-collision risk.
7. **Re-upload the taxonomy doc to project knowledge** — still only a draft filename; Open Flag #7
   (possible retitle) unresolved.
8. **Confirm the superseded two-pass TestCode files were archived** under
   `archive/two_pass_superseded/` and committed.
9. **Lakeridge (952) — still no word.** Correct live page:
   `lh.ca/about-us/leadership-team/board-of-trustees/board-agendas-and-board-minutes/`. Any
   full-corpus Stage 2 run should wait for the master rebuild this will trigger.
10. **Review the three-document close-out process itself** — originally due August 8, now overdue by
    several full sessions. See `Project_monitoring_issues.md`.
11. **This session's housekeeping** — session summary, GitHub commit, Obsidian archive, project
    knowledge re-upload. See Session-End Checklist below.

---

## Active Workstreams

| Workstream | State File | Status |
|---|---|---|
| Board Minutes (corpus) | `roles/minutes/MINUTES_STATE.md` | `minutes_analytical_master.rds` current (3,510 rows); W1 built; Lakeridge (952) open |
| Domain-Match Funnel (Board Decision Taxonomy) | `roles/minutes/MINUTES_STATE.md` (Domain-Match Funnel section) | v3 taxonomy, 43 items/10 domains; multi-domain output built; Workstream A gate NOT yet closed for v3; taxonomy parser and Stage 2 POC both edited today, neither re-run yet |
| Strategic Plans | *(not yet split out)* | Draft 7 in external review; not blocked by pipeline work |
| Governance Partnership Curation | *(tracked in MINUTES_STATE.md)* | Closed July 27; methodology write-up still pending |
| HIT Analytics | *(not yet split out)* | Dormant; `hit_02_strategy_join.R` and downstream in queue |
| Foundational Documents Role | *(not yet built)* | Gates Paper 3 |
| CIHI Role | *(not yet built)* | Gates Paper 5, heaviest lift |
| Project Process / Documentation | *(tracked in `Project_monitoring_issues.md`)* | Three-document close-out review overdue, now several sessions past deadline |

*Workstream state files are created lazily — only split out once a workstream's detail starts
crowding this dashboard, the way it happened organically with minutes.*

---

## Five-Paper Roadmap (settled order, unchanged)

1. **Ontario Hospital Strategic Plans** — Draft 7 in external review
2. **Strategy and Board Decisions** — needs W6A/W6B linkage; minutes analytical master current
   (3,510 rows). Domain-Match Funnel's roadmap placement (Paper 2 addition vs. standalone) is still
   an open cross-workstream question.
3. **MVV, Strategy, and the Board** — gated on foundational documents role (not yet built)
4. **Executive Turnover in Ontario Hospitals** — gated on integration into HospitalIntelligenceR scheme
5. **Do Board Decisions Drive Financial or Quality Change** — gated on CIHI role (not yet built),
   heaviest lift

*Note: `minutes_analytical_master_gov_v2.rds` (the partnership-governance variant, also needed for
Paper 2) has NOT been rebuilt — only the base `minutes_analytical_master.rds` was rebuilt August 2.
Confirm whether `_gov_v2` needs the same treatment before Paper 2 work resumes.*

---

## Environment Quick Reference

- **Project root:** `E:/HospitalIntelligenceR/`
- **Registry:** `E:/HospitalIntelligenceR/registry/hospital_registry.yaml` — 138 hospitals, always
  this explicit path in scripts. Close in RStudio before any patch script runs. FAC 952's
  `minutes_url` is known-dead and still needs correcting.
- **Legacy source material:** `E:\Governancefiles` — origin of the legacy corpus; also home to the
  board-foci taxonomy and NRC EmoLex lexicons (Skip's own prior published work; Skip is LH).
- **Standing governance documents:** project root — `PROJECT_STATE.md` (this file),
  `CLAUDE_WORKING_PREFERENCES.md`, `DATA_GOVERNANCE.md`, `Project_monitoring_issues.md`.
- **Session summaries:** `docs/SessionSummaries/SessionSummary[YYYY-MM-DD].md`. Live in
  Obsidian/GitHub/local, not project knowledge — this file, not a session-summary search, is the
  actual thread-startup mechanism. Written so far: `SessionSummary2026-08-02.md`,
  `SessionSummary2026-08-27.md`, `SessionSummary2026-08-28.md`, `SessionSummary2026-08-31.md`,
  `SessionSummary2026-09-01.md`.
- **File inventory / gap-hunt:** `FILE_INVENTORY_CHECK.md` — working checklist for reconciling
  project knowledge against the local repo after a suspected purge. Two recoveries confirmed
  (`minutes_analytical_master.R`; the pre-v2 taxonomy parser was untraceable and rebuilt fresh
  instead of recovered). Kingston/Geraldton/partnership-dedup script chain still unaccounted-for.
- **Domain-identifier convention:** all 10 Board Decision Taxonomy domains have a canonical ASCII
  snake_case slug (e.g. `Corporate_Constitutional`, `Compliance`, `Oversight`) used for anything
  code-facing (matching, joins, dictionary keys, LLM enum), with the human-readable heading carried
  separately as `domain_display` for prose/chart/publication use only. Generated once in
  `taxonomy_parse_v2.R` — never hand-retype a domain identifier, copy it from
  `board_taxonomy_reference.rds`'s `domain` column.
- **Minutes-role folder structure:** scripts in `E:/HospitalIntelligenceR/roles/minutes/scripts`;
  outputs (final and intermediate) in `E:/HospitalIntelligenceR/roles/minutes/outputs`, with
  intermediate/working files in an `outputs/working` subfolder. No top-level `data/` folder, no
  top-level `working/` folder. No script in this role depends on the `here` package.
- **`meeting_id` format:** `FAC_YYYY-MM-DD` (e.g. `952_2021-09-16`), FAC zero-padded to 3 digits. Not
  guaranteed unique — same-day AGM stacks can produce more than one document per `meeting_id`
  (Standing Dedup Design, see `MINUTES_STATE.md`); `get_meeting_fulltext.R` surfaces this rather than
  silently picking one.

---

## Cross-Workstream Open Questions

*(Workstream-specific open questions now live in that workstream's state file.)*

| Question | Affects |
|---|---|
| Domain stop-word list — match the prior project exactly? | W2, W3, W5 |
| Semantic similarity toolchain for W6B Tier 2? | W6B |
| Model selection for bulk LLM passes (RTX 3090, 24GB, installed) | W3, W4, W5 — head-to-head accuracy test on hand-coded validation sample recommended before committing; version-lock model tag and quantization for methods section |
| Canonical folder for standards documents (`figure_standards.md`, `style_guide.md`, etc.) | Cross-reference paths across all docs |
| Where does "quantify board effort via domain × action-type × authority-tier" fit the five-paper roadmap — Paper 2 addition, new analytics-menu item, or standalone? | Board Minutes, Paper 2 |
| Should Coding Rule 1 (committee-minutes-receipt) be added to the Stage 2 prompt now, or deferred? | Domain-Match Funnel |

---

## Session-End Checklist

**September 1, 2026 session — Stage 2 multi-domain output built (Coding Rule 2 implemented as a
one-call, up-to-2-domain schema, represented as rows via `domain_rank`); shared classification logic
split into `step2_classify_core.R` so the sample test and a new single-meeting review tool can't
drift; two new helper scripts (`get_meeting_fulltext.R`, `step2_review_single_meeting.R`) built;
"Board meeting minutes" removed from the taxonomy's Compliance domain as a procedural duplicate
(43 items now, was 44); `step2_domain_match_poc_REVISED.R` and `taxonomy_parse_v2.R` updated
accordingly; `PROJECT_STATE.md` and `MINUTES_STATE.md` regenerated to remove accumulated redundancy;
new session summary written.**

- [x] Write the session summary to `docs/SessionSummaries/SessionSummary2026-09-01.md`
- [ ] Adopt today's delivered files into `E:/HospitalIntelligenceR/roles/minutes/scripts` —
      **delivered as downloads, not yet confirmed adopted**: `step2_classify_core.R` (new),
      `step2_domain_match_poc_REVISED.R` (rewritten), `get_meeting_fulltext.R` (new),
      `step2_review_single_meeting.R` (new), `taxonomy_parse_v2.R` (43-item check),
      `Ontario_Hospital_Board_Decision_Taxonomy_v3_DRAFT.md` (Board meeting minutes removed)
- [ ] Re-run `taxonomy_parse_v2.R` against the 43-item taxonomy — **not yet done**
- [ ] Re-run `step2_domain_match_poc_REVISED.R`'s 100-unit sample test — **not yet done**
- [ ] Test `get_meeting_fulltext.R` / `step2_review_single_meeting.R` against a real `meeting_id` —
      **not yet done**
- [ ] Fresh Workstream A sign-off against v3's 43-item structure — **not yet done**
- [ ] Decide on Coding Rule 1 in the Stage 2 prompt — **not yet decided**
- [ ] Review/validate `DOMAIN_KEYWORDS` against real corpus examples — **not yet done**
- [ ] Re-upload the taxonomy doc to project knowledge — **still not done**
- [x] Regenerate `MINUTES_STATE.md`'s Domain-Match Funnel section and Open Items, removing
      accumulated dated-update redundancy
- [x] Regenerate this file (`PROJECT_STATE.md`) — full rewrite, dashboard only
- [ ] Confirm the superseded two-pass TestCode files were archived under
      `archive/two_pass_superseded/` — **not separately confirmed**
- [ ] Archive dated copies of `MINUTES_STATE.md` and `PROJECT_STATE.md` to Obsidian
- [ ] Commit today's files to GitHub
- [ ] Re-upload `MINUTES_STATE.md` and `PROJECT_STATE.md` to project knowledge
- [x] Confirm `hospital_registry.yaml` is closed in RStudio before any patch run *(N/A — no scripts
      run against it this session)*
- [x] Confirm `TEST_FAC` / `TARGET_FAC` / `TEST_FILENAME` are `NULL` in any script queued for a batch
      run *(N/A — no batch run executed this session, only design/build work)*
- [ ] Review the three-document close-out process itself, originally due August 8, 2026 — **overdue
      by several full sessions now; flag again next session regardless of other work.**
