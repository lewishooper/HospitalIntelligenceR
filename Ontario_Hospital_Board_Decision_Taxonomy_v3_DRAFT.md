# Ontario Hospital Board Decision Taxonomy (v3 — DRAFT)

Source: synthesis of Gemini, Claude, and DeepSeek responses to "where must the board approve or oversee," originally built for the two-pass classification pipeline. v2 revised this for the Stage 0–3 funnel's Stage 2 (domain match), per Workstream A of `TestCode — Stage 2+ Development Plan (Post-Review)`.

> **Revision note (August 31, 2026):** Skip made three structural decisions this session, carried through this document: (1) **Governance & Compliance is retired as a combined domain** — the whole taxonomy is governance, so an umbrella domain named "Governance" no longer earns its keep; its two sub-tiers are promoted to standalone domains, **Compliance** and **Oversight**. (2) **Board self-evaluation / governance self-assessment moves from Compliance to Oversight** — Skip's reasoning: self-evaluation is the board monitoring/overseeing *itself*, which fits Oversight's "sustained board-is-informed/monitoring activity" framing better than Compliance's external-standards-adherence framing. (3) **In-Camera / Closed Meeting session moves out of Oversight and into Procedural Markers** — Skip's judgment call: in the Ontario public-hospital context, an in-camera flag in the open minutes is very unlikely to ever carry analytically useful content beyond "this happened," so it's treated as a meeting-mechanics marker (frequency still tracked via the `is_procedural` unit-level flag) rather than a classified Oversight item. This is still a draft pending re-parsing into `board_taxonomy_reference.rds` and a fresh Workstream A sign-off against sample rows — the previous sign-off was against the v2 (9-domain) structure and does not carry forward automatically.

**Columns:**

- **Domain** — governance category (`## ` heading)
- **Specific Item** — the discrete decision/action
- **Action Type** — Approve / Attest / Monitor-Oversight / Receive-Report / Flag-Only (see definitions below)
- **Authority Tier** — Statutory / Ministry-Gated / Accountability / Best Practice (see definitions below)
- **Source Basis** — legislative or policy hook, where one exists
- **Identified By** — which AI(s) named this item (`—` for items added in v2/v3, not part of the original Gemini/Claude/DeepSeek synthesis)
- **Notes** — flags on ambiguous tier calls or classification caveats

*(The v2 Sub-Tier column is retired in v3 — Compliance and Oversight are now domains in their own right, so a sub-tier field to keep them queryable without a 9th domain is no longer needed.)*

### Action Type definitions

- **Approve** — formal board vote required before the item takes effect
- **Attest** — board formally certifies/signs off on completeness or accuracy of something (not creating it, confirming it)
- **Monitor-Oversight** — sustained, recurring tracking with visible engagement (discussion, follow-up, corrective action) — typically spans multiple meetings
- **Receive-Report** — a report is tabled/presented at a single meeting with no visible discussion or follow-up recorded
- **Flag-Only** *(introduced in v2)* — the item's occurrence is tracked as a frequency signal even when its substantive content is unavailable. **Currently unused as of v3** — its one use case (In-Camera / Closed Meeting) moved to Procedural Markers this revision, which tracks frequency via the unit-level `is_procedural` flag instead of a specific-item Action Type. Retained here in case a future item needs the same "count it, can't classify it" treatment.

### Authority Tier definitions

- **Statutory** — a specific act/section names this obligation directly
- **Ministry-Gated** — board approval is a required first step, but the action isn't final until the Minister/Lieutenant Governor ratifies
- **Accountability** — required by a funding/service contract (e.g., Ontario Health service accountability agreements) rather than statute
- **Best Practice** — expected by governance codes, OHA guidance, or fiduciary norms, without a specific statutory or contractual trigger

------

## Coding Rules (quote verbatim into the Stage 2 prompt)

These are instructions for the classifier, not taxonomy rows. Per Workstream C.1, a local model responds more reliably to an explicit prompt instruction than to a change buried in reference data, so these should be pasted into `step2_domain_match_poc.R`'s system prompt directly, not just implied by the table changes below.

