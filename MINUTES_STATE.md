---
project: HospitalIntelligenceR
workstream: minutes
type: workstream-state
date: 2026-07-29
---

# MINUTES_STATE.md

**Board Minutes Workstream — Detailed State**
*Last Updated: July 29, 2026*

> **What This File Is.** The detailed rolling state for the board minutes workstream — corpus
> counts, design decisions, per-hospital quirks, and what's left before the analytical master can
> be finalized. Split out from `PROJECT_STATE.md` on July 25, 2026 to keep the dashboard short.
> Pulled in deliberately when board minutes work is the active topic — not read automatically every
> session the way `PROJECT_STATE.md` is.
>
> **Caveat on this version.** Rebuilt from what was directly visible in the prior monolithic
> `PROJECT_STATE.md` (its first ~115 and last ~120 lines were readable in full; the middle,
> ~590 lines, was not) plus subsequent sessions' own work. Individual hospital-specific narrative
> that lived only in that invisible middle section may be missing here — review against the git
> history of the old file if something feels absent.
>
> **Correction, July 27.** The July 25 version of this file stated `minutes_analytical_master.rds`
> "does not exist yet." This was a factual error, not staleness — the file exists (3,386 rows × 10
> columns) and was loaded and used successfully this session by
> `minutes_partnership_dedup_mark.R`. See the Master Files table and the Partnership Dedup section
> below.
>
> **Correction, July 29.** While confirming Geraldton's pre-merge baseline counts, found FAC 978
> (Kingston)'s current-side rows had been written twice — 34 kept documents and 22
> legacy-wins-dropped documents each existed as exact duplicate rows, inflating
> `minutes_dedup_final.rds` by 34 and `minutes_dedup_marked.rds` by 56 beyond what this file had
> documented since the July 23-25 close-out. Diagnosed and fixed the same session — see the FAC 978
> section below for full detail. **This means every row count this file quoted for
> `minutes_dedup_final.rds` / `minutes_dedup_marked.rds` between July 25 and July 29 was 34/56 rows
> higher than the genuinely-deduplicated corpus.** `minutes_analytical_master.rds` and
> `_gov_v2.rds` were never rebuilt to include Kingston at all (still their original pre-Kingston
> 3,386 rows throughout this whole window — see Open Items), so neither of those was ever
> contaminated by this bug; only `minutes_dedup_final.rds` and `minutes_dedup_marked.rds` were
> affected, and both are now corrected.

---

## Corpus State — Post-Kingston-Fix-and-Geraldton (July 29, 2026)

Both corpora carry `meeting_date`, `date_source`, and `dedup_eligible`. Dating and dedup are
complete for legacy and current as of this session. **Kingston (FAC 978) closed July 23-25, found
to have an undetected duplicate-row bug and corrected July 29 (see its section below). Geraldton
(FAC 662) closed July 29 (see its section below) — merge into `minutes_dedup_final.rds`,
`minutes_dedup_marked.rds`, and `minutes_index.csv` is complete.**

**Open gap, discovered at Geraldton close-out:** the Geraldton merge appended to
`minutes_index.csv`, `minutes_dedup_final.rds`, and `minutes_dedup_marked.rds` — but **not** to
`minutes_current_dated.rds`, which the Kingston merge had also updated. `minutes_current_dated.rds`
is still sitting at its post-Kingston count (2,098) and does not yet include Geraldton's 90
documents. Not yet resolved — flagged in Open Items below. Worth confirming whether anything
downstream actually reads `minutes_current_dated.rds` directly (as opposed to reading
`minutes_dedup_final.rds`) before deciding whether this needs a fix or is a harmless gap.

### Legacy — `minutes_legacy_final.rds`

**1,739 documents, 36 FACs, 2009-01-12 → 2022-12-15. 100% dedup-eligible.**

| `date_source` | n | % |
|---|---|---|
| `extracted` | 1,718 | 98.8 |
| `extracted_labelled` | 13 | 0.7 |
| `legacy` | 8 | 0.5 |

The 8 `legacy`-sourced documents are hand-coded from the original project (typos/errors defeat
automated extraction); `legacy_date` confirmed correct for all 8.

**Acquisition note:** a substantial part of legacy was acquired manually — navigating to a
hospital's minutes page and bulk-downloading PDFs. Raises the likelihood of one-sided filers in
legacy relative to the current corpus.

### Current — `minutes_current_dated.rds`

**2,098 documents, 58 FACs, 2011-05-18 → 2026-06-04. Does NOT yet include Geraldton — see the open
gap noted above.**
100% dedup-eligible for the non-Kingston portion; Kingston's 34 rows appended with their own
already-computed dates (not re-extracted at merge time — see Kingston section below).

Tiers pre-dedup (pre-Kingston figures): minutesonly 1,861 · summary 167 · prescreen 32 · remainder 4.
Tiers post-dedup (pre-Kingston, in the master): minutesonly 1,482 · summary 146 · prescreen 30 · remainder 4.
Kingston's current-side tier is `NA`, not the documented `kingston_minutesonly` — see the FAC 978
section below; this mismatch was left as-is per the July 29 decision not to rewrite existing
vocabulary, just to fix the row count.
Geraldton's tier is `minutes` (not `minutesonly` — see its section below): 90 documents, now merged
into `minutes_dedup_final.rds` / `minutes_dedup_marked.rds`.

