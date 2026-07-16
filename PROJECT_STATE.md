# PROJECT_STATE.md

**HospitalIntelligenceR — Current State**
*Last Updated: July 14, 2026*

> **What This File Is.** The single rolling state document for HospitalIntelligenceR. It replaces
> the ~50 session summaries formerly held in project knowledge. Those summaries are *history* and
> live in `docs/sessions/` in the repository. This file is *state* — what is true right now, what
> was decided and why, and what happens next. Overwrite it each session; GitHub keeps the history.
>
> **What This File Is Not.** It is not a narrative of any given session. If you need to know what
> happened on a particular day, or trace the provenance of a decision, go to the repo.

---

## Next Session — Start Here

**Current Priority.** Ingest the 83 manually-assigned dates, then run dedup.

**First Action.** Confirm the manual review CSV is complete and ingest it:

```r
review <- readr::read_csv("roles/minutes/outputs/minutes_nodate_review.csv")
review |> dplyr::count(is.na(manual_date) | manual_date == "")
```

Then write the ingestion script — join on `fac + filename`, set `date_source = "manual"`, leave
blanks as `NA` with `date_source = "none"`.

**The CSV read-back rules are now standing** (see *Standing Engineering Principles* and
`DATA_GOVERNANCE.md`): declare `col_types` explicitly, FAC as `col_character()`, dates with an
explicit format, reconcile row count and FAC set before joining. This 83-row ingest is exactly the
operation those rules were written for.

**Watch Out For:**

- **The join key is `fac + filename`.** The current corpus has no `doc_id`. If either column was
  edited in Excel, the join silently drops rows. Check row counts on both sides.
- **Blank `manual_date` is a legitimate answer**, not a gap to fill. It means `NA`, `date_source
  = "none"`, `dedup_eligible = FALSE`. Do not backfill from the filename.
- **Do not widen the extraction window.** The 83 are *data* problems — typos, OCR damage, missing
  years, dropped table rows. Widening the net would not find these dates and would put every other
  document at risk of the previous-meeting trap.
- **`date_extract.R` is DONE at v6.** 888 is closed. No further tuning.
- **Neither corpus is deduplicated.** Both now carry real dates, so dedup is finally possible.

---

## Carry-Forward Register

| Item | Status | Notes |
|---|---|---|
| **Ingest 83 Manual Dates** | **Ready To Execute** | CSV out; Skip dating manually. Ingestion script sets `date_source = "manual"` |
| **Re-Check The 995 → 981 Collision Test** | **Ready To Execute** | The first check keyed on unreliable `legacy_date`. Re-run on `meeting_date` |
| **Dedup Pass** | **Ready To Execute — Design Locked** | Block on `fac + meeting_date`; confirm by fuzzy similarity on the normalized opening region. Both corpora now carry real dates |
| FAC 888 Stamped-Minutes Rule | **CLOSED** | v6 PASS 0. 13 legacy + 16 current documents. Validated by file review |
| Internal Date Extraction | **Substantially Complete** | 1,731/1,739 legacy; 1,981/2,064 current. The 83 are in manual review |
| Watch For Stamp-Dating At Other Hospitals | **CLOSED** | Measured across 3,803 documents. FAC 888 only. Not a general pattern |
| FAC 600 Registry Entry — `hospital_type`, `base_url`, `leadership_url` | Low Urgency | All flagged `needs_review = TRUE` |
| FAC 978 Kingston — 23 Legacy Docs Recovered | Future Workstream | The website extractor found the wrong minutes location; needs re-extraction |
| **LH Prior Corpus Decision** | **Pending — Gate** | **The only remaining gate** before `minutes_analytical_master.rds` |
| Model Selection For Bulk LLM Workstreams | Pending | RTX 3090 (24GB) in place. Unlocks 27–32B dense models at Q4 |

---

## Purpose And Framing

HospitalIntelligenceR is an R-based research and analytics platform aimed at **improving the
governance of Ontario hospitals**. It systematically collects and analyzes publicly available
governance material — board minutes, strategic plans, financial data — supported by MOH, CIHI,
and Ontario Health data.