1. **Committee-minutes-receipt rule.** If the unit is a committee's minutes or report tabled to the board — including via consent agenda — classify it by the **committee's own subject-matter domain**, regardless of whether the minutes show recorded board discussion. Receiving a committee's report makes the board responsible for that content; silence in the minutes is not evidence of "no domain," it is evidence of a consent-agenda pattern.
2. **Cross-domain output rule.** Stage 2 may emit **up to 2 domains for any unit**, decided from that unit's actual content — this is **not** a pre-flagged property of specific taxonomy items, and it can't be, since Stage 2 only matches domains; specific items aren't matched until Stage 3. Any two domains can co-occur if a unit's content genuinely, substantively supports both — do not restrict this to a whitelist. Two guardrails, so this doesn't become a general hedge: (a) each of the two domains must be independently supported by real content in the unit, not just plausibly adjacent — a unit is not "cross-domain" merely because its heading is vague; (b) reserve the second domain for units where a single-domain answer would genuinely lose something, not for every borderline case. Accreditation-type content (spanning Quality & Patient Safety and **Oversight**, and potentially Risk Management) and redevelopment/capital-campaign content (spanning Strategic Direction, Financial Stewardship, and Community Relations & Partnerships) are two patterns that make good few-shot examples for Workstream C.2 — illustrations of the *kind* of content this applies to, not an exhaustive list of which domains are allowed to pair. *(v3 note: the accreditation example previously named "Governance & Compliance" as the second domain — updated to Oversight, since accreditation content's Action Type, Receive-Report/Monitor-Oversight, now maps to the Oversight domain rather than the retired combined domain.)*
3. **Procedural marker rule.** Purely procedural units — approve agenda, approve prior minutes, call to order/quorum, adjournment, **and (new in v3) In-Camera / Closed Meeting session** — are **never assigned a domain**. These units should still be explicitly tagged (`is_procedural = TRUE` at the unit level, not silently dropped) so their frequency is itself an available analytical signal. See the Procedural Markers table at the end of this document for the canonical list of what counts.
4. **Domain name canonicalization.** The canonical domain name is **`Corporate / Constitutional`** (spaces around the slash, exactly as headed below). The variant `Corporate/Constitutional` (no spaces) is a label-drift bug, not an alternate spelling — fix at the source file(s), not with a normalization function that papers over it downstream. *(Compliance and Oversight, as new v3 domain names, carry no comparable slash/spacing ambiguity — the existing slug-generation convention in `taxonomy_parse_v2.R` applies to them the same as any other heading, with no special-casing needed.)*

------

## Executive Leadership

| Specific Item | Action Type | Authority Tier | Source Basis | Identified By | Notes |
| --- | --- | --- | --- | --- | --- |
| CEO appointment, evaluation, compensation, termination | Approve | Statutory | Fiduciary duty; BPSECA (compensation) | Gemini, Claude, DeepSeek | This domain is deliberately narrow — routine CEO/Chair reporting does **not** belong here. See Oversight below. |
| CEO succession planning | Monitor-Oversight | Best Practice | Governance norm | DeepSeek | |

*(Unchanged in v3.)*

## Medical Staff & Clinical Governance

| Specific Item | Action Type | Authority Tier | Source Basis | Identified By | Notes |
| --- | --- | --- | --- | --- | --- |
| Medical staff appointment, reappointment, privileging, revocation | Approve | Statutory | Public Hospitals Act; MAC recommendation | Gemini, Claude, DeepSeek | |
| Chief of Staff / MAC Chair appointment | Approve | Statutory | PHA | Gemini, Claude, DeepSeek | |
| Medical staff bylaws & rules/regulations | Approve | Statutory | PHA | Gemini, Claude, DeepSeek | |
| Major clinical program initiation, restructuring, or discontinuation | Approve | Best Practice | No single statute; case law on resource-allocation authority | Gemini, DeepSeek | Not named by Claude as a discrete board-approval item |

*(Unchanged in v3.)*

## Financial Stewardship

| Specific Item | Action Type | Authority Tier | Source Basis | Identified By | Notes |
| --- | --- | --- | --- | --- | --- |
| Annual operating & capital budget | Approve | Accountability | Ontario Health service accountability agreements | Gemini, Claude, DeepSeek | Not itemized in PHA itself — Claude's caveat |
| Audited financial statements | Approve | Statutory | ONCA (members approve; board recommends) | Gemini, Claude, DeepSeek | |
| External auditor appointment/removal | Approve | Statutory | ONCA | Claude | |
| Major capital projects / capital business case | Approve | Ministry-Gated | PHA s.4 capital planning protocol | Gemini, Claude | Board approves business case before Ministry submission. This is the **approval** event — see the separate Redevelopment item under Strategic Direction for ongoing progress/monitoring of the same project. |
| Banking, major borrowing, investment policy, major asset disposition | Approve | Best Practice | General fiduciary duty | Gemini, DeepSeek | Ministerial approval applies in some other provinces, not flagged as an Ontario-specific requirement here |
| Consultant expense reporting | Approve/Attest | Statutory | Broader Public Sector Accountability Act | Gemini, Claude | |
| Service accountability agreement (co-signing with Ontario Health) | Approve | Accountability | Ontario Health funding agreement | Gemini | Claude references the mechanism but doesn't list it as a standalone item |
| Quarterly budget variance vs. funding targets | Monitor-Oversight | Accountability | Tied to funding agreement targets | Gemini, DeepSeek | |
| Internal controls, fraud prevention, auditor independence | Monitor-Oversight | Best Practice | Governance norm | Gemini | |

