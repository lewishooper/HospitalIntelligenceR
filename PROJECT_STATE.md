---
project: HospitalIntelligenceR
workstream: [minutes]
type: project-state
date: 2026-07-20
---

# PROJECT_STATE.md

**HospitalIntelligenceR — Current State**
*Last Updated: July 20, 2026*

> **What This File Is.** The single rolling state document for HospitalIntelligenceR. It replaces
> the ~50 session summaries formerly held in project knowledge. Those summaries are *history* and
> live in `docs/SessionSummaries` in the repository. This file is *state* — what is true right now, what
> was decided and why, and what happens next. Overwrite it each session; GitHub keeps the history.
>
> **What This File Is Not.** It is not a narrative of any given session. If you need to know what
> happened on a particular day, or trace the provenance of a decision, go to the repo.
>
> **Where This File Lives.** Project root, `E:/HospitalIntelligenceR/PROJECT_STATE.md`, beside
> `CLAUDE_WORKING_PREFERENCES.md` and `DATA_GOVERNANCE.md`. Tracked in git. Archived daily to
> Obsidian as a dated snapshot (`PROJECT_STATE_YYYY-MM-DD.md`) — a deliberate exception to the
> no-version-suffix rule, because git holds the canonical file with history and Obsidian holds a
> readable series alongside the session summaries.

---

## Next Session — Start Here

**THE ANALYTICAL MASTER EXISTS.** `minutes_analytical_master.rds` — **3,386 rows × 10 columns**,
built from `minutes_dedup_final.rds` with the registry join folded into the same script. Registry
join is clean: **zero unmatched FACs**. Coverage is **68 of 138 hospitals, 49.3%**.

**The LH prior corpus gate is CLOSED and was never a gate.** Skip is LH. `E:\Governancefiles` holds
the original project's dbfiles and scripts; the dataframe drawn from it **is** the legacy half of
the corpus, already merged and deduplicated. There is no second corpus awaiting integration.

**Current Priority — governance partners.** Design is settled and the first scaffold is built. The
remaining work is curation and the legacy question, not architecture.

### Where This Stands

**The governance map is being built as two hand-curated files in `analysis/data/`:**

- `governance_events.csv` — dated, typed, evidenced events. Cited by the methods section. **Never
  joined to the master.**
- `governance_membership.csv` — one row per FAC per membership window. **The only file the pipeline
  joins to.**

Both were scaffolded on July 20 by `roles/minutes/scripts/minutes_partner_03_governance_scaffold.R`.
Every row is `confidence = "suspected"`. Dates, roles and event types are blank by design.

**Group keys are synthetic (`GG_001`) and must never be a FAC.** Blanche River is the proof case:
MOH retired 653 and 696 and minted a new 982. The group survives the event; no member FAC is
guaranteed to.

**Twelve candidate groups, 26 FACs. Only six carry current-corpus documents — about 423 in total,
of which MICS alone is 230.** The current-corpus problem is materially smaller and more bounded than
the group count suggests.

| Group | FACs | Domain | Detected By | Current Docs |
|---|---|---|---|---|
| GG_001 | 593;814 | mhalliance.on.ca | marker + domain | 0 |
| GG_002 | 597;626 | mrha.ca | marker + domain | 36 |
| GG_003 | 638;685;723 | micsgroup.com | marker + domain | **230** |
| GG_004 | 644;967 | cornwallhospital.ca | marker + domain | 39 |
| GG_005 | 653;696;982 | blancheriverhealth.ca | marker + domain | 0 |
| GG_006 | 655;663 | huronhealthsystem.ca | marker + domain | 36 |
| GG_007 | 656;963 | gmch.whca.ca | marker + domain | 0 |
| GG_008 | 665;666 | sjhcg.ca | **domain only** | 0 |
| GG_009 | 684;824 | ruralroadshealthservices.ca | marker + domain | 0 |
| GG_010 | 699;930 | smgh.ca; wrhn.ca | **marker only** | 0 |
| GG_011 | 709;889 | lwha.ca | marker + domain | 56 |
| GG_012 | 813;983 | hpha.ca | marker + domain | 26 |

### First Actions

1. **Resolve the legacy source-URL question.** Does the legacy half of the master carry a source
   URL, source domain, or original download path? Run `names()` on the legacy rows. This determines
   the entire legacy approach and blocks everything else about legacy.
   - **If yes** — apply the domain logic at lower confidence, given that much of legacy was acquired
     manually.
   - **If no** — the domain route is closed in principle, not merely weakened. Legacy needs exact
     text hash across FACs within date blocks first, fuzzy only on the residual. Legacy is
     favourable ground for hashing: text-layer rather than OCR, so a true double-ingest should be
     byte-identical. The earlier finding that hashing was useless applied to legacy-text-layer
     against current-OCR, a different comparison.
2. **Fix the cosmetic bug in `minutes_partner_03_governance_scaffold.R`.** The `DOMAIN-ONLY GROUPS`
   block selects `registry_name` from `members`, where the column is `name`. Both CSVs were written
   before the failure; nothing needs redoing.
3. **Verify the double-ingest theory directly.** Exact text match across FACs within GG_003 (MICS)
   and GG_004 (Cornwall). If identical text confirms it, the current-corpus problem is solved with
   no similarity work at all.
4. **Confirm or reject Guelph 665/666 by hand.** Shared domain, no marker. Two separate corporations
   with separate boards is more likely than a joint board; a wrong `base_url` is the probable
   explanation.
5. **Establish why six groups show zero current documents** — legacy-only, one-sided filers, or
   absent from the corpus.
6. **Curate the six live groups**: roles, `minutes_filed_under`, observation windows.

### Watch Out For

- **The `base_url` detector is evidence about our scraper, not about governance.** A shared domain
  means the crawler visited that site twice and ingested the same PDFs under two labels. It does
  **not** establish a joint board. Guelph is the standing counterexample.
- **Registry partnership markers are non-reciprocal.** They must be traversed **undirected**. A
  script reading one direction sees half the graph. Demonstrated July 20: FAC 967 carried no marker
  at all while 644 pointed at it correctly.
- **A registry error of the 966/967 class will recur** in hand-curated governance files. The
  reciprocal Cornwall entry sat on FAC 966 Sarnia Bluewater because 966 and 967 are adjacent records
  and the note text looked correct in isolation. **Corrected July 20.** Integrity checking must read
  the `name` field even though nothing ever joins on it: a note naming a hospital should sit on a
  record whose name contains that hospital.
- **HIT year-over-year FAC disappearance is unavailable as a detector.** MOH records on hand are
  piecemeal with no year-over-year roster.