**Legacy / current overlap window: 2011-05-18 → 2022-12-15**, extended somewhat by Kingston's
2019–2026 current-corpus documents.

### Master Files

| File | Pre-Kingston | Documented post-Kingston (was WRONG, see July 29 correction) | **Confirmed, July 29 (post Kingston-fix + Geraldton)** |
|---|---|---|---|
| `minutes_dedup_final.rds` | 3,386 | 3,420 | **3,510** |
| `minutes_dedup_marked.rds` (audit trail, incl. drops) | 3,803 | 3,859 | **3,950** |
| `minutes_current_dated.rds` | 2,064 | 2,098 | **2,098 — Geraldton NOT yet appended here, see open gap above** |
| `minutes_analytical_master.rds` | — | **3,386 rows × 10 columns — unchanged since July 25; never rebuilt to include Kingston OR Geraldton** (`fac`, `MOHMasterName`, `type`, `type_group`, `filename`, `meeting_date`, `corpus`, `tier`, `local_path`, `full_text`) | still 3,386 — rebuild still pending, see Open Items |
| `minutes_analytical_master_gov_v2.rds` | — | **3,386 — built July 27, same pre-Kingston base as above** (adds `group_id`, `master_fac`, `partnership_dedup_status`, `partnership_duplicate_exclude`; see Partnership Dedup section) | still 3,386 — rebuild still pending |

**Why the master files were never contaminated by the Kingston duplicate-row bug:** they were built
from the pre-Kingston 3,386-row base and have simply never been rebuilt since — an already-known,
already-documented gap (see Open Items), not something this session discovered. The duplicate-row
bug lived only in `minutes_dedup_final.rds` / `minutes_dedup_marked.rds`, which is exactly what got
fixed. When the master rebuild does eventually happen, it should source from the now-corrected
`minutes_dedup_final.rds` (3,510 rows, Kingston-fixed and Geraldton-inclusive) rather than
regenerating anything from scratch.

**Open finalization decision (not yet made):** whether the partnership columns in
`minutes_analytical_master_gov_v2.rds` get folded into a single canonical
`minutes_analytical_master.rds`, or whether versioned governance-joined files remain a permanent
separate layer downstream of it. The "LH prior corpus decision" gate referenced in older documents
is resolved — Skip is LH; the prior work at `E:\Governancefiles` is available material, not an
external dependency awaiting a decision.

---

## Governance Partnership Dedup — CLOSED (July 27, 2026)

`minutes_partnership_dedup_mark.R` is the canonical partnership-marking script, superseding
`minutes_governance_join.R` / `minutes_analytical_master_gov.rds` from the July 22 session (that
script set `partnership = TRUE` for any document under a confirmed group's FACs regardless of
whether the date was actually shared — wrong for groups like GG_002 where one member, Almonte 597,
has a substantial run of standalone local minutes with no partner counterpart).

**Method:** for each confirmed governance group, applies the group's `valid_from`/`valid_to`
date window first (documents outside the window are never eligible for partnership treatment,
regardless of date coincidence), then classifies each in-window date as `shared_date` (>1 distinct
FAC present) or `unique_to_one_fac`. Only `shared_date` rows where the master FAC's document is
present get the non-master copy excluded.

**Run confirmed clean, July 27 (against the pre-Kingston, pre-Geraldton 3,386-row master — see
Master Files table above; not affected by the July 29 duplicate-row fix, since that master has
never been rebuilt):**
- Integrity checks passed (no FAC in >1 confirmed group; single `minutes_filed_under` per group).
- 3,386 rows in / 3,386 out — no fan-out.
- Zero `unclassified_investigate` rows (the hard-halt safety net never fired).
- Zero rows needing manual review.
- **260 documents flagged `partnership_duplicate_exclude = TRUE`.**

| `group_id` | excluded | kept_master | standalone | outside_window |
|---|---|---|---|---|
| GG_002 | 18 | 18 | 28 | — |
| GG_003 | 184 | 97 | — | 3 |
| GG_004 | — | — | 39 | — |
| GG_006 | 18 | 18 | — | — |
| GG_011 | 27 | 27 | 2 | — |
| GG_012 | 13 | 13 | — | — |

**GG_003 (638/685/723, MICS Cochrane/Lady Minto) — verified by Skip, July 27.** The two-vs-three
-hospital sub-pattern flagged as needing MOH HIT verification before touching
`governance_membership.csv` is resolved. (Unrelated: the July 2027 follow-up on the persistent
discrepancy between document evidence and MOH HIT year-end 2025/2026 data still stands, relevant
if this reaches publication.)

**GG_004 — clarified, not a Detector 4 confirmation.** It wasn't part of the July 22 confirmation
batch (GG_002/003/006/011/012). Skip confirmed this is a long-standing, known partnership where the
decision to keep only one set of minutes was made at extraction time, before the scope of the
broader partnership issue was recognized. All 39 rows came back `standalone_not_partnership_duplicate`
in this run (no shared dates within the group as currently scoped) — harmless as observed.