Governance improvement is the animating purpose. All technical and architectural detail serves
that purpose and is framed accordingly. Skip is project lead and primary developer. LH is a
collaborator, author of prior published work on board governance using a 16-area board foci
taxonomy and NRC EmoLex sentiment analysis, and holder of archived R code and lexicons from
that earlier project.

---

## Publication Roadmap

The intended order of production. **Work not serving one of these is parked.**

| # | Paper | Gate |
|---|---|---|
| 1 | **Ontario Hospital Strategic Plans** | Draft 7, in external review. Awaiting comments. Not blocked by pipeline work — reviewer response runs in parallel |
| 2 | **Strategy And Board Decisions** | Needs `minutes_analytical_master.rds` + strategy linkage (W6A/W6B) |
| 3 | **MVV, Strategy, And The Board** | **GATED** — foundational documents role not built. Cheapest of the unbuilt roles; the scrape is close to strategy's |
| 4 | **Executive Turnover In Ontario Hospitals** | **NOT gated on extraction.** Extraction functions; ~8 months collected. Gated on *integration* into the scheme (FAC key, registry, provenance), then organize / validate / analyze |
| 5 | **Do Board Decisions Drive Financial Or Quality Change?** | **GATED** — CIHI role not built. Heaviest lift: an external source with its own identifiers, requiring a crosswalk to FAC |

**Current focus: complete minutes dedup → build `minutes_analytical_master.rds`.**

Papers 3–5 each require a data role that does not yet exist — they are gated on **role
construction**, not on analysis. Do not read them as *next up*.

**On the executives paper.** Do not rebuild the extractor. It works. The temptation on arrival
will be to rewrite it because it does not look like ours — resist it. Migrate the *data* into the
scheme; touch the extraction only if it is producing bad records. The turnover window keeps
growing while we work on papers 1–3, which is the argument for leaving executives at #4. ~8 months
is a short window for a low-frequency event; revisit the 4/5 order in a few months if needed.

**W1–W5 are exploratory and do not gate a paper.** The analytics workplan is a menu; this roadmap
is the order.

---

## Workstream Status

| Workstream | Status |
|---|---|
| **Strategic Plans Analytics** | Substantially complete. Scripts `00`–`04b` done. Publication draft (Draft 7) in external review. Paper targets September |
| **Board Minutes Pipeline** | Stage 1 and Stage 2 complete. **Dating complete on both corpora. Dedup is the active frontier** |
| **HIT Financial Analytics** | `hit_01`–`hit_03` built. Strategy–finance linkage complete, including a clean null result on FIN direction vs. financial trajectory. Paper targets October |
| **Foundational Documents** | Not started |
| **Executives** | Extraction functioning; ~8 months of data collected. **Not integrated** into the HospitalIntelligenceR scheme. Next phase is organize / validate / analyze — *not* extraction work. Do not rebuild the extractor |
| **Board Director Roles** | Not started |
| **CIHI** | Not started |

---

## Board Minutes — Corpus State

Both corpora now carry `meeting_date`, `date_source`, and `dedup_eligible`. **Neither is
deduplicated.** Consolidation to `COMMON_COLS` happens downstream of dedup, by design.

### Legacy — `minutes_legacy_final.rds`

**1,739 documents, 36 FACs, 2009-01-12 → 2022-12-15. 100% dedup-eligible.**

| `date_source` | n | % |
|---|---|---|
| `extracted` | 1,718 | 98.8 |
| `extracted_labelled` | 13 | 0.7 |
| `legacy` | 8 | 0.5 |

The 8 `legacy` documents are the ones hand-coded in the original project — typos and errors defeat
automated extraction. `legacy_date` is correct for all 8.

### Current — `minutes_current_dated.rds`

**2,064 documents, 57 FACs, 2011-05-18 → 2026-06-04. 96.0% dedup-eligible.**

| `date_source` | n | % |
|---|---|---|
| `extracted` | 1,965 | 95.2 |
| `extracted_labelled` | 16 | 0.8 |
| `none` | 83 | 4.0 |

Tiers: minutesonly 1,861 · summary 167 · prescreen 32 · remainder 4.

### The 83 Undated Documents — In Manual Review

Not random. Two Huron Health sites hold 34 (41%); two MICS Group sites add 14. A format signature.