- **One-sided filers inflate the apparent coverage gap**, not the document count. A joint board
  posting under a single FAC produces no duplicate and is invisible to every duplicate-detection
  method. The 49.3% coverage figure may be understated. Legacy's manual bulk-download acquisition
  makes this more likely there than in the current corpus.
- **FAC 978 Kingston is still in the master.** The exclusion was decided July 19 but **not
  implemented**. All 23 KHSC legacy documents are in the 3,386. Apply it deliberately, and decide
  the mechanism: filtered out, or retained with an `exclusion_reason` column. The standing project
  preference is mark-don't-delete.
- **The knowledge-repository registry copy is stale.** Local registry: **138** hospitals. Knowledge
  copy: 137, missing FAC 600. Re-upload.
- **The scrape-coverage artefact will look like a finding.** Eleven FACs are legacy-only, and six of
  them are large or teaching hospitals (UHN, SickKids, Trillium, RVH Barrie, Grand River, Joseph
  Brant) whose records stop between 2019 and 2022. Any full-window time series will show
  large-hospital coverage collapsing after 2020 **for scraping reasons, not governance reasons**.
  State it explicitly or it will be misread.
- **Scripts live in `roles/minutes/scripts/`**, not `roles/minutes/`.
- **Fuzzy similarity remains ABANDONED.** Reviewed July 20 and the prohibition stands. The rejected
  test failed *within* one FAC — different meetings scored up to 1.00 because letterhead and roster
  dominate `opening_150`. Cross-FAC the confound inverts, so the question is not identical, but
  detector 2 addresses the current corpus more cheaply and more decisively. If it is ever needed for
  legacy it requires calibration on known positives against a matched control **before** any
  threshold is set, and `opening_150` is proven to be the wrong window.
- **Both governance CSVs are hand-curated tracked assets.** Scripts halt rather than overwrite them.

**Do not re-run the dedup chain casually.** `minutes_dedup_candidates.R` and
`minutes_dedup_resolver.R` regenerate `dedup_resolver_review.csv` with a **blank** decision column,
discarding hand-filled decisions. The filled copy is preserved at
`analysis/data/dedup_resolver_review_filled.csv`. If the chain must be re-run, back up the filled
file first and re-merge decisions afterward by `fac + meeting_date`.

### Superseded

`minutes_partner_candidates.R`, specified July 19, was **not built**. Date-overlap banding was
superseded by the registry-and-domain approach, which is deterministic for the current corpus rather
than inferential. It may still be useful for legacy if the source-URL question comes back negative,
and it remains the only instrument capable of dating `site_consolidation` empirically — the first
`meeting_date` on which two FACs both carry a document is an empirical lower bound.

---

## Carry-Forward Register

