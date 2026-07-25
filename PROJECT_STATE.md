---
project: HospitalIntelligenceR
type: project-state
date: 2026-07-25
---

# PROJECT_STATE.md

**HospitalIntelligenceR — Dashboard**
*Last Updated: July 25, 2026*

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
> **Where This File Lives.** Project root, `E:/HospitalIntelligenceR/PROJECT_STATE.md`, beside
> `CLAUDE_WORKING_PREFERENCES.md`, `DATA_GOVERNANCE.md`, and workstream state files under their
> respective `roles/<workstream>/` folders. Tracked in git.

---

## Next Session — Start Here

**Kingston (FAC 978) is closed.** Full detail in `roles/minutes/MINUTES_STATE.md`.

1. **Lakeridge (952) and Geraldton (662) web-scrape coverage gap.** Both hospitals have
   substantially more minutes listed on their public sites than the crawler captured. Not yet
   diagnosed as a crawl-coverage bug (`crawler.R`/`fetcher.r`, possibly a `classify_link()`
   exclusion issue similar to the Kingston "agenda" keyword bug) vs. a downstream
   classification/`corpus_include` filtering issue. Start with a direct comparison: what's listed
   on each hospital's minutes page vs. what's in the registry/index for that FAC.
2. Governance partnership curation still pending, untouched since July 22 —
   `minutes_partner_04_apply_detector4_confirmations.R` not confirmed run; `governance_membership.csv`
   not updated with Detector 4 confirmations (GG_002, GG_003 at valid_from 2017-01-01, GG_006,
   GG_011, GG_012). See `MINUTES_STATE.md` for full context.

---

## Active Workstreams

| Workstream | State File | Status |
|---|---|---|
| Board Minutes | `roles/minutes/MINUTES_STATE.md` | FAC 978 closed; Lakeridge/Geraldton scrape gap open |
| Strategic Plans | *(not yet split out)* | Draft 7 in external review; not blocked by pipeline work |
| Governance Partnership Curation | *(tracked in MINUTES_STATE.md for now)* | Pending since July 22 |
| HIT Analytics | *(not yet split out)* | Dormant; `hit_02_strategy_join.R` and downstream in queue |
| Foundational Documents Role | *(not yet split out)* | Not yet built; gates Paper 3 |
| CIHI Role | *(not yet split out)* | Not yet built; gates Paper 5, heaviest lift |

*Workstream state files are created lazily — only split out once a workstream's detail starts
crowding this dashboard, the way it happened organically with minutes.*

---

## Five-Paper Roadmap (settled order, unchanged)

1. **Ontario Hospital Strategic Plans** — Draft 7 in external review
2. **Strategy and Board Decisions** — needs minutes analytical master + W6A/W6B linkage
3. **MVV, Strategy, and the Board** — gated on foundational documents role (not yet built)
4. **Executive Turnover in Ontario Hospitals** — gated on integration into HospitalIntelligenceR scheme
5. **Do Board Decisions Drive Financial or Quality Change** — gated on CIHI role (not yet built), heaviest lift

---

## Environment Quick Reference

- **Project root:** `E:/HospitalIntelligenceR/`
- **Registry:** `E:/HospitalIntelligenceR/registry/hospital_registry.yaml` — 138 hospitals, always
  this explicit path in scripts. Close in RStudio before any patch script runs.
- **Legacy source material:** `E:\Governancefiles` — the origin of the legacy corpus; also home to
  the board-foci taxonomy and NRC EmoLex lexicons (Skip's own prior published work — see note below).
- **Standing governance documents:** project root — `PROJECT_STATE.md` (this file),
  `CLAUDE_WORKING_PREFERENCES.md`, `DATA_GOVERNANCE.md`.
- **Session summaries:** `docs/SessionSummaries/SessionSummary[MonthDDYYYY].md`.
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

- [ ] Write the session summary to `docs/SessionSummaries/SessionSummary[MonthDDYYYY].md` — **first**
- [ ] Update the relevant workstream state file(s) (e.g. `MINUTES_STATE.md`) — **second**
- [ ] Update this file (`PROJECT_STATE.md`) — overwrite, dashboard only — **last**
- [ ] Archive dated copies of all updated state files to Obsidian
- [ ] Commit everything to GitHub — confirm all state files are actually tracked
- [ ] Re-upload `PROJECT_STATE.md` **and** any updated workstream state file(s) to project knowledge
- [ ] Re-upload `hospital_registry.yaml` to project knowledge when it changes locally
- [ ] Confirm `hospital_registry.yaml` is closed in RStudio before any patch run
- [ ] Confirm `TEST_FAC` / `TARGET_FAC` / `TEST_FILENAME` are `NULL` in any script queued for a batch run