| Cause | Example |
|---|---|
| Missing year in the text | FAC 936 London |
| Typo in the source document | `2020@March17` |
| OCR damage — superscript `th` read as `"` | breaks the date pattern |
| Extraction dropped the opening table row | FAC 655 / 663 Huron — the date is in the PDF, in a table |

**Manual, not automated.** Four failure modes across 83 documents is a week of regex chasing or
half a day of human reading. Exported via `minutes_export_nodate_review.R` to
`minutes_nodate_review.csv`. Blank `manual_date` means NA — a legitimate answer.

### Dedup Exposure — Measured, Not Assumed

| Finding | Value |
|---|---|
| Legacy docs in a colliding `fac + year` block | **319 (18.3%)** — hard upper bound |
| Legacy docs that are pure backfill (cannot be duplicates) | **1,420 (81.7%)** |
| Colliding blocks | 46, across 15 FACs |
| FACs in legacy only (recovered coverage) | **12 hospitals, 480 documents** |

**Verdict: MODERATE.** The overlap window is 2011–2022 — legacy ends 2022-12, current begins
2011-05. Several blocks show a *full annual meeting cycle* in both corpora for the same hospital
(592/2020, 940/2016–17, 723/2017, 647/2020): almost certainly the same meetings.

**Legacy recovers hospitals the current scrape cannot reach:** FAC 978 Kingston (23), 837 SickKids
(52), 930 Grand River (77), 606 Barrie (62), 947 UHN (17).

---

## Internal Date Extractor — v6, Done

`core/date_extract.R`. Six iterations, every change driven by measurement.

**Detection: 1,731 / 1,739 legacy (99.5%). Fuzzy 12/12 correct. Wide-window 31/31 correct.
Ambiguity surface 11.4%.**

### Pass Order (First Hit Wins)

| Pass | Scope | Flag |
|---|---|---|
| 0 | Labelled date — stamped documents only | `labelled_date` |
| 1 | Exact @ tight (300) — the safe, validated path | — |
| 2 | Fuzzy @ tight (300) — OCR damage recovery | `fuzzy_matched` |
| 3 | Exact @ wide (600) — long-letterhead rescue | `wide_window` |
| 4 | Fuzzy @ wide (600) | both |

Every pass beyond 1 is **strictly additive** — none can overwrite a match found by a safer pass,
and all are flagged so they can be isolated, audited, or excluded. `stamped_rule = FALSE`
reproduces v5 exactly.

### FAC 888 — Closed

Temiskaming publishes through a board portal that stamps three dates into the opening region:

```
Generated on: 2022-03-11 08:19:19   <- print stamp
...on Mar 1, 2022 these minutes were confirmed as presented.   <- CONFIRMATION meeting (later)
Date: Tuesday, January 25, 2022   <- THE MEETING
```

v5 demoted the ISO stamp (`prefer_written`), then took the first *written* date — landing on the
confirmation meeting, consistently 63–98 days late.

**The fix is positive identification, not disqualification.** The document asserts its own meeting
date, labelled `Date:`. Take the labelled one. Rejecting the other two by stamp vocabulary would
work, but depends on that vocabulary being exhaustive. The label does not.

**Gated on the signature, not on FAC.** A hardcoded `fac == "888"` silently stops working the day
Temiskaming changes portals, and silently does nothing if another hospital adopts the same one.

**Measured before built** (`minutes_stamp_scan.R`, 3,803 documents, both corpora):

- Full signature (print stamp **AND** confirmation sentence): **29 documents — FAC 888 only**
  (13 legacy, 16 current). All 29 carry an explicit `Date:` label.
- Confirmation language **alone**: 826 Kenora (28), 953 Sunnybrook (15), + 5 singletons — ordinary
  board language, no date caught inside it.
- Print stamp **alone**: 967 Cornwall (1).

888 has ~75 documents; only 29 carry the signature. **The gate is per-document, never
per-hospital.**

### `legacy_date` Is Not Ground Truth For 888

v5's header hypothesized that "legacy is RIGHT for 888." **False.**

| Doc | `legacy_date` | Document says | Verdict |
|---|---|---|---|
| 1538 | 2021-02-23 | `Date: Tuesday, February 23, 2021` | legacy right |
| 1540 | 2021-05-25 | `Date: Tuesday, April 27, 2021` | **legacy wrong** |
| 1548 | 2022-05-24 | `Date: Tuesday, April 26, 2022` | **legacy wrong** |

