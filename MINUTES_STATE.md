---
project: HospitalIntelligenceR
workstream: minutes
type: workstream-state
date: 2026-08-28
---

# MINUTES_STATE.md

**Board Minutes Workstream — Detailed State**
*Last Updated: August 28, 2026*

> **What This File Is.** The detailed rolling state for the board minutes workstream — corpus
> counts, design decisions, per-hospital quirks, and what's left before the analytical master can
> be finalized. Split out from `PROJECT_STATE.md` on July 25, 2026 to keep the dashboard short.
> Pulled in deliberately when board minutes work is the active topic — not read automatically every
> session the way `PROJECT_STATE.md` is.
>
> **Update, August 28, 2026.** Taxonomy re-parse plus a review of the three TestCode scripts
> against it — see the "Domain-Match Funnel" section below for full detail, summarized here:
> 1. **`board_taxonomy_reference.rds` re-parsed from `BoardDecisionTaxonomy.md` v2.** New parser
>    (`taxonomy_parse_v2.R`) — the old one is untraceable in project knowledge/`RESOURCES.md`,
>    same pattern as `minutes_analytical_master.R` (Aug 2). 45 specific items across 9 domains
>    confirmed; also produces `board_taxonomy_procedural.rds` and `board_taxonomy_coding_rules.txt`.
> 2. **In-Camera / Closed Meeting conflict found and resolved** (Skip's direction): Stage 0 was
>    fully excluding in-camera mentions before Stage 2 ever saw them, but v2 wants them tracked as
>    a Flag-Only frequency signal, not excluded. Content was never at risk either way — the
>    extraction mandate already ensures actual closed-session content is never captured from
>    source; this is about counting the *mention* of going in-camera in the public open minutes.
>    Fixed in `step0_extract_structure.R` and `step2_domain_match_poc.R`.
> 3. **Domain-name canonicalization locked down across all 9 domains** (Skip's direction, broader
>    than the original single-domain ask): the `Corporate/Constitutional` vs
>    `Corporate / Constitutional` drift (Coding Rule 4) was a symptom of two independently-typed
>    files drifting, not a punctuation problem specific to that one domain. Locked down an ASCII
>    snake_case slug (e.g. `Corporate_Constitutional`) as the canonical/matching identifier for all
>    nine domains, generated once by the parser, never hand-retyped — with the original
>    human-readable heading kept as `domain_display` for prose/chart/publication use only.
>    `DOMAIN_KEYWORDS` updated to match; verified programmatically identical to the parser's output.
> 4. **Workstream A's sign-off, against real flagged sample rows from the 100-unit review — DONE,
>    same day.** Skip uploaded the actual `step2_domain_match_test_qwen3_32b.csv` from the Aug
>    24/26 TestCode run and we checked every cited unit against its real text (not just the
>    taxonomy document's abstract reasoning). Findings:
>    - **Coding Rule 1 (committee-minutes-receipt), units 6/8/11/16/17:** 4 of 5 confirm cleanly —
>      thin/no-content committee reports (Professional Staff Association, Corporate Resources
>      Committee, VP Operations and Capital Planning, Governance Committee) that got `NONE` now
>      correctly route by committee subject-matter. **One flagged, not resolved:** unit 17
>      (952_2021-09-16) has a heading/body mismatch ("Resources Committee" heading, "Governance
>      Committee" body text) that looks like a Stage 0 unit-boundary issue, not purely a Stage 2
>      domain call — needs a manual look, not assumed fixed by Rule 1 alone. See Open Items.
>    - **Governance & Compliance → Oversight, units 4/11/13/26/30/36 + the named 888_2017-09-26
>      disagreement:** all confirmed as Oversight-pattern content (Chair updates, CEO-report
>      "kudos," a second real in-camera/closed-session mention beyond the originally-cited case).
>      **Policy confirmed, same day:** three of these (11 → 804_2012-10-03, 26 → 662_2025-09-02, 13
>      → 596_2017-10-05) were *already* classified Executive Leadership under v1 — not `NONE`, not
>      wrong in the old sense — but are exactly the pure CEO/Chair report-receipt content v2's
>      narrower Executive Leadership was designed to move out. **Confirmed as policy: pure
>      report-receipt reclassifies from Executive Leadership to Oversight even where the old answer
>      wasn't `NONE`.** This is a real, material behavior change from v1, not just a fix to missed
>      cases — flagging it here so it isn't mistaken for "no change needed" later.
>    - **In-Camera fix confirmed with two independent real examples**, not just the one named case:
>      "Motion... adjourns to the Executive In-Camera Session" (RESTRICTED IN-CAMERA heading) and
>      "the Board moved into closed session" (Closed Session heading) — both were `NONE`, both
>      should now be Oversight → In-Camera/Closed Meeting (Flag-Only).
>    - **Unit 14 ambiguity resolved — methodological finding, not a taxonomy problem.** `unit_id`
>      resets per meeting (Stage 0 numbers each meeting's own units starting at 1), so "unit 14"
>      appears 5 times in the 100-row sample with unrelated content each time. Checked all five:
>      the Liaison Committee case (928_2017-09-26) confirms the Community Relations & Partnerships
>      routing from Aug 27; the named CEO's-Report case (888_2017-09-26) confirms Oversight; a
>      patient-compliment case (626_2026-01-27) was already correctly Quality & Patient Safety, no
>      change; two others (next-meeting logistics, a title-only Research Committee reference) are
>      correctly `NONE` — genuinely no content to classify, not a Rule 1 miss. **Any future
>      citation of "unit N" needs a `meeting_id` attached, or it's ambiguous** — worth adopting as a
>      standing convention for any future manual review.
>    - **Cross-domain rule, 826_2026-03-12 #8:** confirmed exact match to the taxonomy doc's own
>      citation (accreditation presentation; `domain_hint` said Quality & Patient Safety + Risk
>      Management, LLM said Governance & Compliance). Confirmed the *principle* is right — this
>      case should get 2 domains once Workstream B exists, not evidence that the current
>      single-domain output is broken.
>    - **Gate assessment: closed.** Both halves of Workstream A's gate (re-parse + sign-off against
>      real sample rows) are done. Workstream B (multi-domain output) and Workstream C
>      (Coding-Rules-into-prompt) are cleared to start, subject to the Aug 27 sequencing note
>      (Workstream A's later validation steps — re-running the 100-unit sample, then the
>      full-corpus run — should still wait for the Lakeridge-triggered master rebuild).
> 5. Physical TestCode migration into the repo — still not confirmed, unrelated to the gate closing.
> 6. Full writeup: `DomainMatchScriptsReview_2026-08-28.md` (scope note there is now superseded by
>    the sign-off above — Workstream B/C are no longer "correctly gated," they're cleared to start).
>
> **Update, August 27, 2026.**
> 1. **TestCode pilot reached a GO decision (Aug 26)** on an LLM-based domain-match approach (a
>    Stage 0–3 bottom-up funnel) for classifying board minutes against the Decision Taxonomy, and a
>    migration plan into this project's `minutes` role was drafted. New major section below,
>    "Domain-Match Funnel (Board Decision Taxonomy)."
> 2. **`BoardDecisionTaxonomy.md` revised to v2**, implementing all 8 items from Workstream A of the
>    TestCode Post-Review plan — a new Oversight sub-tier under Governance & Compliance, a new
>    9th domain (Community Relations & Partnerships), a general (not item-specific) cross-domain
>    output rule, and three new specific items (In-Camera/Closed Meeting, Mandated Compliance
>    Reports, Accreditation, Redevelopment). All of Skip's judgment calls in the draft reviewed and
>    confirmed same day — no open judgment calls remain in the document.
> 3. **Not yet re-parsed into `board_taxonomy_reference.rds`.** The existing parser was tied to the
>    superseded two-pass pipeline and doesn't handle v2's new `Sub-Tier` column or its restructured
>    non-tabular sections (Coding Rules, Procedural Markers). **Flagged as the concrete next
>    blocking step — see Open Items and the new section below.**
> 4. Confirmed no schema mismatch (TestCode's assumed `minutes_analytical_master.rds` schema matches
>    the live master exactly), no predecessor domain-matching code in the `minutes` role to
>    reconcile against, and no script-naming collision with the port.
> 5. **Physical file migration into `E:/HospitalIntelligenceR/roles/minutes/` is Skip's pending local
>    step** — not yet confirmed done as of this session.
>
> **Correction/Update, August 2, 2026.**
> 1. **This file briefly appeared unavailable in project knowledge earlier today** — read
>    successfully earlier in the session, then not. Cause confirmed: Skip added a refreshed copy
>    and deleted the old one, and project knowledge's sync caught mid-transition. The file was
>    never actually lost, and this is unrelated to the repository-purge investigation in
>    `FILE_INVENTORY_CHECK.md` — noted here only because the timing briefly looked alarming before
>    Skip clarified it.
> 2. **`minutes_analytical_master.R`** — the script that builds `minutes_analytical_master.rds` —
>    was separately untraceable in project knowledge and in `RESOURCES.md`'s archive manifest (see
>    `FILE_INVENTORY_CHECK.md`). Skip located and uploaded it directly.
> 3. **`minutes_analytical_master.rds` successfully rebuilt: 3,510 rows**, sourced from the
>    corrected Kingston-fixed, Geraldton-inclusive `minutes_dedup_final.rds`. Three patches applied
>    to the recovered script — full detail in the Master Files table and script-recovery note below.
> 4. **A new, previously undocumented symptom of the Kingston row anomaly was found:** 34 rows also
>    carry `corpus = NA`, not just the already-documented `tier`/`dedup_status` vocabulary mismatch.
>    Patched narrowly in `minutes_analytical_master.R`; root cause still not identified — see the
>    FAC 978 addendum below.
> 5. **W1 (Corpus Demographics / descriptive review) built** — two new scripts, publication figures
>    anonymized at the hospital level. New section near the bottom of this file.
>
> **Caveat carried forward from July 25.** Rebuilt from what was directly visible in the prior
> monolithic `PROJECT_STATE.md` (its first ~115 and last ~120 lines were readable in full; the
> middle, ~590 lines, was not) plus subsequent sessions' own work. Individual hospital-specific
> narrative that lived only in that invisible middle section may be missing here — review against
> the git history of the old file if something feels absent.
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

## Corpus State — Post-Kingston-Fix-and-Geraldton (July 29, 2026; master rebuilt August 2, 2026)

Both corpora carry `meeting_date`, `date_source`, and `dedup_eligible`. Dating and dedup are
complete for legacy and current as of July 29. **Kingston (FAC 978) closed July 23-25, found
to have an undetected duplicate-row bug and corrected July 29 (see its section below, with an
August 2 addendum on a related symptom). Geraldton (FAC 662) closed July 29 (see its section
below) — merge into `minutes_dedup_final.rds`, `minutes_dedup_marked.rds`, and `minutes_index.csv`
is complete.**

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
vocabulary, just to fix the row count. **Related symptom found August 2: `corpus` was also `NA` for
these same rows — see the FAC 978 addendum.**
Geraldton's tier is `minutes` (not `minutesonly` — see its section below): 90 documents, now merged
into `minutes_dedup_final.rds` / `minutes_dedup_marked.rds`.

**Legacy / current overlap window: 2011-05-18 → 2022-12-15**, extended somewhat by Kingston's
2019–2026 current-corpus documents.

### Master Files

| File | Pre-Kingston | Documented post-Kingston (was WRONG, see July 29 correction) | **Confirmed, July 29 (post Kingston-fix + Geraldton)** | **August 2, 2026** |
|---|---|---|---|---|
| `minutes_dedup_final.rds` | 3,386 | 3,420 | **3,510** | unchanged, 3,510 |
| `minutes_dedup_marked.rds` (audit trail, incl. drops) | 3,803 | 3,859 | **3,950** | unchanged, 3,950 |
| `minutes_current_dated.rds` | 2,064 | 2,098 | **2,098 — Geraldton NOT yet appended here, see open gap above** | unchanged, still not appended |
| `minutes_analytical_master.rds` | — | 3,386 rows × 10 columns — unchanged since July 25; never rebuilt to include Kingston OR Geraldton (`fac`, `MOHMasterName`, `type`, `type_group`, `filename`, `meeting_date`, `corpus`, `tier`, `local_path`, `full_text`) | still 3,386 — rebuild still pending | **3,510 — rebuilt, sourced from the corrected `minutes_dedup_final.rds`. See script-recovery note below.** |
| `minutes_analytical_master_gov_v2.rds` | — | 3,386 — built July 27, same pre-Kingston base as above (adds `group_id`, `master_fac`, `partnership_dedup_status`, `partnership_duplicate_exclude`; see Partnership Dedup section) | still 3,386 — rebuild still pending | **still 3,386 — NOT rebuilt this session. Now the only master file still on the stale base; next up.** |

**Script-recovery note, August 2.** `minutes_analytical_master.R` was untraceable in project
knowledge and unlisted in `RESOURCES.md` until Skip located and uploaded it directly. Confirmed
against everything previously inferred about the master's schema: `MOHMasterName` = registry
`name`, `corpus` is a real source column with values `"legacy"`/`"current"`, and `type_group` uses
a 4-group hyphenated scheme (`Teaching`, `Community-Large`, `Community-Small`, `Specialty`) —
**distinct from the strategy pipeline's 5-group em-dash scheme** (`00_prepare_data.R`). Two
different `type_group` vocabularies for two different roles; do not conflate.

Three patches applied before it would run against the current corpus:
1. **Removed the pinned `stopifnot(nrow(d) == 3386)`.** Almost certainly a debugging tripwire from
   an earlier session, not an intentional design choice — a hardcoded row count goes stale the
   moment the corpus grows again. Replaced with a non-empty-read check plus a logged actual count.
2. **Added `rm(list = ls())`** as the first line, matching the standard opener used across the
   other minutes scripts.
3. **Patched a `corpus`-column NA gap:** 34 rows came through with `corpus = NA` rather than
   `"legacy"`/`"current"`, tripping the script's own validation `stopifnot`. Diagnosed via
   `table(d$corpus, useNA = "always")` then `table(d$fac[is.na(d$corpus)])` — confirmed all 34 are
   FAC 978 (Kingston), and Kingston's added documents are current-side per this file's own July
   23-25 close-out narrative. Patched to `corpus = "current"` for those rows specifically, with a
   hard-halt if NA `corpus` ever appears on any FAC other than 978. **This is a downstream patch,
   not a root-cause fix** — whatever produced this gap lives upstream, in `minutes_dedup_final.rds`
   itself (or whatever process wrote to it), and is still unidentified. See the FAC 978 addendum.

**Why the master files sat uncontaminated-but-stale for so long:** they were built from the
pre-Kingston 3,386-row base and simply never rebuilt between July 25 and August 2 — an
already-known, already-documented gap, not something newly discovered. The base
`minutes_analytical_master.rds` is now current as of August 2; `minutes_analytical_master_gov_v2.rds`
is the one file still carrying the stale 3,386-row base and needs the same treatment next.

**Open finalization decision (not yet made):** whether the partnership columns in
`minutes_analytical_master_gov_v2.rds` get folded into a single canonical
`minutes_analytical_master.rds`, or whether versioned governance-joined files remain a permanent
separate layer downstream of it. The "LH prior corpus decision" gate referenced in older documents
is resolved — Skip is LH; the prior work at `E:\Governancefiles` is available material, not an
external dependency awaiting a decision.

---

## Governance Partnership Dedup — CLOSED (July 27, 2026); rerun against current base still pending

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

**Run confirmed clean, July 27 (against the pre-Kingston, pre-Geraldton 3,386-row master):**
- Integrity checks passed (no FAC in >1 confirmed group; single `minutes_filed_under` per group).
- 3,386 rows in / 3,386 out — no fan-out.
- Zero `unclassified_investigate` rows (the hard-halt safety net never fired).
- Zero rows needing manual review.
- **260 documents flagged `partnership_duplicate_exclude = TRUE`.**

**Note added August 2:** this run's 3,386-row basis is now stale relative to the rebuilt
3,510-row `minutes_analytical_master.rds`. `minutes_partnership_dedup_mark.R` will need to be
re-run against the current base once `minutes_analytical_master_gov_v2.rds` itself is rebuilt (see
Open Items) — not done this session.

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
2. **`minutes_analytical_master.rds` finalization — base file DONE, August 2.** The base master now
   incorporates the corrected (post-duplicate-fix) Kingston counts as well as Geraldton.
   `minutes_analytical_master_gov_v2.rds` still needs the same rebuild, followed by a re-run of
   `minutes_partnership_dedup_mark.R` against the new base — neither done yet.

---

## FAC 978 (Kingston Health Sciences Centre) — CLOSED July 23-25, 2026; duplicate-row bug found and fixed July 29, 2026; related symptom found and patched August 2, 2026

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
That was correct as far as it went — but see the July 29 addendum immediately below, and the
further August 2 addendum after it.**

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

### Addendum, August 2, 2026 — related symptom found and patched, root cause still open

Building `minutes_analytical_master.rds` against the corrected 3,510-row `minutes_dedup_final.rds`
surfaced a further symptom of the same unresolved anomaly: the same 34 FAC 978 rows that carry
`tier = NA` also carry **`corpus = NA`**, rather than `"legacy"`/`"current"`. Not previously
documented — the July 29 diagnostic focused on `tier`/`dedup_status`, and nothing in that session's
work read or validated the `corpus` column specifically.

Confirmed via `table(d$corpus, useNA = "always")` then `table(d$fac[is.na(d$corpus)])`: all 34 are
FAC 978, consistent with the already-known pattern. Since these are Kingston's current-side
documents per the July 23-25 close-out narrative above, `corpus = "current"` is the correct value.

**Patched in `minutes_analytical_master.R` itself** — `corpus` set to `"current"` for
`fac == "978" & is.na(corpus)`, with a hard-halt if NA `corpus` ever appears on any other FAC. This
is a downstream patch in the master-build script, **not a fix to `minutes_dedup_final.rds` itself**.
The root cause producing both the `tier`/`dedup_status` mismatch and this `corpus` gap is still not
identified — same open item as July 29, now with one more confirmed symptom. Whatever script
originally wrote these 34 rows into `minutes_dedup_final.rds` is itself one of the scripts flagged
as unaccounted-for in `FILE_INVENTORY_CHECK.md`; finding it would likely resolve both symptoms at
once rather than requiring separate patches each time a new downstream script surfaces another one.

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
- **No update this session** — still blocking the broader project/minutes-state sync it was already
  blocking before August 2.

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

## W1 Descriptive Review — Built, August 2, 2026

Purely descriptive corpus profile — coverage, timespan, word count, meeting frequency, term
frequency. No lexicon, no LLM classification, no analytical/inferential claims. Feeds the
corpus-description section of Paper 2 ("Strategy and Board Decisions"). Built across two scripts,
both writing to `roles/minutes/outputs/figures/exploratory/` (exploratory tier, not yet
publication-final).

**`minutes_descriptive_review.R`** — coverage, timespan, word count, meeting frequency:
- Coverage and timespan figures were reworked mid-build for publication: no hospital names or FACs
  in any output figure — one unlabeled point per hospital, grouped by `type_group` only. Known
  coverage gaps (e.g. Lakeridge) marked by shape, not name.
- Word count extended to three views: distribution (histogram), average by hospital type (bar +
  SE), and average over time by hospital type (line, raw yearly means only — no smoothing/modeling,
  to stay on the descriptive side of the descriptive/inferential line). The over-time chart's colour
  palette is a local override, not the project's fixed `type_colours` — the fixed palette's teal
  (Community-Large) and green (Specialty) were found illegible once lines overlapped on a time
  series. One-off, documented in the script; the fixed palette stays authoritative everywhere else.
- Meeting frequency built as originally scoped, with 2020 (COVID) flagged explicitly rather than
  smoothed over.
- Section 5 (known limitations) is intentionally prose-only, not code — not yet drafted, deferred
  until the actual figures have been reviewed.

**`minutes_wordcloud_toptrends.R`** — corpus-wide word cloud and top-20-words-by-period table:
- Originally built as a 4-panel cloud faceted by hospital type; replaced with a single corpus-wide
  cloud (150 terms, frequency-coloured, 10×10in, poster/cover candidate) after the per-type
  comparison proved not useful — separate top-frequency clouds mostly surfaced the same generic
  operational words in every panel, at real compute cost.
- Stopword list combines standard English stopwords, a hand-built governance-procedural list
  (moved, seconded, carried, quorum, etc.), a generic org-boilerplate list, and every word appearing
  in any registry hospital name — the last specifically to prevent a hospital re-identifying itself
  through its own name showing up prominently in the cloud. Flagged in the script as a first pass,
  not a settled taxonomy.
- Top-20-words-by-period table uses dynamic 5-year time bins spanning the corpus's actual date
  range (not the strategy pipeline's Pre-COVID/Early-Recovery/Current era scheme, which only covers
  2018-2026 and would drop most of the minutes legacy corpus), and ranks by rate per 10,000 tokens
  within each bin rather than raw count, so a bin with more documents doesn't mechanically dominate.
- **Table rendering bug resolved.** Initially rendered black text on a near-black background —
  the same defect flagged as an open item on July 29 ("needs `sessionInfo()` output before
  patching"). `sessionInfo()` collected this session: no `webshot`/`webshot2`/`chromote` loaded,
  ruling out a headless-browser dark-mode theory — `flextable::save_as_image()` is using its native
  `ragg`/`gdtools` raster path instead. Root cause in that raster path not conclusively identified,
  but explicitly forcing `bg = "white"` / `color = "black"` on every table part (not just
  header/footer) resolved it. Confirmed working.

**Possible next step, not built:** a distinctiveness/keyness measure (words disproportionately
common in one hospital type relative to the others) would likely surface real foci differences
better than the abandoned parallel top-frequency clouds. Offered, not yet requested.

Figures/tables written: `descrev_01_coverage_by_type.png`, `descrev_01b_coverage_by_type_tier.png`,
`descrev_02_timespan_by_type.png`, `descrev_03_wordcount_hist.png`,
`descrev_03b_wordcount_by_type.png`, `descrev_03c_wordcount_trend_by_type.png`,
`descrev_04_frequency_by_year.png`, `descrev_05_wordcloud_corpuswide.png`,
`tbl_descrev_top20_by_period.png`.

Full session narrative: `SessionSummary2026-08-02.md`.

---

## Domain-Match Funnel (Board Decision Taxonomy) — TestCode Pilot Migration, August 26-27, 2026

**Background.** `TestCode` (`E:/TestCode/`) was a deliberately isolated pilot — sole purpose: prove
out Claude Code end-to-end, and produce a first real answer to "quantify board effort via the
Decision Taxonomy (domain × action-type × authority-tier), per meeting." An original two-pass
taxonomy-first classification approach (Pass 1 screens all 35 items, Pass 2 verifies each with a
quote) hit a whack-a-mole prompt-tuning pattern (Aug 15-20) and was paused. Reframed Aug 21-22 into
a bottom-up **Stage 0-3 funnel**: Stage 0 (extract/segment, deterministic, no LLM), Stage 1 (broad
activity classification — not built), Stage 2 (domain match), Stage 3 (specific-item match — not
built). Stage 0 ran at 1000-meeting scale (Aug 24); a Stage 2 domain-match POC ran 100 real units
against a local LLM (`qwen3:32b`) the same day, estimating ~57% eligible-unit coverage (vs. ~38%
for the prior keyword-hint dictionary) at 93% agreement where comparable.

**GO decision, August 26.** A 100-unit manual review of the Stage 2 POC's output confirmed the
LLM-based domain match as the adopted baseline over the keyword-hint dictionary (68% clean-correct,
86% correct-or-acceptable). Five recurring, nameable error causes were identified from the 14% that
weren't clean wins — not scattered noise, which is what made scaling worth the investment. A
`TestCode — Stage 2+ Development Plan (Post-Review)` was drafted the same day, defining four
workstreams: **A** (taxonomy revision — blocking, do first), **B** (multi-domain output capacity),
**C** (prompt/model tuning for the local LLM), **D** (Stage 0 follow-ups — non-blocking).

**Migration plan, August 26.** A migration document was drafted covering the port from `TestCode`
into this project's `minutes` role. Ready-to-port scripts identified: `step0_extract_structure.R`,
`step0_batch_run.R`, `BoardDecisionTaxonomy.md` (pending Workstream A revision),
`step2_domain_match_poc.R`, `claude_step2_build_review_workbook.R`. Reference-only docs identified
(Pilot Project Plan, Session Handoff Summary, Paradigm Reframe Framing Note, Stage 0 Design &
Prototype Results, Stage 2 POC Results, the Post-Review plan, the migration document itself) —
recommended for a `RevisedWorkplan` folder in project knowledge. Superseded two-pass pipeline files
(`step3c_two_pass.R` and variants) identified for archive-don't-delete, not port. **Physical
migration (copying files into `E:/HospitalIntelligenceR/roles/minutes/`, archiving the two-pass
work, committing) is Skip's local step — not yet confirmed done.**

**Pre-flight checks, August 27 — no blockers found:**
- **Schema check: no mismatch.** TestCode's assumed `minutes_analytical_master.rds` schema (`fac`,
  `MOHMasterName`, `type`, `type_group`, `filename`, `meeting_date`, `corpus`, `tier`, `local_path`,
  `full_text`) matches the live master exactly.
- **No predecessor domain-matching code found in the `minutes` role.** `minutes_classify.R` is a
  document-level classifier (`doc_class`: minutes/summary_minutes/agenda/other) — a different job
  from Stage 2's unit-level 8(now 9)-domain match. Nothing to archive or reconcile against.
- **No naming collision** — real `minutes` role scripts use a `minutes_` prefix; TestCode's
  `step0_`/`step2_` naming doesn't collide.
- **Adjacent-taxonomy note (not a conflict, but worth documenting explicitly):** the `minutes`
  role's W3 workstream already uses a *different* taxonomy — LH's 16-area board-foci lexicon — for a
  related-but-distinct purpose (descriptive topic prevalence over time, not decision/effort
  quantification). The "start here" pointer doc for the migrated files should name this distinction
  so a future reader doesn't try to merge the two taxonomies.
- **Sequencing flag:** the live `minutes_analytical_master.rds` is due for another rebuild once
  Lakeridge (952) responds (see Corpus State / Open Items above — this also touches the
  `minutes_current_dated.rds` Geraldton gap and the `_gov_v2` rebuild). Workstream A itself (pure
  taxonomy-document editing) is unaffected, but Workstream A's own Step 3 (re-run the 100-unit
  sample against the revised prompt/taxonomy) and Step 6 (full-corpus run) should sequence *after*
  that rebuild, not before, to avoid validating against soon-to-be-superseded rows.
- **Roadmap placement — open, not blocking.** "Quantify board effort via domain × action-type ×
  authority-tier" isn't currently named in the five-paper roadmap or the W1-W6B analytics menu.
  Worth deciding whether it feeds Paper 2, becomes a new analytics-menu item, or stands alone,
  before this accumulates more scope.

### Workstream A — Taxonomy Revision: v2 drafted and confirmed, August 27, 2026

`BoardDecisionTaxonomy.md` revised to v2 (currently a standalone draft,
`BoardDecisionTaxonomy_v2_DRAFT.md`), implementing all 8 items from the Post-Review plan's
Workstream A §3.1:

1. **Oversight** added as a sub-tier of Governance & Compliance (not a standalone domain, per the
   Post-Review plan's stated lean) — absorbs CEO/Chair reports, board education, and other
   informational/monitoring activity previously ill-fitted into Executive Leadership's narrow
   approval framing. 5 items, including a deliberate general catch-all item (confirmed by Skip).
2. **Procedural marker rule** added (Coding Rule 3) — procedural units still never get a domain,
   but should be explicitly tagged (`is_procedural = TRUE`) rather than silently dropped. A
   canonical procedural-category reference table added at the document's end.
3. **Committee-minutes-receipt rule** added (Coding Rule 1) — classify by the committee's own
   subject-domain regardless of whether discussion is recorded.
4. **In-Camera / Closed Meeting** added as a new item under Governance & Compliance → Oversight,
   using a new "Flag-Only" Action Type (tracks frequency even when content is redacted/unknown).
5. **Mandated Compliance Reports** (HSAA and similar) added under Governance & Compliance →
   Oversight.
6. **Cross-domain output capability** added as a general Stage 2 rule (Coding Rule 2) — corrected
   same-day per Skip's direction after an initial draft wrongly attached fixed domain pairings to
   specific taxonomy items. Corrected version: any two domains may co-occur for **any** unit if its
   actual content independently, substantively supports both — capped at 2, gated by two guardrails
   against becoming a general hedge. Not item-specific, and can't be: Stage 2 only matches domains,
   specific items aren't matched until Stage 3. Accreditation and Redevelopment/Capital Projects are
   documented as the real-world cases that motivated the rule, and are earmarked as source material
   for Workstream C.2's few-shot examples — both now live as ordinary single-domain taxonomy rows.
7. **Community Relations & Partnerships** added as a new 9th domain (confirmed by Skip) — three
   items: Volunteer program governance, Committee liaison reports (routes unit 14 here, confirmed),
   and **Partnerships reports and updates** (added per Skip's direction — Receive-Report /
   Accountability / Ontario Health / LHINs).
8. **Corporate/Constitutional domain-name canonicalization** documented as Coding Rule 4 — the fix
   belongs in `DOMAIN_KEYWORDS` and other source files (the taxonomy doc's own heading was already
   correctly spelled).

All Skip-facing judgment calls in the draft (Oversight catch-all, Community Relations domain,
Liaison Committee routing) reviewed and confirmed by Skip, August 27. **No open judgment calls
remain in the document.**

**Status as of Aug 28 — Workstream A gate CLOSED:**
- ~~**Re-parse into `board_taxonomy_reference.rds`.**~~ **Done Aug 28** — new parser
  (`taxonomy_parse_v2.R`; the old one was untraceable, not recovered). 45 items across 9 domains,
  Sub-Tier column, Coding Rules, and Procedural Markers all parse cleanly. Two additional
  conflicts surfaced during the accompanying script review and were resolved with Skip's
  direction (In-Camera exclusion, domain-name canonicalization across all 9 domains) — see
  `DomainMatchScriptsReview_2026-08-28.md` for full detail.
- **Save v2 into the project and re-upload to project knowledge**, replacing v1 — still not done,
  currently only exists as the delivered draft file, not yet a tracked project document.
- ~~**Workstream A's actual gate.**~~ **Closed Aug 28.** Skip's sign-off against real flagged
  sample rows from the 100-unit review is done — checked against the actual
  `step2_domain_match_test_qwen3_32b.csv`, not just the taxonomy document's abstract reasoning.
  Full findings in the "Update, August 28, 2026" block above and in
  `DomainMatchScriptsReview_2026-08-28.md`. One follow-up surfaced, not blocking the gate: unit 17
  / meeting 952_2021-09-16 has a Stage 0 heading/body mismatch worth a manual look (see Open Items).
  **Workstream B (multi-domain output) and Workstream C (Coding Rules into the prompt) are now
  cleared to start**, subject to the existing sequencing note (wait for the Lakeridge-triggered
  master rebuild before re-running the 100-unit sample or the full-corpus run).
- **`Community_Relations_Partnerships`'s `DOMAIN_KEYWORDS` entries are a first guess** (`VOLUNTEER`,
  `LIAISON COMMITTEE`, `PARTNERSHIP`, `ONTARIO HEALTH`, `LHIN`), added Aug 28 alongside the domain
  re-parse — not validated against the corpus, flagged for review same as any keyword-list
  expansion.
- **New standing convention, Aug 28:** any future citation of "unit N" from a Stage 2 sample must
  include the `meeting_id` — `unit_id` resets per meeting (Stage 0 numbers each meeting's own units
  starting at 1) and is not globally unique. A bare unit number is ambiguous on its own, confirmed
  by checking this file's own citations against the real 100-unit CSV.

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
  decision (not rewritten); a related `corpus = NA` symptom on the same 34 rows was found and
  patched (downstream only) August 2. Root cause of the underlying duplication itself still not
  identified.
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
5. **Investigate the FAC 978 row anomaly's root cause** — still not identified as of August 2, now
   with two confirmed symptoms (`tier`/`dedup_status` mismatch, and `corpus = NA`) both traced to
   the same 34 rows. Not blocking (both symptoms are patched downstream), but worth knowing whether
   it could recur, and whether the same script produced both. Likely the same script flagged as
   unaccounted-for in `FILE_INVENTORY_CHECK.md`.
6. **Partnership dedup methodology documentation** — not yet written; see Partnership Dedup
   section above.
7. **`minutes_analytical_master_gov_v2.rds` rebuild** — the base `minutes_analytical_master.rds`
   was rebuilt August 2 (3,510 rows), but `_gov_v2` is still on the stale pre-Kingston 3,386-row
   base. Once rebuilt, `minutes_partnership_dedup_mark.R` needs re-running against it — the July 27
   run's 260-document partnership-exclude result is only confirmed valid against the old base. Fold
   `_gov_v2`'s partnership columns into a canonical master, or keep versioned governance-joined
   files as a permanent separate layer — decision still open.
8. **Whether Kingston's boundary-contamination problem is KHSC-specific or broader** — check before
   the full ~1,879-document MinutesOnly batch runs against other combined agenda+minutes filers.
9. **`other_nonpdf_only`, `fetch_failed`, `no_links_found` FAC lists** from the July 27 scope check
   — none scheduled; noted in the Lakeridge section above for whenever coverage work resumes.
10. **W1 descriptive review Section 5 (known limitations)** — intentionally left prose-only, not
    yet drafted. Do once the built figures have actually been reviewed, not before.
11. **Repository gap-hunt still in progress** (`FILE_INVENTORY_CHECK.md`) — one recovery confirmed
    (`minutes_analytical_master.R`); the Kingston/Geraldton/partnership-dedup script chain remains
    unaccounted-for in project knowledge and `RESOURCES.md`.
12. ~~Re-parse `BoardDecisionTaxonomy.md` v2 into `board_taxonomy_reference.rds`~~ **Done Aug 28** —
    new parser (`taxonomy_parse_v2.R`), old one untraceable/not recovered. See the Domain-Match
    Funnel section above for the two additional conflicts (In-Camera, domain-name
    canonicalization) found and resolved during the accompanying script review.
    ~~**Still open: sign-off against real sample rows.**~~ **Done Aug 28** — see the "Update,
    August 28" block near the top of this file. **Workstream A's gate is closed.**
13. **Confirm physical TestCode migration into `E:/HospitalIntelligenceR/roles/minutes/`** per the
    Migration Document — copy the ready-to-port scripts, archive superseded two-pass files under
    `archive/two_pass_superseded/`, commit. Not yet confirmed done.
14. **Sequence Workstream A's Step 3 (re-run the 100-unit sample) and Step 6 (full-corpus run) after
    the pending Lakeridge-triggered master rebuild**, not before — otherwise validation runs against
    `minutes_analytical_master.rds` rows that are about to be superseded.
15. **Decide roadmap placement** for the "quantify board effort" domain-match workstream — Paper 2
    addition, new analytics-menu item, or standalone. Not blocking, worth resolving before scope
    grows further.
16. **Re-upload revised `BoardDecisionTaxonomy.md` (v2) to project knowledge**, replacing v1, once
    the re-parse (item 12) is confirmed working. Re-parse is done (Aug 28) and tested against the
    project-knowledge draft copy; still needs a confirming run against the **authoritative saved
    repo file** once Skip saves it under its permanent name. Currently only the draft file exists.
17. **Adopt the three files delivered Aug 28** (`taxonomy_parse_v2.R`,
    `step0_extract_structure_REVISED.R`, `step2_domain_match_poc_REVISED.R`) into
    `E:/HospitalIntelligenceR/roles/minutes/`, replacing the pre-review copies — not yet confirmed
    done (no client-side file access from this environment; provided as downloads).
18. **Review/validate `Community_Relations_Partnerships`'s proposed `DOMAIN_KEYWORDS` entries**
    against real corpus examples — added as a first guess Aug 28, not yet checked against actual
    minutes text.
19. **Unit 17 / meeting 952_2021-09-16, surfaced during the Aug 28 sign-off review:** the unit's
    heading says "Resources Committee Draft Meeting Minutes" but the body text references
    "Governance Committee Draft Meeting Minutes" — a heading/body mismatch that looks like a Stage
    0 unit-boundary issue (possibly two adjacent agenda items merged into one unit), not a Stage 2
    domain-assignment problem. Worth pulling the raw source document for this meeting before
    assuming Coding Rule 1 resolves it correctly.
20. **Executive Leadership → Oversight reclassification is now confirmed policy** (Skip, Aug 28):
    pure CEO/Chair report-receipt content reclassifies out of Executive Leadership into Governance
    & Compliance → Oversight even where the old (v1) classification wasn't `NONE` — e.g. a
    President & CEO Report unit that was already correctly-ish tagged Executive Leadership under
    v1 should now land in Oversight instead. This is a real behavior change from v1, confirmed
    against three real examples (804_2012-10-03, 662_2025-09-02, 596_2017-10-05) during the sign-off
    review — worth keeping in mind for Workstream B/C so this isn't mistaken for "no change needed"
    on units that already had a non-NONE answer.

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
  assume the documented baseline. **August 2 corollary:** the same applies to hardcoded guard
  values inside recovered/older scripts — `minutes_analytical_master.R`'s pinned `stopifnot(nrow(d)
  == 3386)` was itself exactly this anti-pattern, and was replaced with a logged actual count rather
  than a new hardcoded number.
- **When collapsing what looks like duplicate rows, verify every column matches within the group
  first** (not just a sampled subset) — hard-halt if any column disagrees, since that would mean
  they aren't true duplicates and shouldn't be collapsed.