*(Unchanged in v3.)*

## Strategic Direction

| Specific Item | Action Type | Authority Tier | Source Basis | Identified By | Notes |
| --- | --- | --- | --- | --- | --- |
| Strategic plan (multi-year direction, priorities, goals) | Approve | Best Practice / Accountability | OHA guidance; also embedded in Ontario Health accountability agreements | Gemini, Claude, DeepSeek | Sits across both tiers — flagged by Claude as likely cause of inconsistent minuting across your corpus |
| Mission, vision, values | Approve | Best Practice | Governance norm | Gemini, Claude, DeepSeek | |
| Strategic performance indicators/targets | Approve | Best Practice | Governance norm | DeepSeek | |
| Progress against strategic plan | Monitor-Oversight | Best Practice | Governance norm | Gemini, Claude, DeepSeek | |
| Redevelopment / major capital project progress & community engagement | Monitor-Oversight | Best Practice | Governance norm | — | Distinct from the Financial Stewardship approval row above — this is the recurring "board is updated on redevelopment progress / capital campaign / community consultation" pattern. Good candidate for the general cross-domain rule (Coding Rule 2) — Financial Stewardship and/or Community Relations & Partnerships are the domains most likely to co-occur here, decided per-unit from content. |

*(Unchanged in v3.)*

## Quality & Patient Safety

| Specific Item | Action Type | Authority Tier | Source Basis | Identified By | Notes |
| --- | --- | --- | --- | --- | --- |
| Annual Quality Improvement Plan (QIP) | Approve/Attest | Statutory | Excellent Care for All Act, 2010 | Gemini, Claude, DeepSeek | Attestation specifically is non-delegable per Claude's sourcing |
| Executive compensation linked to QIP performance | Approve | Statutory | BPSECA + ECFAA | Gemini, Claude, DeepSeek | |
| Quality committee oversight of clinical indicators, sentinel events, critical incidents | Monitor-Oversight | Statutory | ECFAA (quality committee mandated) | Gemini, Claude, DeepSeek | |
| Serious adverse event reports and corrective action plans | Receive-Report / Monitor-Oversight | Statutory | PHA critical incident reporting to MAC | Gemini, DeepSeek | Classify by whether minutes show follow-up discussion (unchanged open flag, see below) |
| Framework/indicators for monitoring quality and safety | Approve | Best Practice | Governance norm | DeepSeek | |
| Accreditation | Receive-Report / Monitor-Oversight | Best Practice | Accreditation Canada / HSO standards cycle | — | Living here since accreditation standards are substantively clinical-quality frameworks. Good cross-domain candidate with Oversight and/or Risk Management, decided per-unit (Coding Rule 2). |

*(Unchanged in v3 aside from the cross-domain pairing note update.)*

## Corporate / Constitutional

| Specific Item | Action Type | Authority Tier | Source Basis | Identified By | Notes |
| --- | --- | --- | --- | --- | --- |
| Incorporation, amalgamation, letters patent, changes to corporate objects | Approve | Ministry-Gated | PHA s.4(1); ONCA filing requirements | Gemini, Claude | Board approves first, Minister ratifies |
| Corporate bylaws and amendments | Approve | Statutory | ONCA | Gemini, Claude, DeepSeek | Some bylaw provisions affecting member rights also need member approval |
| Board committee terms of reference / delegation of authority framework | Approve | Best Practice | Governance norm | Gemini, Claude | |

*(Unchanged in v3.)*

## Compliance

*(New in v3 — promoted from the v2 "Governance & Compliance → Compliance" sub-tier to a standalone domain. Board self-evaluation moves out of this domain to Oversight — see below.)*

| Specific Item | Action Type | Authority Tier | Source Basis | Identified By | Notes |
| --- | --- | --- | --- | --- | --- |
| Conflict of interest policy & annual director disclosures | Approve/Attest | Statutory | ONCA + PHA + BPSAA layered | Claude, DeepSeek | |
| BPSAA compliance declarations | Attest | Statutory | Broader Public Sector Accountability Act | Claude | |
| Regulatory compliance (PHIPA, OHSA, environmental, labour law) | Monitor-Oversight | Statutory | Named acts | Gemini, DeepSeek | |