The old script fell into the same trap, on some documents and not others. 888 has no validation
set; v6 was validated by reading the 29 openings directly.

This does not demote `legacy_date` generally — it remains the fallback where nothing is
extractable, at 95.9% agreement with the extractor.

### Legacy Disagreements — 71, All Understood

| FAC | Hospital | n | Verdict |
|---|---|---|---|
| 723 | Matheson Bingham | 33 | Legacy wrong |
| 661 | Cambridge Memorial | 16 | Legacy wrong |
| 946 | Kincardine South Bruce Grey | 10 | Legacy wrong |
| 935 | Thunder Bay Regional | 8 | Legacy wrong |
| 888 | New Liskeard Temiskaming | 2 | **Legacy wrong** — the confirmation-date trap |
| 596 / 837 | Alliston / SickKids | 1 each | Legacy wrong |

Filename tiebreak backs the extractor 32/35 (91.4%).

---

## Locked Design Decisions

### Identity And Keys

| Decision | Rationale |
|---|---|
| **FAC is the universal primary key** | Hospital names are fluid labels and are never used to key or join. FAC must remain **character** type in every script |
| **The current corpus key is `fac + filename`** | `COMMON_COLS` carries no `doc_id`. Legacy uses `legacy_id` |
| **FAC corrections live in the staging script, not a downstream patch** | Staging stays the single reproducible source |

### Dates

| Decision | Rationale |
|---|---|
| **`meeting_date` comes from the document's own text** | The document knows what meeting it is. Ask the document. This is the column dedup blocks on and the column that places a document in history |
| **Source hierarchy: `extracted` → `legacy` → nothing** | In that order, and it stops there |
| **THE FILENAME DATE IS NEVER PROMOTED INTO `meeting_date`** | Date-filed or date-approved, varying by hospital; 17% coverage in legacy. A date wrong by a month does not merely fail to match its duplicate — it blocks against the **wrong meeting**, silently. **A wrong date is worse than no date**: no date is visible, a wrong one is not. Retained as an audit column |
| **This decision paid for itself immediately** | Undated came in at 83, not the ~190 filename parsing implied — filenames were failing on documents whose text carries a good date. And the 2 documents claiming **2027** were filename artifacts; max extracted date is 2026-06-04 |
| **The FAC 888 rule is positive identification, not disqualification** | Take the date the document labels `Date:`. Disqualifying stamps depends on the vocabulary being exhaustive; the label does not |
| **The 888 rule gates on the document signature, not on FAC** | A hardcoded FAC is a magic constant that fails silently in both directions |
| **Escalation capped at 600, not 1200** | Max observed date position is 374. Widening until everything matches is how you manufacture confident wrong answers |
| **Fuzzy, wide, and labelled passes are strictly additive** | None can overwrite a match found by a safer pass. All flagged so they can be isolated or excluded |
| **The 83 undated documents are a data problem, not an extractor problem** | Typos, OCR damage, missing years, dropped table rows. Manual review, not a wider window |

### Corpus And Dedup

| Decision | Rationale |
|---|---|
| **Legacy staging uses a rich schema, not `COMMON_COLS`** | Conforming early would discard the columns needed to validate the extractor |
| **Dedup: block on `fac + meeting_date`, confirm with fuzzy similarity over the normalized opening region** | A *hash* cannot work: legacy is PDF text-layer, current is Tesseract OCR — never byte-identical. Similarity gives a gradient that OCR dents; a hash gives a binary that OCR breaks. Blocking alone over-merges (special + regular meeting same day) and under-merges (cross-FAC duplicates like 644/967) |
| **`dedup_eligible = FALSE` documents sit dedup out** | Blocking on a date we are not sure of is worse than not blocking — it would match the document to the wrong meeting |
| **The fac+filename check proves merge mechanics, never dedup** | Cross-FAC catalogue duplicates, within-FAC re-files, and legacy/current overlap are all invisible to it |
| **Two-stage corpus architecture: Stage 1 conservative toward false positives** | Stage 2 mines SomethingElse for embedded minutes, so false negatives are cheap |

### Standing Engineering Principles

