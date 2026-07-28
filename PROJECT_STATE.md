---
project: HospitalIntelligenceR
type: project-state
date: 2026-07-28
---

# PROJECT_STATE.md

**HospitalIntelligenceR — Dashboard**
*Last Updated: July 28, 2026*

> **What This File Is.** A short, always-read-in-full dashboard: what's true right now, and what
> happens next. Detail belongs in per-workstream state files (`MINUTES_STATE.md`, etc.), not here.
> If this file starts growing past a page or two again, split more detail out — don't let it
> re-absorb narrative. Overwrite each session; GitHub keeps the history.
>
> **What Changed July 25, 2026.** This file was previously a single ~820-line document holding
> both dashboard content and full workstream narrative. It became too large for reliable full reads
> at the start of a new thread (silent truncation past ~16k characters), which risked stale or
> partial context going undetected. Split into this dashboard plus workstream-specific state files.
> `MINUTES_STATE.md` is the first of these, holding everything the board minutes workstream needs.
>
> **Reminder.** The three-document close-out process introduced July 25–26 (this file,
> `MINUTES_STATE.md`, dated session summaries) is itself due for review Sunday, August 1, 2026 —
> see `Project_monitoring_issues.md` for the running issues list to check it against.
>
> **Where This File Lives.** Project root, `E:/HospitalIntelligenceR/PROJECT_STATE.md`, beside
> `CLAUDE_WORKING_PREFERENCES.md`, `DATA_GOVERNANCE.md`, and workstream state files under their
> respective `roles/<workstream>/` folders. Tracked in git.

---

## Next Session — Start Here

**Geraldton (FAC 662) is fully prepped and dated — merge into the corpus is the only remaining
step.** July 28 session took this from "not yet built" all the way through fetch, classification,
manual review, OCR recovery, a duplicate-scrape discovery, and date-extraction cleanup (including
one manual date override). Nothing has touched `minutes_index.csv`, `minutes_dedup_final.rds`, or
`minutes_dedup_marked.rds` yet — that's the top task for next session:

1. Populate `doc_date` for 90 ready-to-merge rows using the standard filename-regex convention
   (mostly `NA` expected — confirmed acceptable, matches existing legacy coverage pattern).
2. Append 90 rows to `minutes_index.csv` and `minutes_dedup_final.rds`; append 91 rows (90 + one
   documented dropped duplicate) to `minutes_dedup_marked.rds` — schemas for all three confirmed
   this session, not guessed at.
3. Append directly, following the Kingston precedent — do not re-run the full dedup resolver.
4. **FAC 662 closes** once this is done.

Read from `roles/minutes/outputs/geraldton_dated_candidates_corrected.rds` (the 90) and
`geraldton_dropped_duplicate_row.rds` (the 1 drop). Full step-by-step detail, confirmed schemas, and
every decision made along the way are in `roles/minutes/MINUTES_STATE.md`'s FAC 662 section.

**Lakeridge (952) remains untouched** — separate, unrelated problem (dead registry URL + a broken
-link bug on the hospital's own site template), not part of this session's work.

---

## Active Workstreams

| Workstream | State File | Status |
|---|---|---|
| Board Minutes | `roles/minutes/MINUTES_STATE.md` | Geraldton (662) prepped and dated, merge pending (top priority); Lakeridge (952) still open; partnership dedup closed July 27 |
| Strategic Plans | *(not yet split out)* | Draft 7 in external review; not blocked by pipeline work |
| Governance Partnership Curation | *(tracked in MINUTES_STATE.md)* | Closed July 27; methodology write-up still pending |
| HIT Analytics | *(not yet split out)* | Dormant; `hit_02_strategy_join.R` and downstream in queue |
| Foundational Documents Role | *(not yet split out)* | Not yet built; gates Paper 3 |
| CIHI Role | *(not yet split out)* | Not yet built; gates Paper 5, heaviest lift |

*Workstream state files are created lazily — only split out once a workstream's detail starts
crowding this dashboard, the way it happened organically with minutes.*

---

## Five-Paper Roadmap (settled order, unchanged)

1. **Ontario Hospital Strategic Plans** — Draft 7 in external review
2. **Strategy and Board Decisions** — needs minutes analytical master finalized + W6A/W6B linkage
3. **MVV, Strategy, and the Board** — gated on foundational documents role (not yet built)
4. **Executive Turnover in Ontario Hospitals** — gated on integration into HospitalIntelligenceR scheme
5. **Do Board Decisions Drive Financial or Quality Change** — gated on CIHI role (not yet built), heaviest lift

---

## Environment Quick Reference

- **Project root:** `E:/HospitalIntelligenceR/`
- **Registry:** `E:/HospitalIntelligenceR/registry/hospital_registry.yaml` — 138 hospitals, always
  this explicit path in scripts. Close in RStudio before any patch script runs. FAC 952's
  `minutes_url` is known-dead and still needs correcting (see `MINUTES_STATE.md`).
- **Legacy source material:** `E:\Governancefiles` — the origin of the legacy corpus; also home to
  the board-foci taxonomy and NRC EmoLex lexicons (Skip's own prior published work — see note below).
- **Standing governance documents:** project root — `PROJECT_STATE.md` (this file),
  `CLAUDE_WORKING_PREFERENCES.md`, `DATA_GOVERNANCE.md`.
- **Session summaries:** `docs/SessionSummaries/SessionSummary[YYYY-MM-DD].md`.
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

---

## Session-End Checklist

- [x] Write the session summary to `docs/SessionSummaries/SessionSummary[YYY-MM-DD].md` — **first**
- [x] Update the relevant workstream state file(s) (e.g. `MINUTES_STATE.md`) — **second**
- [x] Update this file (`PROJECT_STATE.md`) — overwrite, dashboard only — **last**
- [x] Archive dated copies of all updated state files to Obsidian
- [x] Commit everything to GitHub — confirm all state files are actually tracked
- [x] Re-upload `PROJECT_STATE.md` **and** any updated workstream state file(s) to project knowledge
- [x] Re-upload `hospital_registry.yaml` to project knowledge when it changes locally
- [x] Confirm `hospital_registry.yaml` is closed in RStudio before any patch run
- [x] Confirm `TEST_FAC` / `TARGET_FAC` / `TEST_FILENAME` are `NULL` in any script queued for a batch run
- [x] Review the three-document close-out process itself, due Sunday August 1, 2026