*(Row removed, August 31, 2026, Skip's direction: "Board meeting minutes" was listed here as Approve/Best Practice/Fiduciary record-keeping, but it's a procedural item, not a substantive compliance decision — "Prior minutes approval" ("Approval of Minutes of [date]") is already its own category in the Procedural Markers table below. Compliance drops from 4 to 3 items; taxonomy total drops from 44 to 43. Open Flag #6's "4 items" figure for Compliance is now stale — see the Revision Log.)*

## Oversight

*(New in v3 — promoted from the v2 "Governance & Compliance → Oversight" sub-tier to a standalone domain. Absorbs routine board-is-informed/monitoring activity that doesn't fit Executive Leadership's narrow approval framing. Board self-evaluation moves in from Compliance this revision; In-Camera / Closed Meeting session moves out to Procedural Markers this revision.)*

| Specific Item | Action Type | Authority Tier | Source Basis | Identified By | Notes |
| --- | --- | --- | --- | --- | --- |
| Executive/Chair reports and updates (CEO's Report, Chair's Report, kudos/operational updates) | Receive-Report | Best Practice | Governance norm | — | This is the single highest-value fix from the manual review — routine CEO/Chair reporting that isn't about appointment/evaluation/succession. Does **not** apply if the report's content actually evidences one of Executive Leadership's two items — that content wins per the committee-minutes-receipt logic (Coding Rule 1's same "read the content, not the heading" principle). |
| Board education and professional development updates | Receive-Report / Monitor-Oversight | Best Practice | Governance norm | — | Distinct from Board self-evaluation below — this is board members being trained/informed, not evaluating themselves. |
| Board self-evaluation / governance self-assessment | Monitor-Oversight | Best Practice | Governance norm | Gemini, DeepSeek | **Moved from Compliance, August 31, 2026.** Skip's reasoning: this is the board monitoring/overseeing *itself*, which fits Oversight's framing better than Compliance's external-standards-adherence framing. Distinct from Board education above — this is the board evaluating itself, not receiving training. |
| Mandated Compliance Reports (HSAA and similar funder-required reporting) | Receive-Report / Attest | Accountability | Health Service Accountability Agreement and similar funder instruments | — | |
| General informational updates / monitoring not covered by another domain's Monitor-Oversight item | Receive-Report / Monitor-Oversight | Best Practice | Governance norm | — | Deliberate catch-all so Oversight can do its job without forcing every informational unit into an ill-fitting specific item. Use sparingly; if a pattern recurs often enough within this bucket, it should graduate to its own named item rather than stay here. |

## Risk Management

| Specific Item | Action Type | Authority Tier | Source Basis | Identified By | Notes |
| --- | --- | --- | --- | --- | --- |
| Enterprise risk management framework | Approve | Best Practice | Governance norm | DeepSeek | |
| Risk register (cyber, infrastructure, HHR shortages, litigation, workplace safety) | Monitor-Oversight | Best Practice | Governance norm | Gemini | |
| Emergency preparedness / business continuity plan | Approve | Best Practice | Governance norm | DeepSeek | |

*(Unchanged in v3.)*

## Community Relations & Partnerships

| Specific Item | Action Type | Authority Tier | Source Basis | Identified By | Notes |
| --- | --- | --- | --- | --- | --- |
| Volunteer program governance and recognition | Receive-Report / Monitor-Oversight | Best Practice | Governance norm | — | Named per the review's "Potential Taxonomy additions." |
| Committee liaison reports to external/community bodies (e.g., a "Liaison Committee") | Receive-Report | Best Practice | Governance norm | — | Routes unit 14 ("Liaison Committee") and similar content here rather than under Oversight, since a liaison committee's job is specifically to connect the board to an external/community body. |
| Partnerships reports and updates | Receive-Report | Accountability | Ontario Health / LHINs | — | Distinct from the two rows above: this covers formal partnership/collaboration reporting tied to system-level funders and integration bodies (Ontario Health, LHINs and their successor structures), not general community/volunteer engagement or a specific named liaison committee's own reports. |

*(Unchanged in v3.)*

------

## Procedural Markers (excluded from domain matching, tracked by flag)

These units are **never assigned a domain or a specific item.** What matters is that they should be explicitly tagged (`is_procedural = TRUE`) rather than silently absorbed, so their frequency remains an available signal.