| Principle | Detail |
|---|---|
| **Measure before you build** | The 888 generalization claim sat in this file for a session as a *hypothesis* and was nearly read back as a *finding*. One read-only scan settled it. Never build a corpus-wide rule on an untested aspiration |
| **No silent fallbacks — in diagnostics too** | A scan script that guessed `names(df)[1]` for a missing identifier crashed on the merged corpus. It deserved to. Had the first column been plausible, it would have run to completion and produced quietly meaningless counts |
| **Answer the question that was asked** | Two scripts were thrown away this session for over-engineering — simulating a fix and self-diagnosing an outcome when the question was "does this language appear anywhere else?" |
| **Pragmatism over automation** | Four failure modes across 83 documents is a week of regex chasing or half a day of human reading. Same call as the 15-hospital manual registry check |
| **Diagnose against real OCR output** | Never against manually transcribed text, before patching regex |
| **Confirm the fix on real output before batch runs** | Revert `TEST_FAC` / `TEST_FILENAME` to `NULL` before any full batch run |
| **Re-run the full script file after editing detection functions** | RStudio silently uses stale in-memory function definitions otherwise |
| **YAML must be closed in RStudio** | Before any patch script runs and before uploading to the repository |
| **The LLM `reasoning` field is unreliable as an audit mechanism** | Confirmed via the FAC 928 hallucination case |
| **Output analytical dataframes as `.rds`** | CSV is reserved for human-review exports and collaborator sharing. Full standard in `DATA_GOVERNANCE.md` |
| **Reading a human-edited CSV is the dangerous moment** | Declare `col_types` explicitly; never let `readr` infer. FAC is `col_character()`. Dates parsed with an explicit format. Reconcile row count and FAC set before joining. **This applies directly to the next session's 83-row ingest** |
| **Design before coding** | Discuss design decisions before building. Corrections applied directly when raised, not debated |
| **Complete scripts, not snippets** | Full immediately-runnable scripts, never patch blocks |

---

## Analytics Pipeline — Gates And Workstreams

### Four Mandatory Pre-Steps Before Any Analytical Workstream

| # | Pre-Step | Status |
|---|---|---|
| 1 | Complete Stage 2 classification | **Complete** |
| 2 | **LH prior corpus decision** | **Pending — the only remaining gate** |
| 3 | Internal date extraction | **Substantially complete** — 83 in manual review |
| 4 | Build `minutes_analytical_master.rds` | Blocked on 2, and on dedup |

`minutes_analytical_master.rds` is the single analytical spine, carrying mandatory columns
including workstream eligibility flags.

### Six Planned Workstreams

| ID | Workstream | Dependency |
|---|---|---|
| W1 | Corpus Demographics | None beyond the master |
| W2 | Word Frequencies And Bigrams | Confirm LH stop-word list |
| W3 | Board Foci — Riverbed Analysis (Hooper 2020, 16-area taxonomy) | **Requires the LH lexicon** |
| W4 | Content And Topic Mining | None beyond the master. W3 applies a pre-defined taxonomy; W4 *discovers* structure |
| W5 | Sentiment Analysis (NRC EmoLex) | Confirm LH domain adaptation |
| W6A | General Strategy Alignment | Requires the strategy taxonomy |
| W6B | Hospital-Specific Strategy Linkage | Requires W6A complete |

W1 and W4 can begin as soon as the master is built. W3 is the critical-path blocker.

**MinutesSummary tier inclusion — decided:** in for W4, W5, W6A. Out for W3 (foci require full
minutes structure). W6B to be determined.

### Open Questions

| Question | Affects |
|---|---|
| LH prior corpus — format and FAC overlap? | Pre-Step 2, W3 |
| LH lexicon — extractable from the archived R project? | W3 |
| Minimum meeting count for foci eligibility? | W3 |
| Domain stop-word list — match LH prior exactly? | W2, W3, W5 |
| Semantic similarity toolchain for W6B Tier 2? | W6B |
| Model selection for bulk LLM passes? | W3, W4, W5 |

**On model selection:** the RTX 3090 (24GB VRAM) is in place, unlocking 27–32B dense models at Q4
quantization. A head-to-head accuracy test on a hand-coded validation sample is the right call —
not general benchmarks. Publication-grade foci coding requires version-locking the model tag and
quantization for the methods section.

