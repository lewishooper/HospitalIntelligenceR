---
project: HospitalIntelligenceR
workstream: minutes
type: workstream-state
date: 2026-07-26
---

# MINUTES_STATE.md

**Board Minutes Workstream — Detailed State**
*Last Updated: July 26, 2026*

> **What This File Is.** The detailed rolling state for the board minutes workstream — corpus
> counts, design decisions, per-hospital quirks, and what's left before the analytical master can
> be built. Split out from `PROJECT_STATE.md` on July 25, 2026 to keep the dashboard short. Pulled
> in deliberately when board minutes work is the active topic — not read automatically every
> session the way `PROJECT_STATE.md` is.
>
> **Caveat on this version.** Rebuilt from what was directly visible in the prior monolithic
> `PROJECT_STATE.md` (its first ~115 and last ~120 lines were readable in full; the middle,
> ~590 lines, was not) plus the July 25 session's own work. Individual hospital-specific narrative
> that lived only in that invisible middle section may be missing here — review against the git
> history of the old file if something feels absent.

---

## Corpus State — Post-Kingston (July 25, 2026)

Both corpora carry `meeting_date`, `date_source`, and `dedup_eligible`. Dating and dedup are
complete for legacy and current (non-Kingston) as of the prior session; Kingston (FAC 978) closed
that session.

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

**2,098 documents (was 2,064 pre-Kingston), 58 FACs (was 57), 2011-05-18 → 2026-06-04.**
100% dedup-eligible for the non-Kingston portion; Kingston's 34 rows appended with their own
already-computed dates (not re-extracted at merge time — see Kingston section below).

Tiers pre-dedup (pre-Kingston figures): minutesonly 1,861 · summary 167 · prescreen 32 · remainder 4.
Tiers post-dedup (pre-Kingston, in the master): minutesonly 1,482 · summary 146 · prescreen 30 · remainder 4.
Kingston adds a fifth tier, `kingston_minutesonly`: 34 documents, already deduped.

**Legacy / current overlap window: 2011-05-18 → 2022-12-15**, extended somewhat by Kingston's
2019–2026 current-corpus documents.

### Master Files

| File | Pre-Kingston | Post-Kingston (current) |
|---|---|---|
| `minutes_dedup_final.rds` | 3,386 | **3,420** |
| `minutes_dedup_marked.rds` (audit trail, incl. drops) | 3,803 | **3,859** |
| `minutes_current_dated.rds` | 2,064 | **2,098** |

`minutes_analytical_master.rds` **does not exist yet** — a separate, later-stage file from
`minutes_dedup_final.rds`. Gated on: internal date extraction for the full corpus (done for legacy
and non-Kingston current; done for Kingston; not yet re-confirmed as a single unified pass) and the
master build itself. The "LH prior corpus decision" gate referenced in older documents is resolved
— Skip is LH; the prior work at `E:\Governancefiles` is available material, not an external
dependency awaiting a decision.

---

## FAC 978 (Kingston Health Sciences Centre) — CLOSED, July 23–25, 2026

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

**FAC 978 is closed.** No open items remain specific to this hospital.

---

## Governance Partnerships — Confirmed Groups (as of July 26, 2026)

Operational definition: one board producing one minute record, filed under two or more FACs. The
partnership construct exists solely to eliminate duplicate-minutes reporting under different FACs —
nothing more is modeled or tracked than that.

Partnership status is determined **per document**, by whether its `meeting_date` is shared across
more than one FAC within a confirmed group — not by raw FAC/group membership alone. A confirmed
group can still contain a member with a substantial standalone (non-shared) history; see GG_002.
`minutes_partnership_dedup_mark.R` implements this and marks the non-master copy of each shared-date
cluster as `partnership_duplicate_exclude = TRUE` (mark-don't-delete; script written, **not yet
run** — see `SessionSummaryJuly262026.md`).

| Group | FACs | Master FAC | Valid From | Notes |
|---|---|---|---|---|
| GG_002 | 597, 626 | 626 (Carleton Place) | unbounded | Almonte (597) has 28 standalone meeting dates with no Carleton Place counterpart, alongside 17 genuinely shared dates — confirmed NOT fully rolled up |
| GG_003 | 638, 685, 723 | 723 (Matheson) | 2017-01-01 | MICS group — fully shared across all 87 meeting dates from 2017 onward; pre-2017 two-hospital composition not yet determined |
| GG_004 | 644, 967 | 967 (Cornwall Community) | unbounded | 644 also independently confirmed a full duplicate at corpus-merge time (42/42 identical filenames) — dedup and governance-partnership findings agree |
| GG_006 | 655, 663 | 663 (Goderich) | unbounded | |
| GG_011 | 709, 889 | 889 (Wingham) | unbounded | |
| GG_012 | 813, 983 | 983 (Huron Perth Healthcare Alliance) | unbounded | |