| Category | Examples |
| --- | --- |
| Agenda approval | "Approval of Agenda," "Confirmation of Agenda" |
| Prior minutes approval | "Approval of Minutes of [date]" |
| Call to order / quorum | "Call to Order," "Confirmation of Quorum" |
| Adjournment | "Adjournment," "Termination of Meeting," "Next Meeting" (scheduling-only instances) |
| **In-Camera / Closed Meeting session** *(new in v3, moved from Oversight)* | "In-Camera," "Move to Closed Session," "Closed Session," "Resume Public Session." **Skip's judgment, Aug 31, 2026:** in the Ontario public-hospital context, an in-camera marker in the open minutes is very unlikely to ever carry analytically useful content beyond "this occurred" — treated as a meeting-mechanics marker rather than a classified Oversight item. Frequency is still tracked via the unit-level `is_procedural` flag, not lost. |

This table intentionally does not duplicate Stage 0's `PROCEDURAL_EXCLUDED_KEYWORDS` implementation detail — it's the taxonomy-level statement of the rule; the keyword list itself remains Skip's scope call.

------

## Open Flags for Review

**Carried forward, unresolved:**

1. **Strategic plan tier** — split across Best Practice and Accountability; may need one row or a compound tag depending on how your classifier handles multi-tier items.
2. **Major clinical program discontinuation** — only 2 of 3 named it, and even those two didn't cite a specific statute. Worth checking against your minutes corpus to see if this shows up often enough to justify keeping as its own category.
3. **Serious adverse event reports** — the Approve/Attest vs. Receive-Report/Monitor-Oversight split depends on how granular your minutes actually get; may need a coding rule rather than a fixed tier.
4. **Banking/investment/major asset disposition** — grouped as one row here; could be split into three if your minutes distinguish them.
5. **Accreditation and Redevelopment as cross-domain few-shot examples** — both are single-domain rows with the actual second domain left to Stage 2's general per-unit judgment (Coding Rule 2). Worth building the Workstream C.2 few-shot pair from `826_2026-03-12 #8`.

**New in v3, not yet validated:**

6. **Compliance and Oversight item counts are now asymmetric with the rest of the taxonomy** — 3 and 5 items respectively (Compliance was 4, until "Board meeting minutes" was removed as a procedural duplicate August 31, 2026), versus 9 for Financial Stewardship or 2 for Executive Leadership. Not inherently a problem (domain size was never meant to be uniform), but worth watching once real corpus volume runs through Stage 2 — if either domain is rarely or excessively matched relative to its item count, that's a signal worth investigating.
7. **Document title** — this taxonomy has grown beyond a pure "board decisions" framing (Best Practice items, then Procedural tracking, and now a Compliance/Oversight split that's explicitly about board *process* as much as board *decisions*). Retitling to something like "Ontario Hospital Board Decisions and Processes" was discussed but not decided — left as-is (`Board Decision Taxonomy`) pending Skip's confirmation.

------

## Revision Log

- **v1** (original) — Gemini/Claude/DeepSeek synthesis, 8 domains, 35 items, built for the two-pass pipeline's per-item verification approach.
- **v2** (August 27, 2026) — Revised for the Stage 0–3 funnel's Stage 2 domain match. Added Coding Rules; added Governance & Compliance → Oversight sub-tier (5 items); added Accreditation and Redevelopment items; added Community Relations & Partnerships as a new 9th domain; added Procedural Markers reference table. 9 domains, 45 items.
- **v3** (August 31, 2026, this document) — Three structural changes per Skip's direction: (1) Governance & Compliance retired as a combined domain and split into two standalone domains, **Compliance** (originally 4 items) and **Oversight** (5 items) — rationale: the whole taxonomy is governance, so a domain named "Governance" doesn't differentiate; (2) Board self-evaluation / governance self-assessment moved from Compliance to Oversight — it's the board monitoring itself, which fits Oversight's framing; (3) In-Camera / Closed Meeting session moved from Oversight (where it was a Flag-Only specific item) to Procedural Markers (a unit-level `is_procedural` flag) — Skip's judgment that it's very unlikely to carry classifiable content in this corpus. Initial net effect: 10 domains (was 9), 44 specific items (was 45; In-Camera no longer counts as a specific item). **Same-day follow-up (August 31, 2026):** "Board meeting minutes" removed from Compliance — procedural duplicate of the existing "Prior minutes approval" Procedural Marker category, not a substantive compliance item. Compliance drops to 3 items; **taxonomy total is now 43 items across 10 domains.** **Not yet parsed into `board_taxonomy_reference.rds`** against this final 43-item count — `taxonomy_parse_v2.R`'s hard-coded integrity checks need updating from 44 to 43 before the parser can run against this version. **Not yet reviewed by Skip against flagged sample rows** — the v2 sign-off does not carry forward to this structure; a fresh Workstream A gate is needed before Workstream B/C proceed against v3.