**`minutes_partner_04_apply_detector4_confirmations.R` — confirmed redundant.**
`minutes_partnership_dedup_mark.R` reads `confidence == "confirmed"` directly from
`governance_membership.csv` and runs its own integrity checks; there is no dependency on a separate
"apply confirmations" step. Recommend marking this script (and `minutes_governance_join.R` /
`minutes_analytical_master_gov.rds`) deprecated in docs — per mark-don't-delete, not yet done.

### Open, board minutes partnership sub-thread
1. **Methodology documentation** — decided to write before further Lakeridge work (logic
   is fresh; no technical dependency forces a particular order), target
   `docs/narratives/partnership_dedup_method.md`. Not yet written.
2. **`minutes_analytical_master.rds` finalization** — see Master Files table above. Must now
   incorporate the corrected (post-duplicate-fix) Kingston counts as well as Geraldton.

---

## FAC 978 (Kingston Health Sciences Centre) — CLOSED July 23-25, 2026; duplicate-row bug found and fixed July 29, 2026

### History (July 23, prior session)

- **Standing exclusion was wrong, corrected July 23.** Prior finding — "board business conducted
  primarily in camera; filed minutes contain only a redacted outcome list" — did not hold up on
  inspection. A sample document (January 28, 2019) showed complete, substantive open minutes.
  **The exclusion was never actually applied to the master** (the 23 legacy documents were in the
  3,386 throughout) — only the registry entry and framing needed correcting.
- **Acquisition:** first scrape attempt returned only 14/82 raw links — `minutes_scrape.R`'s
  `exclude_keywords` excluded any link containing "agenda" unconditionally, and KHSC titles its
  real documents as combined "Agenda and Minutes" packages. Fixed `classify_link()` to only exclude
  on "agenda" when "minutes" is not also present. Re-scrape: 65/65 PDFs, 2019-01-28 → 2026-03-30.
- **Classification:** Stage 1 gave 60 MinutesOnly, 5 SomethingElse.
  `minutes_extract_minutesonly.R` (scoped) processed all 60: `doc_class` "minutes" for 56, "agenda"
  for 3, "other" for 1 — all 4 non-minutes confirmed genuinely not real minutes on manual review.
  Kingston's Stage 1 false-positive rate (4/60, ~6.7%) is a real data point, kept for a future
  corpus-wide Stage 1 assessment — a distinct failure mode from the boundary-contamination issue
  below (classification error vs. structural extraction error).
- **Boundary-contamination discovery:** date extraction against the 56 confirmed documents found
  2 outright failures and, on investigation, a structural problem — Kingston's documents are full
  "Open Meeting Package" packages (agenda, consent items, embedded prior-meeting draft minutes,
  reports) with the real minutes starting several pages in, at a distinctive header. 5 further
  mismatches between `extracted_date` and `filename_date` were consistent with the same
  contamination, not isolated noise.
- **Boundary detection built and closed:** `minutes_extract_kingston_boundary.R` — signature-gated
  detection (confirmation anchor + preceding header/sentence anchor), trim boundary snapped to the
  nearest preceding `--- PAGE BREAK ---` marker rather than the raw regex offset. Output:
  `minutes_kingston_boundary_trimmed.rds`, `minutes_body_text` is the column to use downstream.

**Open question carried from July 23, still unresolved:** whether other hospitals filing combined
agenda+minutes "meeting book" packages need the same boundary-detection treatment before the full
~1,879-document MinutesOnly batch runs. Not KHSC-specific by design assumption, but not yet checked
against the rest of the corpus either.

### July 24 PM / July 25 AM

- **Dating:** re-ran extraction against `minutes_body_text` (not `full_text`). 56/56 extracted,
  100%, date range 2019-01-28 → 2026-03-30. Both prior open items confirmed resolved:
  - `2022-06-21_board_minutes.pdf` self-corrected to `meeting_date = 2021-06-21`,
    `date_source = "extracted"`, per the standing hierarchy — no override needed.
  - June 21, 2021 three-meeting stack (Regular Board Meeting, AGM, Special Board Meeting) fully
    present: three distinct filenames cluster on that date, matching KHSC's own agenda by count.
    The "possibly missing post-meeting" concern is resolved.
- **Legacy comparison:** FAC 978's 23 legacy documents blocked against the 56 dated current
  documents on `fac + meeting_date`. Result: 22 balanced 1:1 cross-corpus pairs, 1 legacy-only
  date, 24 current-only dates (34 documents, including multi-document June AGM-season stacks).
  Manual review (with opening-500-character text pulled for comparison) confirmed all 22 pairs are
  genuinely the same meeting (dates/start times matching) and all current-only multi-document dates
  are legitimate distinct same-day meetings, not accidental duplicate scrapes.
- **Dedup applied:** legacy wins on all 22 balanced pairs, per the standing corpus-wide rule —
  marked, not deleted. Final shape: 23 legacy (untouched) + 34 current-side survivors = 57
  documents. Outputs: `minutes_kingston_final.rds` (34, kept only), `minutes_kingston_marked.rds`
  (56, full audit trail).