---

## Environment And Infrastructure

**Project Root:** `E:/HospitalIntelligenceR/`
**Registry:** `E:/HospitalIntelligenceR/registry/hospital_registry.yaml` — always this path in
scripts, never the project root.
**Board Minutes Scripts:** `E:/HospitalIntelligenceR/roles/minutes/`

| Component | Detail |
|---|---|
| Platform | R / RStudio on Windows |
| Core Infrastructure | `core/logger.R` (`init_logger(role = "minutes")`; `log_info()` requires `sprintf()` wrapping), `core/registry.R`, `core/fetcher.R`, `core/claude_api.R`, `core/crawler.R`, `core/date_extract.R` (**v6**) |
| Local LLM | Ollama on Ubuntu at `192.168.3.112:11434`. Currently `llama3.1:8b`. **RTX 3090 (24GB) in place — model upgrade decision pending** |
| Structured Classification | Claude API, for high-stakes passes |
| OCR | `pdftools` + `tesseract` |
| Data Sources | MOH HIT tool, CIHI, Ontario Health, scraped hospital websites |
| Version Control | GitHub, via GitHub Desktop or the RStudio Git pane. Claude is not connected to GitHub |
| File Naming | Disciplined `FAC_HOSPITALNAME` uppercase pattern. FAC travels with every data artifact |

---

## Documentation And Publication Practice

- **Knowledge repository holds canonical versions only.** Single canonical filenames, no version
  suffixes — GitHub provides version history.
- **Session summaries** are written each session to `docs/sessions/` in the repo. They are not
  uploaded to project knowledge. **This file replaces them there.**
- **`RESOURCES.md`** maps everything that exists in the repo but is deliberately not in project
  knowledge.
- **Publication pipeline:** technical narratives first — precise, methodological, flat tone, in
  `docs/narratives/` — then a publication-facing version in Skip's voice for a practitioner
  audience, in `docs/publications/`. Style rules in `style_guide.md`.
- **Writing voice:** direct declarative openings; practitioner register; lead with the finding;
  short punchy claims; inline caveats; concrete before abstract; unhedged conclusions;
  practitioner-facing implications that name specific roles.
- **Analytics workplan is a decisions-and-constraints register, not a task list.** The Publication
  Roadmap sets the order; the workplan is a menu.

### `docs/` Folder Structure

`docs/writing_and_research/` is **retired** (reorganized July 14 — moves and deletions).

| Folder | Holds |
|---|---|
| `docs/narratives/` | Technical narratives. How a workstream *was* done — descriptive, flat, one per workstream |
| `docs/publications/` | Paper drafts. Practitioner-facing, Skip's voice, one per paper |
| `docs/sessions/` | Session summaries |
| `docs/programming_reference/` | Programming references, incl. `yaml_registry_reference.md` |

Standards documents (prescriptive — how work *must* be done) are distinct from narratives
(descriptive — how work *was* done). The three-way split of the old preferences file lives across
`CLAUDE_WORKING_PREFERENCES.md` (how Claude works), `DATA_GOVERNANCE.md` (how data is stored and
keyed), `figure_standards.md`, and `style_guide.md`. **[Confirm next session: the canonical folder
for these four standards docs, then write the paths into their cross-references.]**

- **Single canonical filenames, no version suffixes.** GitHub holds history. Deletion is the
  default for superseded work; never leave two versions of the same document in the repository.
- Files kept in the repo but deliberately *not* in project knowledge are catalogued in
  `RESOURCES.md`. Deleted files are not — they are gone, and Git has them.

---

## Session-End Checklist

- [ ] Write the session summary to `docs/sessions/SessionSummary[MonthDDYYYY].md` — **first**
- [ ] Update this file — overwrite, do not version-suffix. **Written last**, so it reflects the
      final state, including anything decided while writing the summary
- [ ] Commit both to GitHub
- [ ] Re-upload `PROJECT_STATE.md` to project knowledge (replacing the prior copy)
- [ ] Confirm `hospital_registry.yaml` is **closed in RStudio** before any patch run
- [ ] Confirm `TEST_FAC` / `TEST_FILENAME` are `NULL` in any script queued for a batch run