| Item | Status | Notes |
|---|---|---|
| **LH Prior Corpus Decision** | **CLOSED — Not A Gate** | Skip is LH. `E:\Governancefiles` is the legacy corpus's source material; the derived dataframe is already merged in. No second corpus exists |
| **Build `minutes_analytical_master.rds`** | **DONE** | 3,386 × 10. Core columns plus registry enrichment. Registry join clean |
| **Governance Partners — Design** | **DONE** | Two-file map, synthetic group keys, operational partner definition, mark-don't-delete. See Locked Design Decisions |
| **Governance Partners — Scaffold** | **DONE** | 12 candidate groups, 26 FACs, all `confidence = "suspected"` |
| **Governance Partners — Legacy Approach** | **Pending — THE Gate** | Blocked on the legacy source-URL question |
| **Governance Partners — Curation** | **Pending** | Six live groups need roles, `minutes_filed_under`, observation windows |
| **Guelph 665/666** | **Pending** | Domain-only detection. Partnership or wrong `base_url` |
| **Script 03 `registry_name` Bug** | **Open — Cosmetic** | Summary block only. Both CSVs wrote successfully |
| **FAC 978 Kingston Exclusion** | **Decided, NOT Applied** | 23 legacy documents still in the master. Mechanism undecided (filter vs. `exclusion_reason`) |
| **Registry Copy In Knowledge Repo** | **Stale** | Local 138 entries; knowledge copy 137, missing FAC 600. Re-upload |
| **Session Summary Template Retirement** | **Decided, NOT Applied** | Amend Section 14 and Section 5 of the working preferences; delete the template |
| **`PROJECT_STATE.md` Not In Git** | **Open** | Add at project root. No ignore pattern should catch it; most likely never `git add`ed |
| **Eleven Legacy-Only FACs** | **Diagnosed — Scraping Backlog** | Not mergers. All still-operating corporations the current scraper never reached. 981 CKHA robots-blocked; other ten need diagnosing. Blocks nothing analytically |
| **Master Gitignore Conflict** | **Open** | Section 16 of the working preferences requires committing the master on every change; `roles/*/outputs/` is gitignored. Resolve — either relocate the master or amend the rule |
| **Section 17 Schema Drift** | **Open** | Working preferences Section 17 specifies six `in_*_corpus` flags and columns (`hospital_name`, `hospital_type`, `folder_name`, `doc_date`, `scrape_date`, `data_source`) that the built master does not carry. Update Section 17 to match, or justify the difference |
| **Ingest 83 Manual Dates** | **DONE** | 81 `manual` + 2 `none` (FAC 889, 928) |
| **995 → 981 Collision Re-Check** | **CLOSED — Additive** | 42 docs, 42 distinct dates, 0 collisions |
| **Dedup — Cross-Corpus** | **DONE** | Legacy wins. 325 balanced clusters collapsed; 15 unbalanced held by the count guard |
| **Dedup — Resolver** | **DONE** | Three-way guard-first rule. 152 residual clusters → 80 collapse, 56 keep, 16 review |
| **Dedup — Apply** | **DONE — CLOSED** | `minutes_dedup_final.rds`: 3,386 documents. Collision assertion passed — 61 dates retain 145 documents, all explicitly authorised |
| **Date Override Table** | **Established — 6 rows** | `analysis/data/minutes_date_overrides.csv` (tracked). FAC 940, 732 ×3, 889, 928 |
| **Internal Date Extraction** | **COMPLETE** | Both corpora fully dated — zero undated documents |
| **`site_consolidation` Dating** | **FUTURE WORKSTREAM** | The retired date-overlap script is the only instrument that can date this empirically |
| **Broader Shared-Governance Flag** | **FUTURE WORKSTREAM** | Joint boards keeping separate minutes are not partners for dedup, but are shared governance. Affects Papers 2 and 3 |
| **Historical FAC Crosswalk** | **FUTURE WORKSTREAM** | Retired FACs from pre-window mergers (Bluewater: Sarnia General, St Joseph's, Charlotte Eleanor Englehart) matter to HIT and CIHI linkage for Paper 5 |
| FAC 600 Registry Entry — `hospital_type`, `base_url`, `leadership_url` | Low Urgency | Present locally and joins cleanly; supporting fields still flagged `needs_review = TRUE` |
| FAC 978 Kingston — 23 Legacy Docs Recovered | Superseded | Kingston is now an exclusion decision, not a recovery target |
| Model Selection For Bulk LLM Workstreams | Pending | RTX 3090 (24GB) in place. Unlocks 27–32B dense models at Q4 |

---

## Purpose And Framing

HospitalIntelligenceR is an R-based research and analytics platform aimed at **improving the
governance of Ontario hospitals**. It systematically collects and analyzes publicly available
governance material — board minutes, strategic plans, financial data — supported by MOH, CIHI,
and Ontario Health data.

Governance improvement is the animating purpose. All technical and architectural detail serves
that purpose and is framed accordingly. Skip is project lead and primary developer.

**On "LH".** Earlier state documents referred to LH as a collaborator holding prior published work,
a 16-area board foci taxonomy, NRC EmoLex lexicons, and archived R code. **Skip is LH.** That prior
work lives at `E:\Governancefiles` and is the source material for the legacy corpus. It is not an
external dependency, and references to "the LH prior corpus" as an unintegrated dataset were a
misreading that persisted across several state documents. The foci taxonomy, lexicons, and archived
code remain real assets for W3 and W5 — they are simply available, not awaited.

---

## Publication Roadmap

The intended order of production. **Work not serving one of these is parked.**

| # | Paper | Gate |
|---|---|---|
| 1 | **Ontario Hospital Strategic Plans** | Draft 7, in external review. Awaiting comments. Not blocked by pipeline work |
| 2 | **Strategy And Board Decisions** | Master now exists. Needs strategy linkage (W6A/W6B) |
| 3 | **MVV, Strategy, And The Board** | **GATED** — foundational documents role not built. Cheapest of the unbuilt roles |
| 4 | **Executive Turnover In Ontario Hospitals** | **NOT gated on extraction.** Gated on *integration* into the scheme (FAC key, registry, provenance) |
| 5 | **Do Board Decisions Drive Financial Or Quality Change?** | **GATED** — CIHI role not built. Heaviest lift: external source with its own identifiers, requiring a crosswalk to FAC |

**Current focus: governance partners → descriptive phase (W1).**

Papers 3–5 each require a data role that does not yet exist — they are gated on **role
construction**, not on analysis. Do not read them as *next up*.

**On the executives paper.** Do not rebuild the extractor. It works. Migrate the *data* into the
scheme; touch the extraction only if it is producing bad records.

**W1–W5 are exploratory and do not gate a paper.** The analytics workplan is a menu; this roadmap
is the order.

---

## Workstream Status

| Workstream | Status |
|---|---|
| **Strategic Plans Analytics** | Substantially complete. Scripts `00`–`04b` done. Draft 7 in external review. Paper targets September |
| **Board Minutes Pipeline** | Stage 1 and Stage 2 complete. Dating complete. Deduplication closed. Analytical master built. **Governance partner design settled; scaffold built.** Next: legacy approach, curation, then descriptive |
| **HIT Financial Analytics** | `hit_01`–`hit_03` built. Strategy–finance linkage complete, including a clean null result on FIN direction vs. financial trajectory. Paper targets October |
| **Foundational Documents** | Not started |
| **Executives** | Extraction functioning; ~8 months of data collected. **Not integrated.** Next phase is organize / validate / analyze — *not* extraction work |
| **Board Director Roles** | Not started |
| **CIHI** | Not started |

---

## Governance Partners

**The problem.** Hospitals under a shared or merged board still appear in the corpus as separate
FACs, each carrying substantively the same board minutes. The analytical effect is a doubling of
weight for a single board. Dedup blocked on `fac + meeting_date`, so these pairs were never
compared.

### The Operational Definition

> **A partner group is one board producing one minute record, filed under two or more FACs.**

- Rules out the FAC 888 confirmation-date and Kemptville approval-stamp patterns.
- If two hospitals meet jointly but each produces its own minutes, they are **not partners** for
  this purpose. Different documents, no doubling, both retained.
- Sets aside two categories needing separate handling: groups whose formative events predate the
  analytical window (Bluewater), and joint boards keeping separate corporate minutes.

### The Two Files

`analysis/data/governance_events.csv` — the ledger. One row per dated event, typed and evidenced.
Cited by the methods section, walked backward by Paper 5. **Never joined to the master.**

| Column | Notes |
|---|---|
| `group_id` | Synthetic, stable (`GG_001`) |
| `group_label` | Human-readable, editable. Nothing joins on it |
| `event_type` | `joint_board` / `amalgamation` / `fac_consolidation` / `site_consolidation` |
| `level` | `board` / `corporation` / `site` / `reporting` |
| `event_date`, `date_precision` | ISO; `exact` / `month` / `fiscal_year` / `unknown` |
| `facs_before`, `facs_after` | Semicolon-delimited, character |
| `evidence`, `source_url` | Audit trail to the FAC 940 standard |
| `confidence` | `confirmed` / `probable` / `suspected` |

`analysis/data/governance_membership.csv` — intervals. One row per FAC per membership window.
**The only file the pipeline joins to.**

| Column | Notes |
|---|---|
| `fac`, `group_id`, `group_label` | |
| `role` | `primary` / `member` / `successor` / `retired` |
| `valid_from`, `valid_to` | `valid_to` NA = open |
| `minutes_filed_under` | The FAC whose website hosts the documents in this window |
| `detected_by`, `confidence`, `note` | |

Both are required. The pipeline needs *which group did FAC 644 belong to on 2019-03-14*, an interval
lookup an event log cannot serve. And the ledger cannot be derived from intervals, because intervals
lose event type, level and evidence.

### The Four Event Types

Rarely sharing a date:

1. `joint_board` — governance event. **When the doubling starts.**
2. `amalgamation` — single corporation, letters patent.
3. `fac_consolidation` — MOH reporting event, ties to fiscal year end March 31. **The only one
   relevant to HIT and CIHI.**
4. `site_consolidation` — when a website begins posting one board's minutes under two identities.
   **This generates the duplicates, and nobody publishes it.**

HPHA demonstrates the separation: 983 operated as an alliance long before its registry `merged_into`
year of 2024/25.

### Detectors

| # | Detector | Status |
|---|---|---|
| 1 | Registry partnership markers | **Live.** 15 marker edges. Non-reciprocal; traverse undirected |
| 2 | Shared `base_url` domain | **Live.** 15 domain edges |
| 3 | HIT FAC disappearance year-over-year | **Unavailable.** MOH records piecemeal, no year-over-year roster |
| 4 | Cross-FAC text matching within date blocks | **Deferred.** Superseded by detector 2 for the current corpus |

Detector 2 is the reframe that made the current corpus tractable: a shared domain means the crawler
visited that site twice and ingested the same PDFs under two labels. Duplication in the current
corpus is largely a **deterministic artefact of registry-guided scraping**, not something to be
discovered empirically. This also retired text size as a discriminator.

### Registry Schema — To Be Unified

Two competing schemas are in use: `governance/partnership_facs` + `partnership_notes`, and
`status/board/minutes_partners`. Once curation is complete, replace both with a single
`governance_group: GG_001` pointer. The registry stays hospital-keyed and stops trying to express a
temporal relation it structurally cannot.

---

## The Minutes Analytical Master

`E:/HospitalIntelligenceR/roles/minutes/outputs/minutes_analytical_master.rds`
Built by `roles/minutes/scripts/minutes_analytical_master.R`. **3,386 rows × 10 columns.**

### Schema

| Column | Type | Source |
|---|---|---|
| `fac` | character | Already unified in the merged corpus |
| `MOHMasterName` | character | Registry `name` |
| `type` | character | Registry `hospital_type` — MOH vocabulary verbatim |
| `type_group` | character | Derived from `type` via explicit `TYPE_MAP` |
| `filename` | character | `coalesce(filename, legacy_filename)` |
| `meeting_date` | Date | Already unified; from document text |
| `corpus` | character | `legacy` / `current` |
| `tier` | character | `legacy` / `minutesonly` / `summary` / `prescreen` / `remainder` |
| `local_path` | character | Current-only by design; legacy is NA |
| `full_text` | character | Already unified; zero NA |

`full_text` sits last deliberately — a 107K-character column in an early position makes `View()`
and console printing unusable.

**Planned additions once partner curation closes:** `governance_group`, `governance_role`,
`governance_group_n`. Joined from `governance_membership.csv` on `fac + meeting_date` as an interval
join. Assert `nrow(master)` unchanged — a FAC with two overlapping intervals fans out silently.

### Column Reconciliation — Settled July 19

- **`corpus` is the source flag.** `corpus_source` is legacy-only with NA across current — staging
  residue, dropped.
- **`filename` and `legacy_filename` are exactly complementary.** No row carries both; none carries
  neither. The coalesce cannot silently pick a wrong value.
- **`full_text` is the text column** — 107,520 characters maximum, zero NA on both halves.
  `raw_text` is **current-NA / legacy-only** and does not carry forward.
- **`tier` is fully populated** — legacy carries the literal `"legacy"`, not NA.
- **`fac + filename` is unique across all 3,386.** The master key is sound.
- `legacy_id` dropped by decision. `local_path` retained despite being half-populated; legacy paths
  are discoverable but not worth chasing now.

### Type Mapping

| MOH `type` | `type_group` |
|---|---|
| Teaching Hospital | Teaching |
| Large Community Hospital | Community-Large |
| Small Hospital | Community-Small |
| Chronic/Rehab Hospital | Specialty |
| Specialty Mental Health Hospital | Specialty |

`TYPE_MAP` is explicit and the build `stop()`s on an unrecognised value. If MOH renames or adds a
category at the next registry refresh, the build fails loudly rather than writing NA into
`type_group` and propagating it into every downstream figure.

### Coverage — The Sampling-Bias Statement

**68 of 138 hospitals — 49.3% of the provincial universe.**

| Type Group | In Corpus | In Registry | Coverage | Documents | Docs/Hospital |
|---|---|---|---|---|---|
| Teaching | 10 | 17 | 58.8% | 492 | 49.2 |
| Community—Large | 27 | 49 | 55.1% | 1,344 | 49.8 |
| Community—Small | 25 | 60 | 41.7% | 1,275 | 51.0 |
| Specialty | 6 | 12 | 50.0% | 275 | 45.8 |

MOH five-way document split: Large Community 1,344 · Small 1,275 · Teaching 492 · Chronic/Rehab 198
· Specialty Mental Health 77.

**The corpus over-represents larger hospitals, but document intensity is flat.** Coverage runs 42%
to 59%; documents per covered hospital sit in a narrow 46–51 band across all four groups. Coverage
is uneven; depth is not. This belongs up front in any descriptive write-up.

**Two corrections pending from partner work.** Deleting duplicate rows would delete Small Hospital
rows specifically — nearly every partnered FAC is a Small Hospital — compounding this bias. And
one-sided filers may mean 49.3% is **understated**.

### FAC Arithmetic

57 current + 36 legacy = 93 FAC-appearances across **68 distinct FACs**. So **25 FACs appear in
both corpora**, 32 are current-only, 11 are legacy-only. The 25-FAC overlap is the 2011–2022 window
that cross-corpus deduplication resolved.

### The Eleven Legacy-Only FACs

**Not mergers.** All are still-operating independent corporations that the current scraper never
reached. A prediction that these would be merger casualties with no registry entry was tested
against the registry and **was wrong**.

| FAC | Hospital | Docs | First | Last |
|---|---|---|---|---|
| 600 | Atikokan | 29 | 2015-12-09 | 2022-03-30 |
| 606 | Barrie Royal Victoria | 62 | 2012-01-24 | 2021-10-05 |
| 718 | Burlington Joseph Brant | 36 | 2013-09-25 | 2020-09-23 |
| 793 | St Thomas Elgin | 47 | 2016-09-21 | 2022-10-05 |
| 804 | Simcoe Norfolk General | 59 | 2012-02-01 | 2019-05-08 |
| 837 | Toronto SickKids | 51 | 2012-01-19 | 2020-06-01 |
| 930 | Kitchener Grand River | 77 | 2012-01-24 | 2020-11-24 |
| 947 | Toronto UHN | 17 | 2017-02-15 | 2020-05-20 |
| 975 | Mississauga Trillium | 36 | 2014-09-25 | 2019-02-27 |
| 978 | Kingston KHSC | 23 | 2019-01-28 | 2022-01-31 |
| 981 | Chatham-Kent | 42 | 2014-02-04 | 2022-03-31 |

Scraping backlog, not a data-governance problem. **But a live hazard for the descriptive phase** —
see the coverage-artefact warning in the handoff block.

**Note:** FAC 930 (Grand River) is a member of candidate group GG_010 with 699. Legacy-only status
and partner status are not mutually exclusive.

---

## Board Minutes — Corpus State

Both corpora carry `meeting_date`, `date_source`, and `dedup_eligible`. **Dating is complete —
zero undated documents.** **Deduplication is complete:** `minutes_dedup_final.rds` holds 3,386
documents; `minutes_dedup_marked.rds` holds all 3,803 with their marking, including drops.

### Legacy — `minutes_legacy_final.rds`

**1,739 documents, 36 FACs, 2009-01-12 → 2022-12-15. 100% dedup-eligible.**

| `date_source` | n | % |
|---|---|---|
| `extracted` | 1,718 | 98.8 |
| `extracted_labelled` | 13 | 0.7 |
| `legacy` | 8 | 0.5 |

The 8 `legacy` documents are the ones hand-coded in the original project — typos and errors defeat
automated extraction. `legacy_date` is correct for all 8.

**Acquisition note (July 20):** a substantial part of legacy was acquired **manually** — navigating
to a hospital's minutes page and bulk-downloading PDFs. This raises the likelihood of **one-sided
filers** in legacy relative to the current corpus.

### Current — `minutes_current_dated.rds`

**2,064 documents, 57 FACs, 2011-05-18 → 2026-06-04. 100% dedup-eligible.**

| `date_source` | n | % |
|---|---|---|
| `extracted` | 1,961 | 95.0 |
| `manual` | 81 | 3.9 |
| `extracted_labelled` | 16 | 0.8 |
| `manual_corrected` | 6 | 0.3 |

Tiers pre-dedup: minutesonly 1,861 · summary 167 · prescreen 32 · remainder 4.
Tiers post-dedup (in the master): minutesonly 1,482 · summary 146 · prescreen 30 · remainder 4.

**Legacy / current overlap window: 2011-05-18 → 2022-12-15.**

### Deduplication — Closed

Blocking the merged corpus (1,739 legacy + 2,064 current = 3,803) on `fac + meeting_date` gave
477 candidate clusters / 978 documents. Resolution:

| Stage | Rule | Documents Dropped |
|---|---|---|
| Cross-corpus, balanced | Legacy wins | 325 |
| Within-corpus doubles | Resolver winner rule | 80 |
| Review — collapse | Human call, winner rule applied | 11 |
| Review — split | Human call, per document | 1 |
| **Total dropped** | | **417** |
| **Deduplicated corpus** | | **3,386** |

**Cross-corpus is the bulk and resolves by rule, not review.** A board does not hold two different
meetings on the same date, so a cross-corpus `fac + meeting_date` match is the same meeting in both
datasets. Legacy wins (cleaner PDF text-layer). Of the 340 cross-corpus clusters: **325 balanced**
auto-collapsed; **15 unbalanced** held by the count guard and passed into the residual.

**Residual:** 152 clusters / 328 documents → 80 collapse, 56 keep, 16 review. The 16 review
clusters resolved by hand as **4 keep, 11 collapse, 1 split** (21 documents kept, 12 dropped).

**61 dates legitimately retain 145 documents** — AGM stacks and same-day distinct meetings. The
apply script asserts that every one carries an authorising reason
(`distinct_meeting_types`, `distinct_meeting_times`, `review_keep_distinct`,
`review_split_distinct`); an unexplained collision halts the run before anything is written.

**June is AGM season, not duplication.** June clusters are legitimate same-day stacks — pre-AGM
board meeting, Annual General Meeting, post-AGM board meeting, often at different start times.

**The 325 balanced cross-corpus collapses are a matched-pairs resource.** Same meeting captured two
ways — legacy text-layer and current OCR. `minutes_dedup_marked.rds` retains both halves. If the
OCR-versus-text-layer offset ever needs measuring rather than theorising, this is the sample.

### What Dedup Did Not Catch — Cross-FAC Partners

Blocking on `fac + meeting_date` means two hospitals under **shared governance**, filing the same
board's minutes under two different FACs, were never compared. Those pairs remain in the 3,386.
**Twelve candidate groups across 26 FACs were identified July 20** — see the Governance Partners
section. Cornwall (644 / 967) was previously logged as 644 being a duplicate of 967 with 967
canonical; under the partner framing both FACs stay and shared documents are grouped rather than
dropped.

### The `split` Decision — Mixed Clusters

The three-way resolver rule assumes a cluster is homogeneous. **FAC 976 (Sinai, 2017-06-20) was
both** — a legacy/current duplicate pair *plus* a separate meeting filed the same day. `split`
carries a per-document `doc_action` (keep / drop) instead of a cluster-level call. The apply script
halts if any row of a split cluster lacks a valid `doc_action`, or if a split would drop every
document.

**How the Sinai call was made.** Both current documents share identical letterhead and head —
`opening_150` could not separate them. The **tails** did: `_v2` (8,070 chars) and the legacy `.txt`
(7,458) both close at 5.0 Other Business / 6.0 Adjournment on the same Business Development budget
resolution; the bare PDF (5,589) closes at **3.0 / 4.0** on Bridgepoint member nominations —
annual-meeting business. Distinct meeting.

**Expect mixed clusters to recur** in partner resolution.

### FAC 981 (Chatham-Kent) — Legacy-Only, Additive

995 was a legacy data-entry error remapped to 981 in staging. All 42 documents (25 original + 17
ex-995) live under 981; the current scrape never reached CKHA (robots-blocked). The `meeting_date`
collision re-check: 42 docs, 42 distinct dates, **0 collisions**. Closed.

### Source-Misdated Documents — The Override Mechanism

Some documents carry a wrong date in their own header (a hospital error), so the extractor
faithfully reads a wrong date. Corrected via `analysis/data/minutes_date_overrides.csv` (tracked;
one row per document: `fac`, `filename`, `corrected_date`, `reason`), applied by
`minutes_apply_date_overrides.R` with `date_source = "manual_corrected"` and evidence in `date_note`.

**Six rows on file:**

| FAC | Corrected To | Cause |
|---|---|---|
| 940 | 2020-02-06 | Header misdated 2019-12-05 (hospital error) |
| 732 | 2023-04-27 | Approval stamp read as meeting date |
| 732 | 2023-03-30 | Approval stamp read as meeting date |
| 732 | 2023-02-23 | Approval stamp read as meeting date |
| 889 | 2026-03-25 | Prior override entered wrongly; had collided a 2026 meeting with a 2025 one |
| 928 | (dated) | Formerly undated |

**FAC 732 — the Kemptville approval-stamp pattern.** Kemptville publishes minutes with the
*approval* date stamped at the head, and the extractor reads the stamp. A corpus-wide scan for
openings beginning "Approved" returned **3 documents in 3,803, all Kemptville** — contained, so the
extractor was not widened. **If Kemptville-style stamps appear in the foundational documents role,
the pattern is already named here.**

**The reason field is the audit trail, not a formality.** The FAC 889 error carried the reason
"just a routine fup" and was wrong. Match the standard set by the FAC 940 and Kemptville rows: what
the source said, what the external evidence was, why the new date is right.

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
and all are flagged so they can be isolated, audited, or excluded.

### FAC 888 — Closed

Temiskaming publishes through a board portal that stamps three dates into the opening region: a
print stamp, a confirmation sentence naming a *later* meeting, and the actual `Date:` label. v5
demoted the ISO stamp then took the first *written* date — landing on the confirmation meeting,
consistently 63–98 days late.

**The fix is positive identification, not disqualification.** Take the date the document labels
`Date:`. Rejecting the other two by stamp vocabulary depends on that vocabulary being exhaustive;
the label does not.

**Gated on the document signature, not on FAC.** Measured across 3,803 documents: full signature
(print stamp **AND** confirmation sentence) = **29 documents, FAC 888 only** (13 legacy, 16
current), all carrying an explicit `Date:` label. Confirmation language alone: 826 Kenora (28), 953
Sunnybrook (15), + 5 singletons. Print stamp alone: 967 Cornwall (1). 888 has ~75 documents; only 29
carry the signature. **The gate is per-document, never per-hospital.**

### `legacy_date` Is Not Ground Truth For 888

v5's header hypothesized that "legacy is RIGHT for 888." **False** — legacy is wrong on 2 of 3
checked documents. This does not demote `legacy_date` generally; it remains the fallback where
nothing is extractable, at 95.9% agreement with the extractor.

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
| **The master key is `fac + filename`** | Verified unique across all 3,386. Legacy filenames come from `legacy_filename`, coalesced at build |
| **FAC corrections live in the staging script, not a downstream patch** | Staging stays the single reproducible source |
| **Governance group keys are synthetic, never a FAC** | Blanche River: MOH retired 653 and 696 and minted a **new** 982. The group survives the event; no member FAC is guaranteed to |
| **Integrity checks read `name` even though nothing joins on it** | The 966/967 error was invisible to every FAC-based check. A note naming a hospital must sit on a record whose name contains that hospital |

### The Analytical Master

| Decision | Rationale |
|---|---|
| **Five core columns plus registry enrichment — not the Section 17 schema** | Section 17's six `in_*_corpus` eligibility flags were specified before the workstreams were scoped. Flags get added when a workstream needs one, rather than invented speculatively and maintained wrongly |
| **`type` carries MOH's vocabulary verbatim; `type_group` is derived** | The registry is authoritative and its own words belong in the master. The four-group collapse is a presentation decision, so it lives in a visible derived column rather than being baked in. The five-way split still reports where the chronic/rehab vs. mental health distinction matters |
| **An unmapped MOH type halts the build** | `stop()` on an unrecognised value. A registry refresh that renames a category fails loudly rather than writing NA into every downstream figure |
| **The registry join is asserted not to fan out** | `nrow(master) == nrow(core)` plus FAC uniqueness in the registry frame. A duplicated registry FAC would silently multiply documents |
| **Build and join in one script** | One master, one script, never an incomplete intermediate on disk |
| **`full_text` last in column order** | A 107K-character column in an early position makes `View()` and console printing unusable |

### Governance Partners

| Decision | Rationale |
|---|---|
| **A partner group is one board, one minute record, two or more FACs** | Operational and testable. Rules out the 888 confirmation-date and Kemptville stamp patterns. Joint boards producing separate minutes are not partners — different documents, no doubling |
| **Build the map; disclosure and deletion are downstream of it** | Quantifying the problem and deciding what is safe to drop both require the map first. They are not alternatives to it |
| **Two files — dated ledger, and membership intervals. Only membership joins** | The pipeline needs interval lookups an event log cannot serve; the ledger cannot be derived from intervals because intervals lose event type, level and evidence |
| **Mark, never delete** | Rejected alternative: drop duplicate rows. Nearly every partnered FAC is a Small Hospital, so deletion compounds an existing coverage bias, and it destroys historical FAC linkage to HIT and CIHI |
| **Unit of analysis is decided per workstream, not globally** | Board meeting → count once. Hospital-year of governance exposure → both count. Hospital-document → double-counted. `governance_group` travels on every row so each workstream chooses |
| **A `level` column is required — board / corporation / site / reporting** | HIT is corporation-level, CIHI frequently site-level, minutes board-level. They will **not** behave symmetrically around a merger. Assuming they will would damage Paper 5 |
| **`base_url` is evidence about the scraper, not about governance** | A shared domain means the crawler ingested the same PDFs twice under two labels. It does not establish a joint board. Guelph 665/666 is the counterexample |
| **Registry partner markers are traversed undirected, as connected components** | Markers are non-reciprocal, and groups are components not pairs (MICS is three FACs, Blanche River is three) |
| **Text size retired as a discriminator for the current corpus** | Shared `base_url` establishes the same fact directly. Rejected alternative: size-ratio gating before matching — a tunable threshold that can silently drop true pairs, with no compute saving at this corpus size |
| **Governance CSVs are hand-curated tracked assets; scripts halt rather than overwrite** | Same treatment as `minutes_date_overrides.csv`. Non-regenerable human labour is never at risk from a re-run |

### Dates

| Decision | Rationale |
|---|---|
| **`meeting_date` comes from the document's own text** | The document knows what meeting it is. Ask the document |
| **Source hierarchy: `extracted` → `legacy` → nothing** | In that order, and it stops there |
| **THE FILENAME DATE IS NEVER PROMOTED INTO `meeting_date`** | Date-filed or date-approved, varying by hospital. A date wrong by a month blocks against the **wrong meeting**, silently. **A wrong date is worse than no date.** Retained as an audit column |
| **The filename date IS admissible as corroborating evidence for a manual override** | Not as an automated fallback. One of several external witnesses used to establish a correct date by hand |
| **The FAC 888 rule is positive identification, not disqualification** | Take the date the document labels `Date:`. Disqualifying stamps depends on the vocabulary being exhaustive; the label does not |
| **The 888 rule gates on the document signature, not on FAC** | A hardcoded FAC is a magic constant that fails silently in both directions |
| **Escalation capped at 600, not 1200** | Max observed date position is 374. Widening until everything matches is how you manufacture confident wrong answers |
| **Fuzzy, wide, and labelled passes are strictly additive** | None can overwrite a match found by a safer pass. All flagged |
| **Source-misdated documents are corrected via a tracked override table** | One row per document with recorded evidence; `date_source = "manual_corrected"`; non-destructive |

### Corpus And Dedup

| Decision | Rationale |
|---|---|
| **Legacy staging uses a rich schema, not `COMMON_COLS`** | Conforming early would discard the columns needed to validate the extractor |
| **Dedup is pure `fac + meeting_date` blocking** | Two clean keys fully define a within-hospital duplicate. The job is to *surface* candidates for resolution, not auto-merge |
| **Cross-FAC partners are a separate problem, resolved after dedup** | `fac + meeting_date` blocking cannot see two FACs filing one board's minutes |
| **Partner detection is a candidate generator, not an adjudicator** | Confirmation requires reading documents, or establishing the double-ingest mechanism directly |
| **Fuzzy-similarity confirmation is ABANDONED** | Tested on the 981 known case against a control of known-different-date pairs. Minute openings are formulaic (shared letterhead + roster), so *different* meetings scored as high as 1.00; full-text trigram cosine sat at a 0.72 baseline. A *hash* was ruled out for **cross-corpus** comparison (legacy text-layer vs current OCR are never byte-identical) — but remains viable **within** a corpus, where a double-ingest should be byte-identical. Reviewed July 20; prohibition stands |
| **Cross-corpus duplicates: legacy wins** | Cleaner PDF text-layer serves the downstream NLP. A count guard holds unbalanced clusters for review so a real same-day meeting is never silently dropped |
| **June same-day clusters are AGM stacks — keep all** | Distinct meetings. Collapse only identical-head doubles |
| **Dedup marks, never deletes** | `minutes_dedup_marked.rds` retains all 3,803 including drops; `minutes_dedup_final.rds` is the filtered view |
| **A surviving same-date collision must be explicitly authorised** | Any retained `fac + meeting_date` collision carries a reason from a named authorised set. An unexplained collision halts the apply run. This is the assertion that proves the dedup, not the counts |
| **`split` handles mixed clusters** | A cluster containing both a duplicate pair *and* a distinct meeting cannot be expressed at cluster level |
| **`date_error` is a dating problem, not a dedup decision** | Routed to the override table; the apply script halts on it |
| **The winner rule is a capture-quality proxy** | Readable head > non-placeholder filename > non-`_vN` > tier > lexical. A collapse asserts the documents are the same meeting, so only capture quality differs |
| **Two-stage corpus architecture: Stage 1 conservative toward false positives** | Stage 2 mines SomethingElse for embedded minutes, so false negatives are cheap |

### Standing Engineering Principles

| Principle | Detail |
|---|---|
| **Measure before you build** | Three predictions have been tested and killed this way: the 888 generalization claim, the July 19 prediction that legacy-only FACs would be merger casualties, and the July 20 assumption that the registry's partner set was reasonably complete. All checked in minutes against real data |
| **Calibrate a method on a known case before trusting it at scale** | The 981 preflight was built to lock a fuzzy threshold; instead it proved the method unfit. Cheaper on 42 documents than across 3,803 |
| **Prefer the simplest key that fully defines the problem** | Push back on complexity that a clean key removes |
| **Prefer a deterministic mechanism to an inferential one** | The current-corpus duplicate problem is explained by our own scraper visiting a shared domain twice. Establishing the mechanism beats measuring the symptom |
| **No silent fallbacks — in diagnostics too** | A scan script that guessed `names(df)[1]` crashed on the merged corpus. It deserved to. Had the first column been plausible, it would have produced quietly meaningless counts |
| **Answer the question that was asked** | When asked for a number, give the number |
| **Pragmatism over automation** | Four failure modes across 83 documents is a week of regex chasing or half a day of human reading |
| **Guard operations that can silently discard data** | The cross-corpus count guard caught 16 clusters where legacy-wins would have thrown away real same-day meetings |
| **Non-destructive corrections** | Backup before overwrite. Mark, don't delete. Record the evidence in an audit column |
| **Diagnose against real OCR output** | Never against manually transcribed text, before patching regex |
| **Confirm the fix on real output before batch runs** | Revert `TEST_FAC` / `TEST_FILENAME` to `NULL` before any full batch run |
| **Verifiers assert invariants, not frozen counts** | A check that fails on correct work trains you to ignore a red line — the worst possible outcome for a verifier |
| **Count agreement is not identity** | Asserting the right *number* of overrides landed would pass even if one landed on the wrong document. Match on `fac + filename` |
| **A wrong override is as dangerous as a wrong extraction** | FAC 889 proved it. The override table needs the same evidentiary standard as the extractor |
| **`opening_150` is a screening tool, not an adjudicator** | Shared letterhead and rosters dominate the first 150 characters. For contested clusters, read the tails |
| **Rewrite whole files; do not patch by description** | Complete runnable files, always |
| **Collect the useful output into one summary block** | End write-scripts with a single run-summary block. Run with `echo = FALSE` |
| **Re-run the full script file after editing detection functions** | RStudio silently uses stale in-memory function definitions otherwise |
| **YAML must be closed in RStudio** | Before any patch script runs and before uploading to the repository |
| **The LLM `reasoning` field is unreliable as an audit mechanism** | Confirmed via the FAC 928 hallucination case |
| **Output analytical dataframes as `.rds`** | CSV is reserved for human-review exports and collaborator sharing |
| **Reading a human-edited CSV is the dangerous moment** | Declare `col_types` explicitly. FAC is `col_character()`. Reconcile row count and FAC set before joining |
| **Never open these CSVs in Excel** | Excel silently rewrites ISO dates to locale format. It hit the filled review CSV on July 18 |
| **Curated human-labor CSVs are tracked assets** | They live in `analysis/data/`, not the gitignored `roles/*/outputs/` |
| **One standard, one document** | Duplicating a standard across two documents produced a path contradiction within two days. The taxonomy's practice — state it once, point to it everywhere else — is the pattern |
| **Design before coding** | Discuss design decisions before building. Corrections applied directly when raised |
| **Complete scripts, not snippets** | Full immediately-runnable scripts, never patch blocks |

---

## Analytics Pipeline — Gates And Workstreams

### Pre-Steps Before Any Analytical Workstream

| # | Pre-Step | Status |
|---|---|---|
| 1 | Complete Stage 2 classification | **Complete** |
| 2 | ~~LH prior corpus decision~~ | **CLOSED — was never a gate** |
| 3 | Internal date extraction | **Complete** — zero undated documents |
| 4 | Build `minutes_analytical_master.rds` | **Complete** — 3,386 × 10 |
| 5 | **Governance partner identification** | **In progress** — design settled, scaffold built, curation and legacy approach outstanding |
| 6 | Apply the FAC 978 Kingston exclusion | **Decided, not applied** |

### Six Planned Workstreams

| ID | Workstream | Dependency |
|---|---|---|
| W1 | Corpus Demographics | Partners resolved; Kingston exclusion applied |
| W2 | Word Frequencies And Bigrams | Confirm the stop-word list from the prior project |
| W3 | Board Foci — Riverbed Analysis (16-area taxonomy) | Requires the lexicon from `E:\Governancefiles` |
| W4 | Content And Topic Mining | None beyond the master. W3 applies a pre-defined taxonomy; W4 *discovers* structure |
| W5 | Sentiment Analysis (NRC EmoLex) | Confirm domain adaptation from the prior project |
| W6A | General Strategy Alignment | Requires the strategy taxonomy |
| W6B | Hospital-Specific Strategy Linkage | Requires W6A complete |

**MinutesSummary tier inclusion — decided:** in for W4, W5, W6A. Out for W3 (foci require full
minutes structure). W6B to be determined. **Legacy is untiered** (`tier == "legacy"`), which is an
open W3 question: classify legacy retrospectively, or treat it as MinutesOnly by construction since
it was hand-curated in the original project.

### Open Questions

| Question | Affects |
|---|---|
| ~~Partner handling — one record under a partnership key, or `governance_group` on both?~~ | **ANSWERED July 20** — `governance_group` on both; collapse decided per workstream |
| Does the legacy corpus carry a source URL or domain? | The entire legacy partner approach |
| Guelph 665/666 — partnership, or wrong `base_url`? | Governance map |
| Kingston exclusion mechanism — filter, or `exclusion_reason` column? | Master row set, W1 |
| Legacy tier treatment — retrospective classification or MinutesOnly by construction? | W3 |
| Minimum meeting count for foci eligibility? | W3, W1 |
| Domain stop-word list — match the prior project exactly? | W2, W3, W5 |
| Semantic similarity toolchain for W6B Tier 2? | W6B |
| Model selection for bulk LLM passes? | W3, W4, W5 |
| Analytical window — 2026 is partial (ends 2026-06-04); 2009–2010 is thin | W1 and every time series |

**On model selection:** the RTX 3090 (24GB VRAM) is in place, unlocking 27–32B dense models at Q4
quantization. A head-to-head accuracy test on a hand-coded validation sample is the right call —
not general benchmarks. Publication-grade foci coding requires version-locking the model tag and
quantization for the methods section.

---

## Environment And Infrastructure

**Project Root:** `E:/HospitalIntelligenceR/`
**Registry:** `E:/HospitalIntelligenceR/registry/hospital_registry.yaml` — always this path in
scripts, never the project root. **138 hospitals.**
**Legacy Source Material:** `E:\Governancefiles` — dbfiles and scripts from the prior published
project; the origin of the legacy corpus, and the home of the foci taxonomy and EmoLex lexicons.
**Board Minutes Scripts:** `E:/HospitalIntelligenceR/roles/minutes/scripts/` — note the `scripts/`
subfolder; `source()` calls omitting it will fail.
**Board Minutes Outputs:** `E:/HospitalIntelligenceR/roles/minutes/outputs/` (gitignored) —
`minutes_analytical_master.rds` (3,386 × 10), `minutes_dedup_final.rds` (3,386),
`minutes_dedup_marked.rds` (3,803, audit trail), `minutes_dedup_automark.rds`,
`minutes_partner_text_frame.rds`.
**Curated Tracked Assets:** `E:/HospitalIntelligenceR/analysis/data/` — `minutes_nodate_review.csv`,
`minutes_date_overrides.csv`, `dedup_resolver_review_filled.csv`, `governance_membership.csv`,
`governance_events.csv`.
**Standing Governance Documents:** project root — `PROJECT_STATE.md`,
`CLAUDE_WORKING_PREFERENCES.md`, `DATA_GOVERNANCE.md`.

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
- **Session summaries** are written each session to `docs/SessionSummaries` in the repo, with
  Obsidian YAML frontmatter as the literal first content in the file. Vocabularies for `workstream`
  and `stage` are defined in `docs/standards/session_metadata_taxonomy.md`, which is canonical.
- **`PROJECT_STATE.md` carries frontmatter too** — `type: project-state`, no `stage` field, and
  `workstream` set to the active focus so state snapshots interleave with the summaries that
  produced them. Archived daily to Obsidian as `PROJECT_STATE_YYYY-MM-DD.md`. The dated filename is
  a **deliberate exception** to the no-version-suffix rule: git holds the canonical file with
  history; Obsidian holds a readable series.
- **`RESOURCES.md`** maps everything that exists in the repo but is deliberately not in project
  knowledge.
- **Publication pipeline:** technical narratives first — precise, methodological, flat tone, in
  `docs/narratives/` — then a publication-facing version in Skip's voice for a practitioner
  audience, in `docs/publications/`. Style rules in `style_guide.md`.
- **Writing voice:** direct declarative openings; practitioner register; lead with the finding;
  short punchy claims; inline caveats; concrete before abstract; unhedged conclusions.
- **Analytics workplan is a decisions-and-constraints register, not a task list.**

### `docs/` Folder Structure

| Folder | Holds |
|---|---|
| `docs/narratives/` | Technical narratives. How a workstream *was* done |
| `docs/publications/` | Paper drafts. Practitioner-facing, Skip's voice |
| `docs/SessionSummaries` | Session summaries. **The canonical path — not `docs/session_summaries/`** |
| `docs/programming_reference/` | Programming references, incl. `yaml_registry_reference.md` |
| `docs/standards/` | Prescriptive standards — `figure_standards.md`, `style_guide.md`, `session_metadata_taxonomy.md` |

**[Still open: confirm the canonical folder for `CLAUDE_WORKING_PREFERENCES.md`, `DATA_GOVERNANCE.md`,
`figure_standards.md`, and `style_guide.md`, then write the paths into their cross-references.]**

**Session summary template — retired July 20.** Working preferences Section 14 is itself the
specification: format, filename, section order, the frontmatter block, and the vocabulary pointer.
A separate template restated the same standard and drifted within two days (`docs/session_summaries/`
vs `docs/SessionSummaries`) while lacking the frontmatter block entirely. Amend Section 14's
*Template* subsection and the Section 5 reference at line ~179, then delete the template.

---

## Session-End Checklist

- [ ] Write the session summary to `docs/SessionSummaries/SessionSummary[MonthDDYYYY].md` — **first**
- [ ] Update this file — overwrite, do not version-suffix. **Written last**
- [ ] Archive a dated copy to Obsidian as `PROJECT_STATE_YYYY-MM-DD.md`
- [ ] Commit both to GitHub — confirm `PROJECT_STATE.md` is actually tracked
- [ ] Re-upload `PROJECT_STATE.md` to project knowledge (replacing the prior copy)
- [ ] Re-upload `hospital_registry.yaml` to project knowledge when it changes locally
- [ ] Confirm `hospital_registry.yaml` is **closed in RStudio** before any patch run
- [ ] Confirm `TEST_FAC` / `TEST_FILENAME` are `NULL` in any script queued for a batch run