- **Merge integration:** `minutes_merge_corpus.R` rewritten with a fifth `kingston_minutesonly`
  tier. The upstream FAC 978 exclusion in `minutes_extract_minutesonly_clean.rds` stays in place —
  that pipeline runs against uncorrected text and has never been deduped against legacy, so lifting
  it there would reintroduce both problems just solved. Kingston's own tier loader explicitly swaps
  `minutes_body_text` into `full_text` before common-column selection (the raw `full_text` on these
  rows is still the uncorrected, front-matter-contaminated version).
- **Corpus-wide incorporation:** Kingston's 34 already-dated, already-deduped rows appended directly
  to `minutes_current_dated.rds`, `minutes_dedup_final.rds`, and `minutes_dedup_marked.rds`, rather
  than re-running the full-corpus dedup resolver (which would regenerate
  `dedup_resolver_review.csv` with a blank decision column, discarding the 16 decisions already
  preserved in `dedup_resolver_review_filled.csv`). The 23 legacy FAC 978 documents were never
  touched anywhere in this process.

**As documented on July 25: "FAC 978 is closed. No open items remain specific to this hospital."
That was correct as far as it went — but see the July 29 addendum immediately below.**

### Addendum, July 29, 2026 — duplicate-row bug found and fixed

While confirming Geraldton's pre-merge baseline counts (checking `n_final_before` /
`n_marked_before` against what this file documented), the live corpus had 34 more rows in
`minutes_dedup_final.rds` and 56 more in `minutes_dedup_marked.rds` than documented — a suspiciously
exact match to Kingston's own July 23-25 numbers (34 current-side kept, 56 total Kingston-tagged
rows including legacy-wins drops).

**Diagnosed** (`minutes_kingston_duplication_diagnose.R`, read-only):
- FAC 978's 34 kept current-side documents and 22 legacy-wins-dropped documents each existed as
  **exact duplicate rows** — every single column identical between the two copies of each document,
  including `full_text`. Confirmed via full column-by-column comparison, not just a sample.
- The duplicated rows carry `tier = NA` and `dedup_status = "kept"` / `"dropped_cross_corpus_legacy_wins"`
  — **not** the `"kingston_minutesonly"` / `"keep"` vocabulary documented above and used everywhere
  else in the corpus. `"kingston_minutesonly"` does not appear ANYWHERE in the live corpus, for any
  FAC — it was either never actually written by whatever process produced these rows, or this
  entire batch came from a different script/process than the one this file describes.
- This `tier == NA` / `dedup_status == "kept"` pattern is unique to FAC 978 — confirmed no other FAC
  shows it, so this was not a corpus-wide bug, just an isolated double-write for this one hospital.
- **Root cause not identified.** No second script or manual process that could have produced this
  has been located. Worth a look at git history on `minutes_dedup_final.rds` if it matters later,
  but not investigated further this session.

**Fixed** (`minutes_kingston_dedup_fix.R`): collapsed each exact-duplicate pair down to one row,
scoped strictly to `fac == "978" & is.na(tier)` (left the 23 correctly-tagged legacy rows and every
other FAC untouched). **Explicit decision: did not normalize the surviving rows' mismatched
vocabulary** (`tier` stays `NA`, `dedup_status` stays `"kept"` / `"dropped_cross_corpus_legacy_wins"`)
— fixing the row-count bug and documenting the mismatch here, not rewriting the data to match this
file's prior description.

**Corrected counts:** `minutes_dedup_final.rds` 3,544 → 3,510 (−34); `minutes_dedup_marked.rds`
4,006 → 3,950 (−56). Both land exactly on what this file had projected for the post-Geraldton state
all along — the projection was right, the interim actuals were wrong.

**FAC 978 is closed, with the above caveat on record.** If the root cause ever surfaces, or if the
`tier`/`dedup_status` vocabulary mismatch becomes a problem for any downstream script that filters
on `tier == "kingston_minutesonly"` specifically (it would silently exclude these 34/22 rows today),
note it here.

---

## FAC 662 (Geraldton) — CLOSED, July 28-29, 2026

### Background (July 27 diagnosis, prior session)

Full minutes history (2016 → 2026) present as plain static `<a href>` links on
`geraldtondh.com/board-of-directors` — nothing JS-rendered, nothing hidden. 90 of 91 minute/agenda
-like links were `.docx`; only one (September 15, 2020) was `.pdf` — the single document in the
corpus at the time. The downstream pipeline (`minutes_classify.R`'s text extraction, hardcoded to
`pdftools::pdf_text()`) was PDF-only — every `.docx` file was silently dropped/misclassified. See
also the Lakeridge (952) section below for the separate, unrelated coverage gap diagnosed the same
day.

### July 28 — Fetch, classify, review, date

1. **`minutes_geraldton_docx_fetch.R` built and run.** 93 files downloaded to
   `roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL/`.
   `minutes_index_geraldton_addition.csv` built (fetch-stage metadata) — not auto-merged into
   `minutes_index.csv`.

2. **`minutes_classify.R` v2 built** — extension-branched text extraction:
   `officer::read_docx()` + `docx_summary()` for `.docx`, `pdftools::pdf_text()` unchanged for
   `.pdf`, hard-stop on anything else. Everything downstream (detection functions, classification
   hierarchy, QA flags) untouched. Includes a review-mode toggle to run against just the Geraldton
   addition file before any corpus-wide re-run — **this is now the current version of the shared
   script; the old PDF-only version is superseded.**