Remaining candidate groups (GG_001, GG_005, GG_007, GG_008, GG_009, GG_010) stay `suspected` in
`governance_membership.csv` — zero shared-minutes-document evidence found (`n_docs_current = 0`).

Master-FAC rule: within a confirmed group, the highest-numbered FAC is master — the join key other
group members' shared-date documents roll up under. This is a numbering convention only, not a
claim about institutional seniority (see GG_002, where Almonte has the longer independent history
but Carleton Place is numerically higher and therefore master).

`governance_membership.csv` and `governance_events.csv` live in `analysis/data/` (git-tracked,
hand-curated) — not `roles/minutes/outputs/` (gitignored, pipeline-regenerable).

**Follow-up logged for July 2027:** recheck MOH HIT status for the confirmed groups. As of
year-end 2025/2026 HIT data, GG_003's three FACs (638/685/723) are still listed as separate
entities despite confirmed joint governance since 2017-01-01 — a real discrepancy between
administrative registration and governance practice, worth stating explicitly if this reaches
publication. (Also tracked in Claude Project memory as of July 26, 2026.)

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
  `dedup_reason` columns — recoverable for audit, never silently gone.
- **Governance-partnership duplicates are a distinct category from this design**, added July 26,
  2026 — see the section above. The original dedup chain (content/fuzzy-adjacent, blocking-key
  based) never caught partnership duplicates and was never intended to; they require the
  shared-`meeting_date`-within-confirmed-group test instead.

## Standing Date Extraction Design

- **Three-tier hierarchy: extracted → legacy → nothing.** Filename date is deliberately never a
  fallback — a wrong date silently blocks against the wrong meeting, which is worse than no date.
  `filename_date` retained as an audit-only column, never promoted into `meeting_date`.
- Current-corpus documents (`has_legacy = FALSE`) have no fallback — a failed extraction goes
  straight to `date_source = "none"`, excluded from dedup blocking.
- Overrides tracked in `analysis/data/minutes_date_overrides.csv`, `date_source = "manual_corrected"`,
  evidence in `date_note` — tracked, not gitignored.

## Known Hospital-Specific Quirks

- **FAC 995 → 981:** legacy data error; 995 is not a real facility code, corrected to 981
  (Chatham-Kent Health Alliance) at staging time via an explicit documented map.
- **FAC 644 (Cornwall Hotel Dieu) = FAC 967 (Cornwall Community):** confirmed full duplicate
  (42/42 identical filenames), 967 canonical. Dropped at merge, not flagged. Also GG_004 in the
  governance partnerships table above — the two findings are independent and agree.
- **FAC 978 (Kingston):** see full section above. Closed.
- **FAC 596 (Alliston Stevenson):** well represented in legacy but registry shows
  `access_flag: withdrawn` / `extraction_status: pending` — not in the current corpus at all. A
  coverage/backfill case, not a dedup case.

## Open Items — Board Minutes Workstream

1. **Lakeridge (952) / Geraldton (662) scrape coverage gap** — see `PROJECT_STATE.md`, top priority
   for next session.
2. **Whether Kingston's boundary-contamination problem is KHSC-specific or broader** — check before
   the full ~1,879-document MinutesOnly batch runs against other combined agenda+minutes filers.
3. **Governance partnership curation — one script run remaining.** Six groups confirmed July 26
   (see table above). `minutes_partnership_dedup_mark.R` written but not yet run — next session
   should run it, review the console summary (especially any rows needing manual review), and
   decide whether the resulting `minutes_analytical_master_gov_v2.rds` becomes the file downstream
   descriptive workstreams source from. Full narrative in `SessionSummaryJuly262026.md`.
4. Analytical master build itself — not yet started; needs a confirmed single unified date-extraction
   pass across the now-Kingston-inclusive corpus before that build begins, and now also depends on
   deciding how the governance-partnership-marked file (item 3) relates to the plain analytical
   master.

## Engineering Principles — Minutes-Specific

- FAC is always character, never numeric; never key/join/dedup on hospital name (names are fluid).
- No silent fallbacks in diagnostic or extraction code; hard-halt on unexpected state rather than
  guess.
- `bind_rows(lapply())` is house style, not `map_dfr()`.
- `print(x, n = ...)` is banned project-wide (see `CLAUDE_WORKING_PREFERENCES.md`) — use
  `print(as.data.frame(x), row.names = FALSE)`.
- Never iterate a `Date`-typed column with a base `for` loop — it silently strips the class.
  Iterate row indices of a lookup frame keyed on a pre-formatted character column instead.
- Board minutes scripts are client-side only (RStudio, Windows) — provide change instructions or a
  downloadable file, never assume direct edit access.
