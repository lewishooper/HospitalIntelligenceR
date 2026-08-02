---
project: HospitalIntelligenceR
type: project-state
date: 2026-07-29
---

# PROJECT_STATE.md

**HospitalIntelligenceR — Dashboard**
*Last Updated: July 29, 2026*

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
> **What Changed July 29, 2026.** Geraldton (FAC 662) merge completed and closed. Separately, while
> confirming Geraldton's pre-merge baseline counts, found that FAC 978 (Kingston) had been carrying
> 34 duplicate current-side rows and 22 duplicate dropped-row audit entries since its July 23-25
> close-out — diagnosed and fixed the same session. Neither issue is still open; both are detailed
> in `MINUTES_STATE.md`. **Lakeridge (952) is now the next active task.** Session housekeeping
> (summary doc, GitHub commit, Obsidian archive) has NOT been done yet as of this write — see the
> checklist at the bottom, left honestly unchecked, since the session may resume later today.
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

**Both Geraldton (FAC 662) and the Kingston (FAC 978) duplicate-row bug are closed. Lakeridge (952)
is next up — nothing else is blocking it.**

1. **Lakeridge (952)** — registry's stored `minutes_url` is dead (confirmed HTTP 404); the correct
   live page is `lh.ca/about-us/leadership-team/board-of-trustees/board-agendas-and-board-minutes/`.
   On that page: 4 working PDFs (matches the 4 currently in the corpus), 10 more entries with
   broken Umbraco CMS macro hrefs (may be a bug in Lakeridge's own site template, not yet confirmed
   whether broken on the live site too), and nothing older than January 2024 in any form. Full
   detail in `MINUTES_STATE.md`'s Lakeridge section.

2. **One loose end from the Geraldton close-out, not yet resolved:** the merge appended to
   `minutes_index.csv`, `minutes_dedup_final.rds`, and `minutes_dedup_marked.rds`, but **not** to
   `minutes_current_dated.rds` (unlike Kingston's merge, which touched all three plus that file).
   `minutes_current_dated.rds` is still sitting at its post-Kingston count (2,098) without
   Geraldton's 90 documents. Worth confirming whether anything downstream reads that file directly
   before deciding whether this needs a fix. See `MINUTES_STATE.md`, Corpus State section.

3. **The Kingston duplicate-row bug's root cause was never identified.** Not blocking — the row
   counts are corrected (`minutes_dedup_final.rds` 3,510 / `minutes_dedup_marked.rds` 3,950, both
   confirmed) — but worth a look at git history on those two files at some point, in case whatever
   caused it could recur. Full diagnostic detail in `MINUTES_STATE.md`'s FAC 978 addendum.

4. **Session housekeeping for today's work is NOT done yet** — no session summary written, nothing
   committed to GitHub, no Obsidian archive. If picking this up later today, that's still pending;
   if starting genuinely fresh next session, do it before moving on to Lakeridge.

Full step-by-step detail for everything above — the Kingston diagnostic/fix scripts, the Geraldton
merge script's three rounds of debugging, confirmed schemas, every decision made along the way — is
in `roles/minutes/MINUTES_STATE.md`.

---

## Active Workstreams

| Workstream | State File | Status |
|---|---|---|
| Board Minutes | `roles/minutes/MINUTES_STATE.md` | Geraldton (662) CLOSED; Kingston (978) duplicate-row bug found and fixed; Lakeridge (952) next up; partnership dedup closed July 27 |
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

*Note: `minutes_analytical_master.rds` and `minutes_analytical_master_gov_v2.rds` (needed for Paper
2) are still on their original pre-Kingston 3,386-row base — never rebuilt to include Kingston or
Geraldton. When that rebuild happens, source from the now-corrected `minutes_dedup_final.rds`
(3,510 rows) so the Kingston duplicate-row bug doesn't get reintroduced. See `MINUTES_STATE.md` Open
Items.*

---

## Environment Quick Reference

- **Project root:** `E:/HospitalIntelligenceR/`
- **Registry:** `E:/HospitalIntelligenceR/registry/hospital_registry.yaml` — 138 hospitals, always
  this explicit path in scripts. Close in RStudio before any patch script runs. FAC 952's
  `minutes_url` is known-dead and still needs correcting (see `MINUTES_STATE.md`) — top task for
  the Lakeridge work.
- **Legacy source material:** `E:\Governancefiles` — the origin of the legacy corpus; also home to
  the board-foci taxonomy and NRC EmoLex lexicons (Skip's own prior published work — see note below).
- **Standing governance documents:** project root — `PROJECT_STATE.md` (this file),
  `CLAUDE_WORKING_PREFERENCES.md`, `DATA_GOVERNANCE.md`.
- **Session summaries:** `docs/SessionSummaries/SessionSummary[YYYY-MM-DD].md`. **None written for
  July 28 or July 29 yet — still pending.**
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

*(Left honestly unchecked below — none of this has been done yet for today's work. If the session
resumes later today, do this before moving on to Lakeridge; if it doesn't, do it first thing next
time before anything else.)*

- [ ] Write the session summary to `docs/SessionSummaries/SessionSummary[YYYY-MM-DD].md` — **first**
- [ ] Update the relevant workstream state file(s) (e.g. `MINUTES_STATE.md`) — **second** *(this one
      IS done — `MINUTES_STATE.md` was rewritten this session; the checkbox stays unchecked here
      only because the summary-first ordering wasn't followed)*
- [x] Update this file (`PROJECT_STATE.md`) — overwrite, dashboard only — **last**
- [ ] Archive dated copies of all updated state files to Obsidian
- [ ] Commit everything to GitHub — confirm all state files are actually tracked
- [ ] Re-upload `PROJECT_STATE.md` **and** any updated workstream state file(s) to project knowledge
- [ ] Re-upload `hospital_registry.yaml` to project knowledge when it changes locally *(not changed
      this session — N/A)*
- [ ] Confirm `hospital_registry.yaml` is closed in RStudio before any patch run
- [ ] Confirm `TEST_FAC` / `TARGET_FAC` / `TEST_FILENAME` are `NULL` in any script queued for a batch run
- [ ] Review the three-document close-out process itself, due Sunday August 1, 2026