3. **First classify pass (review mode), 93 documents:** `minutes` 87, `mixed` 4, `needs_ocr` 1,
   `other` 1. Manual review by Skip:
   - `medical-staff-bylaws.docx` (`other`) — genuinely not minutes, correctly excluded.
   - 4 `mixed` documents — genuine AGM minutes bundled with other material, correctly included.
   - `september-15-2020-bod-minutes.pdf` (`needs_ocr`) — genuine minutes, needed OCR only.
   - **`by-laws-no.-4.pdf` — classifier false positive.** Misclassified `minutes`; it's hospital
     bylaws (motion-to-amend language likely triggered the header/attendance/motion match).
     Corrected via a documented override
     (`geraldton_manual_overrides.csv`, applied by `minutes_geraldton_manual_corrections.R`) —
     original classify output left untouched, correction written to a separate corrected file.

4. **OCR recovery** (`minutes_geraldton_ocr_fix.R`, project's existing `pdf_convert()`/`tesseract`
   pattern, 300 DPI) — `september-15-2020-bod-minutes.pdf` recovered: 6 pages, 1,837 words,
   classified `minutes`.

5. **Duplicate discovery.** The existing corpus record for FAC 662,
   `2020-09-15_board_minutes.pdf` (`tier = "minutesonly"`, `dedup_status = "keep"`), was found to be
   the **same meeting** as the freshly-fetched `september-15-2020-bod-minutes.pdf` — different
   filename, same date. Direct text comparison by Skip confirmed equivalent quality (same
   header-icon OCR artifact handled identically in both — not a case of one being cleaner than the
   other). **Decision: retain the existing record, drop the fresh duplicate** — same "established
   record wins" logic as Kingston's legacy-wins rule, applied here to two current-side scrapes.
   Documented in `geraldton_dedup_resolution.csv`. The dropped file was **not deleted** from
   `extracted/662_GERALDTON_DISTRICT_HOSPITAL/`.

6. **Final candidate list:** 90 documents (86 `minutes` + 4 `mixed`), built by
   `minutes_geraldton_finalize_merge_candidates.R` →
   `geraldton_merge_candidates_final.csv`.

7. **Real date extraction** (`minutes_geraldton_extract_and_date.R`) — re-extracted `full_text` for
   all 90 (extension-branched, same logic as `minutes_classify.R`), ran the actual
   `core/date_extract.R` `extract_meeting_dates()` (sourced directly, not duplicated) at the
   standard tight/wide windows, applied the identical `has_legacy = FALSE` finalization logic used
   in `minutes_date_finalize.R`. Output: `geraldton_dated_candidates.rds`.

8. **Collision check** (`minutes_geraldton_dedup_check.R`) — one `meeting_date` collision found:
   `agm-minutes--june-25-2019-.docx` and `agm-minutes--june-26-2018-.docx` both extracted to
   `2018-06-26`. No collisions against the existing FAC 662 corpus record.

9. **Collision root-caused and resolved.** Inspection (`minutes_geraldton_agm_date_inspect.R`) plus
   Skip's manual review: the "2019" file's **own filename is wrong** (hospital-side labeling error).
   Internal evidence — page numbers, the motion to approve the agenda, and the motion accepting the
   *prior* year's AGM minutes — confirms this is genuinely the June 25, **2018** AGM. Manual
   override inserted directly into `analysis/data/minutes_date_overrides.csv` by Skip:
   `fac=662, filename=agm-minutes--june-25-2019-.docx, corrected_date=2018-06-25`. Applied via
   `minutes_geraldton_apply_date_override.R`: `meeting_date → 2018-06-25`,
   `date_source → "manual_corrected"`. Re-run collision check: **zero remaining collisions across
   all 90 candidates.** Output: `geraldton_dated_candidates_corrected.rds`.

10. **Dropped-duplicate audit row built** (`minutes_geraldton_build_dropped_duplicate_row.R`) — full
    OCR + independent real date extraction for `september-15-2020-bod-minutes.pdf` (rather than
    leaving it thin): confirmed `meeting_date = 2020-09-15` independently, matching the retained
    record exactly. `dedup_status = "drop_duplicate"`, `dedup_reason` references the retained
    filename and `geraldton_dedup_resolution.csv`. Output:
    `geraldton_dropped_duplicate_row.rds` — went into `minutes_dedup_marked.rds` only, never into
    `minutes_dedup_final.rds`.

11. **Real column schemas confirmed** (not assumed) before the merge script was written — see
    `minutes_geraldton_merge.R` for the final confirmed schemas and the alignment logic that had to
    be built when the actual `geraldton_dated_candidates_corrected.rds` schema turned out to differ
    from what was first assumed (missing `tier`, `local_path`, `hospital_type` — reconciled via
    computed defaults: `tier = "minutes"` explicitly, `local_path` built from the source object's own
    `folder_name` + `filename`, `hospital_type` looked up live from the registry).

### July 29 — Merge completed

- `minutes_geraldton_merge.R` run to completion after several iterative fixes (type mismatches on
  `legacy_id`, an `x[NA]` vs. `x[NA_integer_]` indexing bug in the generic NA-fill logic, and a
  duplicate-check false positive caused by scoping the fac+filename uniqueness check corpus-wide
  instead of to FAC 662 — legacy rows across unrelated FACs legitimately have `filename == NA`,
  which `dplyr::count()` groups together as a false "duplicate").
- **90 candidates appended to `minutes_dedup_final.rds` and `minutes_index.csv`; 91 (90 + the 1
  dropped duplicate) appended to `minutes_dedup_marked.rds`.** Appended directly, per the Kingston
  precedent — the full dedup resolver was not re-run.
- `doc_date` populated in the `minutes_index.csv` addition via the standard filename-regex
  convention: 0 / 90 found (fully `NA`) — consistent with Geraldton's `.docx` naming convention not
  carrying an ISO date, not a new gap.
- **`minutes_current_dated.rds` was NOT updated as part of this merge** — see the open gap noted in
  the Corpus State section above. Unlike the Kingston merge (which touched all three of
  `minutes_current_dated.rds` / `minutes_dedup_final.rds` / `minutes_dedup_marked.rds`), the
  Geraldton merge script only touched `minutes_index.csv`, `minutes_dedup_final.rds`, and
  `minutes_dedup_marked.rds`. Flagged as an open item, not yet resolved.
- Confirmed final counts: `minutes_dedup_final.rds` 3,420 → 3,510; `minutes_dedup_marked.rds`
  3,859 → 3,950 (both of these baseline numbers were themselves later found to be wrong due to the
  separate Kingston duplicate-row bug — see that section's addendum; the +90/+91 Geraldton deltas
  were correct throughout regardless, since the merge script's own assertions read the live
  pre-merge count at runtime rather than trusting the documented baseline).

### Key design decisions (July 28-29)

- **`tier = "minutes"`** for the 90 (and the dropped duplicate's audit row) — not `"minutesonly"`,
  which specifically refers to the original Stage 1 pipeline these documents never went through.
  Skip's call: accurate provenance over reusing an existing label.
- **`minutes_page_start` / `minutes_page_end` / `n_pages_extracted` → `NA`** for all `.docx`-derived
  rows. Word has no native page concept; a paragraph-count proxy was considered and rejected as
  potentially misleading if later read as a real page count.
- **`doc_date` (in `minutes_index.csv`) stays filename-derived**, populated the same way as the rest
  of the corpus — not backfilled from the real `meeting_date` now available. Confirmed by Skip: this
  column is a known-unreliable cross-check field, not an authoritative date.
- **Duplicate resolution:** established/existing record wins over a freshly re-scraped duplicate of
  the same meeting, same principle as Kingston's legacy-wins rule, just applied current-vs-current
  rather than legacy-vs-current here.
- **Date collision resolved by correcting the file's own filename-encoded understanding**, not the
  extractor — the extractor read the document correctly; the document's filename was simply wrong.
  Handled through the standard `analysis/data/minutes_date_overrides.csv` mechanism, same as the
  existing FAC 940/732 entries.
- **Schema alignment for missing/extra columns is type-derived from the live target file**, not
  hardcoded — a lesson from this merge specifically (`legacy_id` turned out to be `integer` in the
  live file, not `character` as first assumed). Any future one-off hospital merge script should
  follow the same pattern: read the live corpus's actual column types rather than retyping them from
  memory.

**FAC 662 is closed.** Remaining open item specific to this hospital: `minutes_current_dated.rds`
does not yet include Geraldton's 90 documents (see Corpus State section above).

---

## Lakeridge (952) / Geraldton (662) Scrape Coverage Gap — Geraldton now closed, this section retained for Lakeridge

Both original hypotheses (JS-rendering gap; Kingston-style keyword-exclusion bug) were ruled out by
direct measurement, via two rounds of read-only diagnostic scripts
(`minutes_lakeridge_geraldton_diagnose.R`, then a registry-wide `minutes_docx_scope_check.R`).
Actual causes differ per hospital and are unrelated to each other. **Geraldton is fully closed as of
July 29 (see its own section above). This section is retained for the diagnosis narrative and for
Lakeridge, which remains untouched and is next up.**

### Lakeridge (952) — two unrelated problems, neither file-type — STILL OPEN, NEXT

- Registry's stored `minutes_url` (old `lakeridgehealth.on.ca/.../document.aspx?param=...`) is
  **dead** — confirmed HTTP 404 on direct fetch. The correct live page is
  `lh.ca/about-us/leadership-team/board-of-trustees/board-agendas-and-board-minutes/`.
- On the correct page: 4 real working PDF links (Oct 2025, Nov 2025, Dec 2025, Feb 2026) — matches
  the 4 files currently in the corpus exactly.
- **10 more minutes entries (Jan 2024 → Feb 2025)** are present as list items but their hrefs are
  broken, unresolved Umbraco CMS macro syntax (`lh.ca/%7blocalLink:umb:/media/<guid>%7d`) — appears
  to be a bug in Lakeridge's own site template, not in our pipeline. Not yet confirmed whether these
  are broken on the live site too (vs. only in our fetch).
- Nothing **older than January 2024** appears on this page in any form — likely paginated/archived
  elsewhere on the site, or reachable only via a "load more" control. Not yet located.

### Registry-wide scope check (63 FACs with `board.minutes_found == 'Y'`)

Run to determine whether Geraldton's file-type problem is a one-off or a pipeline-wide gap. One
page fetched per FAC (not a full multi-depth crawl).

| `format_flag` | n FACs |
|---|---|
| `pdf_only` | 39 |
| `fetch_failed` | 8 |
| `other_nonpdf_only` | 8 |
| `no_links_found` | 6 |
| `has_docx_or_doc` | 2 |

- The second `has_docx_or_doc` FAC, **939**, reviewed manually by Skip: 239 PDFs against 4 stray
  non-PDF links — noise, not a real gap. **Confirmed non-issue, no code needed.**
- **`other_nonpdf_only`** (707, 714, 826, 936, 938, 940, 969, 975) — most links are `no_extension`
  or `html`/`aspx`. Likely an artifact of this scan fetching only one page deep: probably links to
  intermediate per-meeting pages with the real PDF one click further in, not necessarily a real
  format difference. **Not yet investigated** — a depth-2 rerun of the same scope-check logic would
  confirm or rule this out. Not scheduled.
- **`fetch_failed`** (695, 718, 927, 933, 941, 951, 966, 977) — dead URLs / robots-disallowed, a
  Lakeridge-style registry-hygiene problem, unrelated to file format. Own follow-up list, not
  scheduled.
- **`no_links_found`** (644, 676, 858, 957, 967, 976) — page fetched fine but nothing minute-like
  found; could be JS-rendering, could be a genuinely different page structure. Not yet
  investigated. Note: 644 and 967 are the confirmed Cornwall Hotel Dieu/Cornwall Community
  duplicate pair (see Known Hospital-Specific Quirks) — expected to behave as one hospital if this
  list is ever pursued.

---

## Standing Dedup Design (corpus-wide, applies beyond FAC 978)

- **Blocking key:** `fac + meeting_date` only — no fuzzy blocking.
- **Guard-first resolver, three paths:** keep-all on ≥2 distinct meeting kinds or ≥2 distinct start
  times; collapse on positive same-meeting evidence; review on everything else.
- **Winner rule for collapse:** readable head > non-placeholder filename > non-`_vN` filename >
  tier priority > lexical filename.
- OCR-garble ("unreadable") is never treated as a distinct meeting kind.
- **Fuzzy string similarity was tested and rejected** for blocking (`stringsim()` on
  `opening_150`): shared hospital letterhead/attendance rosters dominate the 150-character window,
  making distinct same-day meetings score identically to true duplicates. The rule-based resolver
  achieves the same three-bucket goal with far fewer uncertain clusters (16 vs. 312, corpus-wide).
- **Same-day AGM stacks are legitimate, not duplicates** — keep entirely. Confirmed corpus-wide and
  specifically for FAC 978's June 2021 and other same-day multi-meeting dates.
- Apply scripts hard-halt on any unresolved `date_error` or a keep-set containing a bare collision.
- **Mark, don't delete.** Dropped documents remain in a `*_marked.rds` file with `dedup_status` /
  `dedup_reason` columns — recoverable for audit, never silently gone. **Exception, clarified July
  29:** this principle governs distinct *documents* that were excluded from the working corpus for
  a substantive reason. It does not extend to literal accidental duplicate *rows* of the same
  already-kept document (see the FAC 978 addendum) — those were collapsed to one row each, since
  there was no information difference between the copies and preserving two identical rows in the
  audit trail added nothing.
- **Established/existing records win over freshly re-scraped duplicates of the same meeting** —
  confirmed with the Geraldton September 2020 case (July 28, 2026), same principle as Kingston's
  legacy-wins rule, applied current-vs-current here.

## Standing Date Extraction Design

- **Three-tier hierarchy: extracted → legacy → nothing.** Filename date is deliberately never a
  fallback — a wrong date silently blocks against the wrong meeting, which is worse than no date.
  `filename_date` retained as an audit-only column, never promoted into `meeting_date`.
- Current-corpus documents (`has_legacy = FALSE`) have no fallback — a failed extraction goes
  straight to `date_source = "none"`, excluded from dedup blocking.
- Overrides tracked in `analysis/data/minutes_date_overrides.csv`, `date_source = "manual_corrected"`,
  evidence in `date_note` — tracked, not gitignored. Confirmed schema: `fac`, `filename`,
  `corrected_date`, `reason` (the `reason` text is what gets carried into `date_note` when the
  override is applied).
- **A document's own filename can itself be wrong**, independent of any extraction error — confirmed
  with the Geraldton `agm-minutes--june-25-2019-.docx` case (actually the 2018 AGM). The override
  mechanism handles this exactly the same way as an extraction error: correct the `meeting_date`,
  document the evidence, leave the extractor's logic untouched.

## Standing Governance Partnership Design

- **Operational definition:** one board producing one minute record filed under two or more FACs.
  Joint boards each filing their own separate minutes are NOT partners for this purpose.
- **Two-file architecture:** `governance_events.csv` is a dated event ledger, never joined to the
  master. `governance_membership.csv` is the only file joined to master, and only rows with
  `confidence == "confirmed"` participate in marking.
- **Date-window-then-shared-date method:** a group's `valid_from`/`valid_to` window gates
  eligibility first; only within-window dates get classified as shared vs. unique. This replaced an
  earlier group-membership-only approach that over-excluded standalone documents (see Partnership
  Dedup section above).
- Ambiguous cases (manual-review, date-unknown) default to **not excluded** — never silently
  dropped pending human resolution.

## Known Hospital-Specific Quirks

- **FAC 995 → 981:** legacy data error; 995 is not a real facility code, corrected to 981
  (Chatham-Kent Health Alliance) at staging time via an explicit documented map.
- **FAC 644 (Cornwall Hotel Dieu) = FAC 967 (Cornwall Community):** confirmed full duplicate
  (42/42 identical filenames), 967 canonical. Dropped at merge, not flagged.
- **FAC 978 (Kingston):** CLOSED July 23-25; duplicate-row bug found and fixed July 29 — see full
  section above. Surviving rows carry non-canonical `tier`/`dedup_status` values by deliberate
  decision (not rewritten). Root cause of the duplication itself not identified.
- **FAC 596 (Alliston Stevenson):** well represented in legacy but registry shows
  `access_flag: withdrawn` / `extraction_status: pending` — not in the current corpus at all. A
  coverage/backfill case, not a dedup case.
- **FAC 662 (Geraldton):** CLOSED July 29 — see full section above. One open item specific to this
  hospital: `minutes_current_dated.rds` was not updated by the merge (see Corpus State section).
- **FAC 952 (Lakeridge):** registry `minutes_url` is dead; correct live URL identified but not yet
  written back to the registry — see Lakeridge section above. Still open, next up.

## Open Items — Board Minutes Workstream

1. **Locate pre-2024 Lakeridge minutes** — not present on the current `lh.ca` page in any form.
   **Top priority, next session.**
2. **Confirm whether the 10 broken Umbraco-macro Lakeridge links are broken on the live site**,
   not just in our fetch — worth a Wayback Machine check for archived working versions if so.
3. **Update registry `minutes_url` for FAC 952** to the live `lh.ca` page (current value is dead).
4. **Append Geraldton's 90 documents to `minutes_current_dated.rds`** — discovered gap, not yet
   resolved; this merge only touched `minutes_index.csv`, `minutes_dedup_final.rds`, and
   `minutes_dedup_marked.rds`. Confirm first whether anything downstream actually depends on
   `minutes_current_dated.rds` directly.
5. **Investigate the FAC 978 duplicate-row bug's root cause** — not identified this session. Not
   blocking (the row-count fix is done), but worth knowing whether it could recur.
6. **Partnership dedup methodology documentation** — not yet written; see Partnership Dedup
   section above.
7. **`minutes_analytical_master.rds` and `minutes_analytical_master_gov_v2.rds` rebuild** — both
   still on the original pre-Kingston 3,386-row base, never updated to include Kingston OR
   Geraldton. When this rebuild happens, source from the now-corrected `minutes_dedup_final.rds`
   (3,510 rows) so the Kingston duplicate-row bug isn't reintroduced. Fold `_gov_v2`'s partnership
   columns into a canonical master, or keep versioned governance-joined files as a permanent
   separate layer — decision still open.
8. **Whether Kingston's boundary-contamination problem is KHSC-specific or broader** — check before
   the full ~1,879-document MinutesOnly batch runs against other combined agenda+minutes filers.
9. **`other_nonpdf_only`, `fetch_failed`, `no_links_found` FAC lists** from the July 27 scope check
   — none scheduled; noted in the Lakeridge section above for whenever coverage work resumes.

## Engineering Principles — Minutes-Specific

- FAC is always character, never numeric; never key/join/dedup on hospital name (names are fluid).
  (Note: the raw `minutes_index.csv` from `minutes_scrape.R` stores `fac` as `num` — coerce to
  character immediately on load; do not propagate the deviation.)
- No silent fallbacks in diagnostic or extraction code; hard-halt on unexpected state rather than
  guess.
- `bind_rows(lapply())` is house style, not `map_dfr()`.
- `print(x, n = ...)` is banned project-wide (see `CLAUDE_WORKING_PREFERENCES.md`) — use
  `print(as.data.frame(x), row.names = FALSE)`.
- Never iterate a `Date`-typed column with a base `for` loop — it silently strips the class.
  Iterate row indices of a lookup frame keyed on a pre-formatted character column instead.
- Board minutes scripts are client-side only (RStudio, Windows) — provide change instructions or a
  downloadable file, never assume direct edit access.
- **A document's filename is not authoritative evidence of anything** — not its date (standing
  rule), and as of the Geraldton AGM case, not even its own year. Treat filename-derived signals as
  leads to verify against the document's actual content, never as ground truth.
- **A pre-merge baseline row count documented in this file is not authoritative either** — the
  Kingston duplicate-row bug was found precisely because a merge script's `stopifnot()` read the
  live file's actual row count at runtime instead of trusting the number written here. Any future
  one-off merge script should do the same: read `nrow()` from the live file, never hardcode or
  assume the documented baseline.
- **When collapsing what looks like duplicate rows, verify every column matches within the group
  first** (not just a sampled subset) — hard-halt if any column disagrees, since that would mean
  they aren't true duplicates and shouldn't be collapsed.
