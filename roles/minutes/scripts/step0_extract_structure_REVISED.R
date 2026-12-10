## step0_extract_structure.R
## TestCode pilot (v2 / "fresh pilot") -- Stage 0 extraction prototype.
##
## Purpose: turn one meeting's `full_text` into a tidy, hierarchy-aware set of
## "units" (sections / subsections / items / motions) BEFORE any taxonomy
## matching happens. This is deterministic, regex/heuristic based -- no LLM
## calls in this script. Units flagged needs_narrative_split are the ones a
## later Stage 0b (LLM-assisted) pass should look at.
##
## Base R only (no stringr/tidyverse) -- matches step3c_two_pass.R's own
## regex conventions (grepl/sub/gsub with perl=TRUE) and needs no package
## install to run.
##
## Validated against two real samples (Campbellford Jan 2023, Sinai Health
## Apr 2018) pasted directly from Skip's console output. NOT yet run against
## the full corpus -- this is a first testable skeleton, not a finished
## parser. Expect it to need iteration once it sees more documents.
## Deliberately NOT attempting to un-scramble two-column-table interleaving
## (the Campbellford PAGE 1/1.2 issue) -- Skip confirmed that layout is rare
## in the corpus, so it's flagged (is_possible_interleaved) rather than fixed.
##
## REVISION (Aug 24, 2026): two real bugs found and fixed against real Aug
## 23-evening batch-run samples (FAC 718, 969) -- see the Session Handoff
## Summary for the full mechanism writeups; short version:
##   - "Bug C" -- strip_frontmatter() could discard an entire meeting's
##     real content (not just frontmatter) when a document's early
##     headings lacked numbers and a late heading was the first line to
##     match its pattern. Now bounded to a window near the top of the
##     document; falls back to keeping everything unchanged rather than
##     risking mass deletion. See strip_frontmatter()'s own comment.
##   - "Bug A" -- bare "N. Title" headings in mixed/title case (not ALL
##     CAPS) were always classified item_bare, which never set
##     cur_section_num -- correct for Campbellford/Sinai's nested,
##     resetting item numbering, but wrong for documents (e.g. Joseph
##     Brant) whose ENTIRE top-level structure is bare mixed-case
##     numbering with no ALL-CAPS section ever. Fixed with a
##     document-level has_any_section fallback in build_units() -- see
##     that function's own comment and the item_bare branch.
## Neither fix has been re-validated against the real full corpus yet
## (no data access from this environment) -- validated here against the
## real sample text Skip pasted into the session, reconstructed into
## local fixtures, plus regression fixtures for the previously-confirmed
## Campbellford/Sinai/RVH/858/933 shapes. Treat as tested-but-not-yet-
## run-at-scale until the next real batch run confirms it.
##
## REVISION (Aug 22, 2026, later session): decimal item headings now also
## match an "N.N." style with a trailing period before the title (e.g.
## Michael Garron's "3.1. Nominating Committee Update...", vs. Sinai/
## Campbellford's "5.1 Operating Budget..." with no period). Found via a
## real sample Skip pulled after noticing these sub-items weren't showing
## up as separate units -- they were silently falling through to plain
## body text and getting absorbed into the parent section instead. Two
## spots changed: the re_decimal detection regex in classify_lines(), and
## the title-stripping regex in build_units()'s item_decimal branch (both
## now allow an optional "\\.?" before the required whitespace).

## ---------------------------------------------------------------------
## 0. Small base-R regex helpers (vectorized, NA-safe -- stringr substitutes)
## ---------------------------------------------------------------------
detect <- function(x, pattern) grepl(pattern, x, perl = TRUE)

extract_first <- function(x, pattern) {
  m <- regexpr(pattern, x, perl = TRUE)
  out <- rep(NA_character_, length(x))
  hit <- m > -1
  out[hit] <- regmatches(x, m)[hit]
  out
}

replace_first <- function(x, pattern, replacement = "") {
  sub(pattern, replacement, x, perl = TRUE)
}

word_count <- function(x) {
  vapply(gregexpr("\\S+", x), function(m) if (identical(c(m), -1L)) 0L else length(m), integer(1))
}

any_fixed_hit <- function(hay, needles) {
  any(vapply(needles, function(n) grepl(n, hay, fixed = TRUE), logical(1)))
}

## ---------------------------------------------------------------------
## 1. Line classification
## ---------------------------------------------------------------------
## Every non-blank line in the body gets classified as one of:
##   "section_major"   -- e.g. "1.0 CALL TO ORDER" (Sinai-style N.0)
##   "section_bare"    -- e.g. "3. CONSENT AGENDA" (Campbellford-style bare N.,
##                        ALL-CAPS title -- distinguished from item_bare below
##                        by title case: ALL CAPS => section, Mixed Case => item)
##   "item_decimal"    -- e.g. "5.1 Operating Budget..." / "2.1 Board Committee Reports"
##   "item_bare"       -- e.g. "1. H-SPA and M-SPA Approval" (bare N., mixed case)
##   "subheader"       -- short line, no terminal punctuation, not numbered,
##                        followed by an item_bare line (a committee name)
##   "motion_marker"   -- "Motion #1:", "Motion:", "Motion 14:" etc.
##   "frontmatter"     -- PRESENT:/REGRETS:/GUESTS:/ALSO PRESENT:/RECORDER: lines
##   "blank"           -- whitespace-only line
##   "body"            -- everything else (the actual prose / motion text)

classify_lines <- function(lines) {
  n <- length(lines)
  cls <- rep("body", n)
  is_blank <- trimws(lines) == ""
  
  re_major   <- "^\\s*\\d+\\.0\\s+[A-Z]"                       # "1.0 CALL TO ORDER"
  re_decimal <- "^\\s*\\d+\\.\\d+\\.?\\s+[A-Za-z]"              # "5.1 Operating Budget..." /
  # "3.1. Nominating Committee..."
  # (optional trailing period --
  # added Aug 22, Michael Garron
  # sample uses "N.N." style)
  re_bare    <- "^\\s*\\d+\\.\\s*[A-Za-z_]"                     # "3. CONSENT AGENDA" / "1. H-SPA..."
  re_motion  <- "^\\s*Motion\\s*#?\\d*\\s*:"                    # "Motion #1:" / "Motion:"
  re_front   <- "^\\s*(PRESENT|REGRETS|GUESTS|ALSO PRESENT|RECORDER)\\s*:"
  
  for (i in seq_len(n)) {
    if (is_blank[i]) { cls[i] <- "blank"; next }
    ln <- lines[i]
    if (detect(ln, re_front)) { cls[i] <- "frontmatter"; next }
    if (detect(ln, re_motion)) { cls[i] <- "motion_marker"; next }
    if (detect(ln, re_major)) { cls[i] <- "section_major"; next }
    if (detect(ln, re_decimal)) { cls[i] <- "item_decimal"; next }
    if (detect(ln, re_bare)) {
      title_part <- trimws(replace_first(ln, "^\\s*\\d+\\.\\s*"))
      is_allcaps <- title_part == toupper(title_part) && grepl("[A-Z]", title_part)
      cls[i] <- if (is_allcaps) "section_bare" else "item_bare"
      next
    }
  }
  
  ## subheader detection: a short, unnumbered, punctuation-free line whose
  ## next non-blank line is item_bare (e.g. "Resources Committee" right
  ## before "1. H-SPA and M-SPA Approval")
  next_nonblank <- function(i) {
    j <- i + 1
    while (j <= n && cls[j] == "blank") j <- j + 1
    if (j <= n) j else NA_integer_
  }
  for (i in seq_len(n)) {
    if (cls[i] != "body") next
    ln <- trimws(lines[i])
    if (ln == "") next
    short_enough <- nchar(ln) <= 60
    no_terminal_punct <- !detect(ln, "[.!?]$")
    not_just_digits <- !detect(ln, "^\\d+$")  # a lone page number is not a committee subheader
    nb <- next_nonblank(i)
    followed_by_item <- !is.na(nb) && cls[nb] == "item_bare"
    if (short_enough && no_terminal_punct && not_just_digits && followed_by_item) cls[i] <- "subheader"
  }
  cls
}

## ---------------------------------------------------------------------
## 2. Hierarchy builder
## ---------------------------------------------------------------------
## Walks the classified lines and assigns each accumulated text block a
## path: section_num/title, subsection_title, item_num/title, motion_num --
## using a small state machine, per the disambiguation rules worked out
## against the two real samples:
##   - section_major / section_bare  -> new top-level section, reset below it
##   - item_decimal whose leading integer matches the current section's
##     leading integer -> item within that section (both hospitals use
##     "N.N" this way)
##   - item_decimal whose leading integer does NOT match -> defensive
##     fallback: treat as a new top-level section
##   - subheader -> opens a new (unnumbered) subsection under the current
##     section (e.g. "Resources Committee"); item numbering below it is
##     expected to restart at 1
##   - item_bare -> item within the current subsection if one is open,
##     else item within the current section
##   - motion_marker -> starts a new motion sub-unit under the current item

build_units <- function(lines, cls, fac = NA, doc_date = NA, has_any_section = TRUE) {
  ## has_any_section: TRUE if classify_lines() found at least one
  ## section_major/section_bare line anywhere in this document -- computed
  ## once by extract_stage0() and passed in. Used below by the item_bare
  ## branch ("Bug A" fix) to distinguish two real, distinct document
  ## conventions that both produce bare "N. Title" lines:
  ##   - Campbellford/Sinai-style: ALL-CAPS bare numbers ARE real
  ##     top-level sections (section_bare); mixed-case bare numbers are
  ##     genuinely nested item-level numbering under a subsection, and
  ##     RESET per subsection (e.g. "1. H-SPA and M-SPA Approval" under
  ##     "Resources Committee"). has_any_section is TRUE here -- fallback
  ##     below does NOT fire, unchanged from before.
  ##   - Joseph Brant-style (FAC 718, confirmed via real data Aug 24):
  ##     the ENTIRE top-level structure is bare mixed-case numbers run
  ##     straight through ("1. Call to Order" ... "14. Adjournment & Next
  ##     Meeting"), never resetting, with NO all-caps section ever.
  ##     has_any_section is FALSE here -- real, clean structure, but
  ##     every heading was being classified item_bare (mixed case fails
  ##     the ALL-CAPS test), and item_bare never used to set
  ##     cur_section_num, so section_num stayed NA for the WHOLE
  ##     document -- tripping NO_HEADERS_DETECTED even though nothing
  ##     was actually missed. Confirmed the same silent mislabeling was
  ##     happening in FAC 969's "OK" meetings too, just masked there by
  ##     an unrelated defensive fallback elsewhere in this function
  ##     (see the item_decimal branch) firing on a later N.N item.
  n <- length(lines)
  units <- list()
  cur_section_num <- NA_character_; cur_section_title <- NA_character_
  cur_subsection <- NA_character_
  cur_item_num <- NA_character_;    cur_item_title <- NA_character_
  cur_motion_num <- NA_character_
  buffer <- character(0)
  unit_kind <- "body"
  
  has_open_heading <- FALSE  # tracks whether the current heading context has
  # already produced a unit -- needed because some
  # items carry their ENTIRE content on the heading
  # line itself (e.g. "1.3 Declaration of Conflicts
  # of Interest There were no conflicts declared.")
  # with no separate body line following. Without
  # this, flush() below would silently drop them
  # (confirmed bug: dropped Campbellford's 1.3 and
  # 8.1 entirely in the first test run).
  
  flush <- function() {
    txt <- trimws(paste(buffer, collapse = " "))
    if (!nzchar(txt)) {
      ## heading-only unit: fall back to the ITEM's own title as the content
      ## (e.g. "1.3 Declaration of Conflicts of Interest There were no
      ## conflicts declared." carries its whole content on the heading
      ## line). A bare section/subsection transition with no item and no
      ## body text (e.g. "Resources Committee" on its own, or "3.0 REPORTS"
      ## on its own) is a pure structural label, not content -- skip it
      ## rather than emit an empty/meaningless row.
      txt <- if (!is.na(cur_item_title)) cur_item_title else ""
    }
    if (nzchar(txt)) {
      units[[length(units) + 1]] <<- data.frame(
        fac = fac, doc_date = doc_date,
        section_num = cur_section_num, section_title = cur_section_title,
        subsection_title = cur_subsection,
        item_num = cur_item_num, item_title = cur_item_title,
        motion_num = cur_motion_num,
        unit_kind = unit_kind,
        unit_text = txt,
        stringsAsFactors = FALSE
      )
    }
    buffer <<- character(0)
    has_open_heading <<- FALSE
  }
  
  leading_int <- function(x) suppressWarnings(as.integer(extract_first(x, "^\\s*\\d+")))
  
  for (i in seq_len(n)) {
    c_i <- cls[i]; ln <- lines[i]
    if (c_i %in% c("blank", "frontmatter")) next
    
    if (c_i %in% c("section_major", "section_bare")) {
      flush()
      cur_section_num <- trimws(extract_first(ln, "^\\s*\\d+(\\.\\d+)?"))
      cur_section_title <- trimws(replace_first(ln, "^\\s*\\d+(\\.\\d+)?\\.?\\s*"))
      cur_subsection <- NA_character_
      cur_item_num <- NA_character_; cur_item_title <- NA_character_
      cur_motion_num <- NA_character_
      unit_kind <- "section_heading"
      has_open_heading <- TRUE
      next
    }
    
    if (c_i == "item_decimal") {
      num <- trimws(extract_first(ln, "^\\s*\\d+\\.\\d+"))
      lead <- leading_int(num)
      flush()
      if (is.na(cur_section_num) || is.na(leading_int(cur_section_num)) ||
          lead != leading_int(cur_section_num)) {
        cur_section_num <- as.character(lead)  # defensive fallback
        cur_section_title <- NA_character_
      }
      cur_item_num <- num
      ## strip the leading "N.N" AND an optional trailing "." before the
      ## title text (Michael Garron-style "3.1. Nominating Committee...")
      ## -- without the "\\.?" here the stray period would be left stuck
      ## to the front of cur_item_title.
      cur_item_title <- trimws(replace_first(ln, "^\\s*\\d+\\.\\d+\\.?\\s*"))
      cur_motion_num <- NA_character_
      unit_kind <- "item_heading"
      has_open_heading <- TRUE
      next
    }
    
    if (c_i == "subheader") {
      flush()
      cur_subsection <- trimws(ln)
      cur_item_num <- NA_character_; cur_item_title <- NA_character_
      cur_motion_num <- NA_character_
      unit_kind <- "subsection_heading"
      has_open_heading <- TRUE
      next
    }
    
    if (c_i == "item_bare") {
      flush()
      cur_item_num <- trimws(extract_first(ln, "^\\s*\\d+\\."))
      cur_item_title <- trimws(replace_first(ln, "^\\s*\\d+\\.\\s*"))
      cur_motion_num <- NA_character_
      unit_kind <- "item_heading"
      has_open_heading <- TRUE
      ## "Bug A" fix (Aug 24, 2026) -- see has_any_section comment above
      ## build_units(). Only fires for documents with zero real
      ## section-level headings anywhere; Campbellford/Sinai-shaped
      ## documents (has_any_section == TRUE) are unaffected.
      if (!has_any_section) {
        cur_section_num <- cur_item_num
        cur_section_title <- cur_item_title
      }
      next
    }
    
    if (c_i == "motion_marker") {
      flush()
      cur_motion_num <- trimws(extract_first(ln, "^\\s*Motion\\s*#?\\d*\\s*:"))
      rest <- trimws(replace_first(ln, "^\\s*Motion\\s*#?\\d*\\s*:"))
      unit_kind <- "motion"
      has_open_heading <- TRUE
      if (nzchar(rest)) buffer <- c(buffer, rest)
      next
    }
    
    ## plain body line -> accumulate into current buffer
    if (unit_kind %in% c("section_heading", "subsection_heading", "item_heading")) {
      unit_kind <- "narrative"  # first body text under a heading, not itself a motion
    }
    buffer <- c(buffer, trimws(ln))
  }
  flush()
  
  if (length(units) == 0) return(data.frame())
  do.call(rbind, units)
}

## ---------------------------------------------------------------------
## 3. Preprocessing: strip frontmatter
## ---------------------------------------------------------------------
strip_frontmatter <- function(lines) {
  ## drop everything up to the first line that looks like the start of
  ## substantive numbered business, or the literal agenda-table header.
  ##
  ## FIX (Aug 24, 2026, "Bug C"): originally searched the WHOLE document for
  ## the first matching line and cut everything before it. Confirmed via
  ## real text (FAC 969 / Ontario Shores, Sept 14 2022 meeting) that this
  ## can catastrophically discard genuine content, not just frontmatter --
  ## that document's EARLY headings ("Welcome & Call to Order",
  ## "Confirmation of Agenda", "Chair's Remarks") happen to carry no numbers
  ## at all (unlike this same facility's other sampled meetings), so the
  ## first line anywhere to match the pattern was "7. New Business" near
  ## the very end -- silently deleting the welcome, declarations, consent
  ## agenda, chair's remarks, full CEO report, full PIC report, and five
  ## credentialing motions in between. Confirmed: the single surviving unit
  ## started mid-sentence inside "New Business," with nothing before it.
  ##
  ## Real frontmatter (title block, PRESENT/REGRETS/STAFF/GUESTS tables,
  ## call-to-order lead-in) never ran past ~40 lines in any real sample
  ## seen this session, including the longest multi-column attendee tables
  ## (Ontario Shores, SickKids, Joseph Brant). Bounding the search to a
  ## window near the top (2x margin over the longest real example, capped
  ## at half the document for short ones) means a stray late match can no
  ## longer cause mass content loss: if nothing matches within the window,
  ## the function now falls back to returning the lines UNCHANGED -- a
  ## little extra frontmatter noise surviving into the first real unit --
  ## rather than searching further and risking deleting real content. This
  ## matches the keep-too-much-not-too-little bias already used elsewhere
  ## in this script (see build_units()'s flush(), which never drops a
  ## heading-only unit's content). A document handled this way will likely
  ## still end up correctly flagged by classify_structure() in
  ## step0_batch_run.R (its un-split opening block trips the sparsity
  ## check) -- that's the right outcome: visible for review, not silently
  ## deleted.
  start_pat <- "^\\s*\\d+\\.0?\\s+[A-Z]|^AGENDA ITEMS"
  window <- min(80L, ceiling(length(lines) / 2))
  hit <- if (window == 0) integer(0) else which(detect(lines[seq_len(window)], start_pat))
  if (length(hit) == 0) return(lines)
  lines[hit[1]:length(lines)]
}

PROCEDURAL_EXCLUDED_KEYWORDS <- c(
  "APPROVAL OF AGENDA", "CALL TO ORDER", "QUORUM", "ADJOURN",
  "IN-CAMERA", "IN CAMERA", "CLOSED SESSION", "RESUME PUBLIC SESSION"
)
## REVISION (2026-08-31, Skip's direction): "OTHER BUSINESS" removed from
## this list. Unlike the other entries here, "Other Business" is a
## miscellany bucket, not a fixed piece of meeting mechanics -- whatever
## gets raised under it could substantively belong to any domain (a
## budget question, a risk item, a partnership update). Excluding it
## outright was silently discarding that content's chance to be
## domain-matched; it should flow through to Stage 2 like any other unit
## instead. It was also never one of the documented Procedural Markers
## categories in the taxonomy doc (see the removed NOTE below, kept in
## the git history of this file, not reproduced here) -- so dropping it
## also brings this list back in line with the taxonomy's own canonical
## list, same motivation as the In-Camera change above.
## REVISION (2026-08-31, v3): "IN-CAMERA" / "IN CAMERA" / "CLOSED SESSION" /
## "RESUME PUBLIC SESSION" added back to this list -- this REVERSES the
## 2026-08-28 removal documented immediately below (kept for history: the
## record of *why* it was removed still matters, it's just no longer
## where the taxonomy landed).
##
## What changed: Skip's Aug 31 v3 taxonomy revision moved "In-Camera /
## Closed Meeting session" OUT of Oversight (where v2 had it as a
## Flag-Only specific item, filed under the old Governance & Compliance
## domain's Oversight sub-tier) and INTO Procedural Markers outright.
## Skip's reasoning (from the v3 doc): in the Ontario public-hospital
## context, an in-camera marker in the open minutes is very unlikely to
## ever carry analytically useful content beyond "this occurred," so
## it's a meeting-mechanics marker, not a classified taxonomy item.
## Frequency is still tracked -- just via this function / the unit-level
## is_procedural flag downstream now, instead of via domain_hint plus a
## Flag-Only specific item. This also makes the taxonomy doc's own
## Procedural Markers table (which explicitly lists In-Camera as a
## category, new in v3) agree with this script's exclusion list again --
## they had been DELIBERATELY disagreeing since Aug 28 (that revision's
## whole point was to let In-Camera through to domain_hint instead of
## excluding it), and that arrangement is now obsolete.
##
## ORIGINAL REVISION NOTE (2026-08-28, superseded by the above -- kept
## for history, does not describe current behaviour): "IN-CAMERA" /
## "IN CAMERA" removed from this list per Skip's direction. These
## headings/mentions were being fully excluded before Stage 2 ever saw
## them -- correct for the actual redacted/closed content itself (which
## was never extracted from source in the first place, per the
## extraction mandate), but wrong, at the time, for the sentence in the
## OPEN, public minutes that simply notes the board moved in/out of an
## in-camera or closed session. That mention was, at the time, exactly
## what the v2 taxonomy's "In-Camera / Closed Meeting session" item
## (Governance & Compliance -> Oversight, Flag-Only action type) existed
## to count -- frequency of use, not content. v2's own Procedural Markers
## table did NOT include In-Camera either, which was corroborating
## evidence at the time that the exclusion was a Stage-0 keyword-list
## gap, not a deliberate taxonomy decision. The v3 revision above changes
## that: In-Camera is now explicitly a Procedural Marker, so the gap this
## note describes no longer exists -- it should be excluded again.

is_procedural_excluded <- function(section_title, item_title) {
  hay <- toupper(paste(section_title, item_title, sep = " "))
  any_fixed_hit(hay, PROCEDURAL_EXCLUDED_KEYWORDS)
}

## ---------------------------------------------------------------------
## 4. Domain hint (keyword lookup against the heading path only -- a HINT,
##    not a classification; see framing note Open Question #2)
## ---------------------------------------------------------------------
## REVISION (2026-08-28): keys converted to the locked-down ASCII
## snake_case domain slugs (see taxonomy_parse_v2.R's slugify_domain() --
## these are generated from the taxonomy doc's own headings, not
## hand-retyped independently, which is what let "Corporate/Constitutional"
## silently drift from the taxonomy's "Corporate / Constitutional" before).
## Copy these keys exactly from board_taxonomy_reference.rds's `domain`
## column if this list is ever touched again -- don't retype by hand.
##
## REVISION (2026-08-31, v3): "Governance_Compliance" retired as a single
## key and split into "Compliance" and "Oversight" below -- v3's taxonomy
## promotes both of that domain's former Sub-Tiers to standalone domains
## (see taxonomy_parse_v2.R's own v3 revision note). The old combined
## key's five keywords are reassigned by which v3 domain their underlying
## taxonomy item now belongs to:
##   - "CONFLICT OF INTEREST" -> Compliance (Compliance's "Conflict of
##     interest policy & annual director disclosures" item)
##   - "COMPLIANCE" (bare)    -> Compliance (the general regulatory-
##     compliance items -- BPSAA declarations, PHIPA/OHSA/environmental/
##     labour law -- all live in Compliance in v3)
##   - "BOARD DEVELOPMENT"    -> Oversight (Oversight's "Board education
##     and professional development updates" item)
##   - "BOARD EVALUATION"     -> Oversight (Oversight's "Board
##     self-evaluation / governance self-assessment" item -- this is the
##     one that actually CHANGED domains in v3, per Skip's Aug 31
##     direction: filed under the old combined domain's Compliance-side
##     sub-tier before, it now lives in Oversight)
##   - "GOVERNANCE" (bare)    -> DROPPED, not reassigned. This was always
##     the vaguest of the five; under the old single combined domain it
##     didn't matter which sub-tier a bare "governance" mention implied,
##     but forcing it into Compliance or Oversight now would be a guess
##     with no real basis. Left out and flagged here rather than silently
##     assigned -- Skip's call whether it belongs to one, both, or
##     neither going forward.
## Two new keywords added, both PROPOSED: "PHIPA" and "OHSA" under
## Compliance -- named directly in the v3 doc's "Regulatory compliance
## (PHIPA, OHSA, environmental, labour law)" item, with no prior keyword
## coverage beyond the bare "COMPLIANCE" catch-all. "MANDATED COMPLIANCE"
## under Oversight -- for Oversight's "Mandated Compliance Reports (HSAA
## and similar funder-required reporting)" item, which names "Compliance"
## in its own item title despite living in the Oversight domain; worth
## its own keyword rather than relying on the (now Compliance-only) bare
## "COMPLIANCE" term to catch it.
##
## REVISION (2026-08-31, Skip's direction, same session): "ONTARIO
## HEALTH" and "LHIN" moved from Community_Relations_Partnerships to
## Compliance, and "MINISTRY OF HEALTH" / "MOH" added new, also under
## Compliance. Skip's framing: these are control/regulatory agencies --
## the body a hospital is answerable to -- not community partners, so a
## mention of them reads as regulatory oversight rather than the
## volunteer/liaison/community-engagement sense the rest of
## Community_Relations_Partnerships's keywords are going for.
## Worth flagging one tension this creates, not silently smoothing over:
## the v3 taxonomy doc's own Community Relations & Partnerships domain
## has a "Partnerships reports and updates" item whose Source Basis is
## explicitly "Ontario Health / LHINs" -- so the taxonomy text itself
## ties these agency names to the Partnerships domain, while this
## keyword move now points them at Compliance instead. That's not a
## contradiction this script can resolve (domain_hint is a heuristic
## feed for comparison against the LLM, not the taxonomy itself, and
## Coding Rule 2's cross-domain allowance means a unit mentioning
## Ontario Health could legitimately match either or both domains) --
## it's just worth knowing the two files now pull in different
## directions on this specific term, in case that shows up as a
## hint/LLM disagreement worth a closer look rather than a bug.
## Also worth flagging: "MOH" is a 3-letter acronym and any_fixed_hit()
## does a plain substring match (fixed = TRUE), not a whole-word match --
## so it will also fire on any longer word that happens to contain "MOH"
## (e.g. a proper name). Not changing the matching function itself here
## (that's a bigger change affecting every keyword in this list, not
## just this one), but flagged since "MOH" is shorter than anything else
## currently in DOMAIN_KEYWORDS and therefore more collision-prone than
## its neighbours.
## All of the above -- the four Governance_Compliance-split
## reassignments, the one drop, the Compliance additions, and this
## agency-keyword move -- are PROPOSED, not validated against the corpus
## yet. Review/adjust before treating as final.
DOMAIN_KEYWORDS <- list(
  "Executive_Leadership" = c("CEO", "CHIEF EXECUTIVE", "CHAIR'S REPORT"),
  "Medical_Staff_Clinical_Governance" = c("MEDICAL ADVISORY", "MEDICAL AFFAIRS",
                                          "PROFESSIONAL STAFF", "CREDENTIAL", "PRIVILEGE", "MAC", "PHYSICIAN"),
  "Financial_Stewardship" = c("BUDGET", "FINANC", "AUDIT", "RESOURCES COMMITTEE",
                              "RESOURCES CONVERSATION", "CONTRACT", "PROCUREMENT", "INVESTMENT", "SIGNING"),
  "Strategic_Direction" = c("STRATEG"),
  "Quality_Patient_Safety" = c("QUALITY", "PATIENT SAFETY", "ACCREDITATION"),
  "Corporate_Constitutional" = c("BYLAW", "BY-LAW", "CORPORATE OBJECTS"),
  ## PROPOSED -- v3 split of the old "Governance_Compliance" key; see the
  ## revision notes above for the per-keyword reassignment reasoning,
  ## including the control-agency keywords added 2026-08-31.
  "Compliance" = c("CONFLICT OF INTEREST", "COMPLIANCE", "PHIPA", "OHSA",
                   "ONTARIO HEALTH", "LHIN", "MINISTRY OF HEALTH", "MOH"),
  ## PROPOSED -- v3 split of the old "Governance_Compliance" key. Note
  ## "BOARD EVALUATION" sits here, not under Compliance -- it moved
  ## domains in v3 (see above).
  "Oversight" = c("BOARD DEVELOPMENT", "BOARD EVALUATION", "MANDATED COMPLIANCE"),
  "Risk_Management" = c("RISK", "GENERATOR", "INFRASTRUCTURE", "EMERGENCY PREPAREDNESS"),
  ## PROPOSED -- new v2 domain, not yet validated against the corpus.
  ## "ONTARIO HEALTH" / "LHIN" moved out to Compliance 2026-08-31 (see
  ## above) -- this domain's keyword set is now the volunteer/liaison/
  ## community-engagement sense only, not funder/regulator mentions.
  "Community_Relations_Partnerships" = c("VOLUNTEER", "LIAISON COMMITTEE",
                                         "PARTNERSHIP")
)

domain_hint <- function(section_title, subsection_title, item_title) {
  hay <- toupper(paste(section_title, subsection_title, item_title, collapse = " "))
  hits <- names(DOMAIN_KEYWORDS)[vapply(DOMAIN_KEYWORDS, function(kw) any_fixed_hit(hay, kw), logical(1))]
  if (length(hits) == 0) return(NA_character_)
  paste(hits, collapse = "; ")
}

## ---------------------------------------------------------------------
## 5. Narrative-split flag (Stage 0b trigger)
## ---------------------------------------------------------------------
## Heuristic only: long body text with NO internal motion markers, sitting
## under a heading whose own title suggests a multi-topic "report" or
## "conversation" section -- these are the Chair's-Report-style blocks that
## need real (likely LLM-assisted) topic splitting, per the Sinai finding.
REPORT_LIKE_HEADINGS <- c("REPORT", "CONVERSATION", "UPDATE", "PROGRAMMATIC")

flag_needs_narrative_split <- function(section_title, item_title, unit_text, unit_kind) {
  if (unit_kind != "narrative") return(FALSE)
  wc <- word_count(unit_text)
  hay <- toupper(paste(section_title, item_title))
  heading_suggests_report <- any_fixed_hit(hay, REPORT_LIKE_HEADINGS)
  wc >= 80 && heading_suggests_report
}

## ---------------------------------------------------------------------
## 5b. Bundled-vote flag: consent-agenda / omnibus-motion patterns, where
## several substantive items are ratified by a single procedural vote
## (Campbellford's Consent Agenda, Sinai's "Omnibus Motion Emanating from
## Board Committee Reports"). Worth carrying as a feature rather than
## losing it, per the design discussion.
## ---------------------------------------------------------------------
BUNDLED_KEYWORDS <- c("OMNIBUS", "CONSENT AGENDA")
flag_bundled <- function(section_title, subsection_title, item_title, unit_text) {
  hay <- toupper(paste(section_title, subsection_title, item_title, unit_text))
  any_fixed_hit(hay, BUNDLED_KEYWORDS)
}

## ---------------------------------------------------------------------
## 5c. Motion/decision-language detector for unit_text content -- catches
## resolution language even when there was no leading "Motion #N:" marker
## line (e.g. Sinai's item 3, which goes straight into "Whereas... Now
## therefore be it resolved..." with no separate Motion: heading).
## ---------------------------------------------------------------------
DECISION_LANGUAGE <- c("be it resolved", "moved that", "moved by", "seconded by",
                       "carried", "whereas")
flag_decision_language <- function(unit_text) {
  hay <- tolower(unit_text)
  any(vapply(DECISION_LANGUAGE, function(k) grepl(k, hay, fixed = TRUE), logical(1)))
}

## ---------------------------------------------------------------------
## 5d. Policy-approval hint (Stage 0 heuristic, cross-cutting, NOT a domain)
## ---------------------------------------------------------------------
## REVISION (2026-09-02, Skip's direction): the v3 taxonomy has no "Policy"
## domain, key, or action_type -- policy approvals (investment policy,
## conflict-of-interest policy, HR policy, etc.) are classified by their
## SUBJECT MATTER domain like everything else (e.g. an investment policy
## still lands in Financial_Stewardship). That's the correct design --
## "policy" is an instrument type, not a governance subject, and adding
## it as an 11th domain would just compete with existing domains on every
## policy-related unit instead of resolving anything. But it means
## "how much of the board's work was policy-making" isn't queryable at
## all right now, even though a policy approval and a one-off motion
## approval currently look identical (both just Action Type = Approve
## under whatever domain fits).
##
## This flag closes that gap the cheap way, mirroring is_procedural's
## existing pattern: a deterministic, title-only heuristic that runs
## for free in this same Stage 0 pass, orthogonal to domain assignment.
## A unit can be BOTH domain_hint = "Financial_Stewardship" AND
## is_policy_hint = TRUE -- these are two independent questions (what is
## this about vs. is this a named-policy instrument), not competing
## classifications.
##
## Deliberately checks TITLES ONLY (section/subsection/item), same as
## domain_hint() -- not unit_text. Board minutes routinely use the word
## "policy" in body prose with no policy-approval action attached (e.g.
## "in accordance with hospital policy," "policy requires quarterly
## review") -- matching body text would flood this flag with false
## positives from incidental mentions. Matching only the heading/title
## restricts it to units that are actually ABOUT a named policy
## (e.g. "Investment Policy Approval," "Update to HR Policy 4.2"),
## which is what "policy hint" is meant to capture.
##
## Named "_hint" (not "is_policy") deliberately, same convention as
## domain_hint -- this is a Stage 0 heuristic to be cross-checked, not a
## final classification. Whether it needs a Stage 2 LLM-judged
## counterpart (catching policy actions with no "policy" wording, e.g.
## "Code of Conduct," "Whistleblower Protection Guidelines") is an open
## question, deferred until this cheap version has been checked against
## real corpus hits.
## PROPOSED -- not yet validated against the corpus. Two known real
## corpus hits exist in the taxonomy's own source items ("investment
## policy," "conflict of interest policy") confirming the keyword is
## live in real minutes text, but the false-positive/false-negative
## rate at scale is unchecked.
POLICY_KEYWORDS <- c("POLICY", "POLICIES")

policy_hint <- function(section_title, subsection_title, item_title) {
  hay <- toupper(paste(section_title, subsection_title, item_title, collapse = " "))
  any_fixed_hit(hay, POLICY_KEYWORDS)
}

## ---------------------------------------------------------------------
## 6. Top-level driver
## ---------------------------------------------------------------------
extract_stage0 <- function(full_text, fac = NA, doc_date = NA) {
  lines <- strsplit(full_text, "\n", fixed = TRUE)[[1]]
  lines <- lines[!detect(lines, "^---\\s*PAGE BREAK\\s*---$")]
  lines <- lines[!detect(lines, "^\\s*\\d+\\s*$")]  # strip stray page-number-only lines
  lines <- strip_frontmatter(lines)
  
  cls <- classify_lines(lines)
  has_any_section <- any(cls %in% c("section_major", "section_bare"))
  df <- build_units(lines, cls, fac = fac, doc_date = doc_date, has_any_section = has_any_section)
  if (nrow(df) == 0) return(df)
  
  df$is_procedural_excluded <- mapply(is_procedural_excluded, df$section_title, df$item_title)
  df$domain_hint <- mapply(domain_hint, df$section_title, df$subsection_title, df$item_title)
  df$is_policy_hint <- mapply(policy_hint, df$section_title, df$subsection_title, df$item_title)
  df$is_motion <- (!is.na(df$motion_num) | df$unit_kind == "motion" |
                     vapply(df$unit_text, flag_decision_language, logical(1)))
  df$is_bundled <- mapply(flag_bundled, df$section_title, df$subsection_title,
                          df$item_title, df$unit_text)
  df$word_count <- word_count(df$unit_text)
  df$needs_narrative_split <- mapply(flag_needs_narrative_split,
                                     df$section_title, df$item_title, df$unit_text, df$unit_kind)
  df$unit_id <- seq_len(nrow(df))
  
  df[, c("unit_id", "fac", "doc_date", "section_num", "section_title",
         "subsection_title", "item_num", "item_title", "motion_num",
         "unit_kind", "is_motion", "is_bundled", "is_procedural_excluded",
         "domain_hint", "is_policy_hint", "needs_narrative_split", "word_count", "unit_text")]
}

## ---------------------------------------------------------------------
## Section 7 (standalone test harness against the two original pasted
## samples) REMOVED 2026-08-31, per Skip's direction. Reasoning for the
## record: this block only ever ran when the file was executed directly
## (guarded by sys.nframe() == 0) -- it was already inert in the actual
## production path, since step0_batch_run.R sources this file rather
## than running it standalone (that's the same sourcing relationship
## behind the separately-tracked step0_batch_run.R filename-mismatch
## bug -- see MINUTES_STATE.md). It also depended on two hand-pasted
## fixture files (samples/campbellford_328.txt, samples/sinai_3328.txt)
## from the very first exploratory session, predating the real
## 1000-meeting batch validation the project has since moved to via
## step0_batch_run.R -- as a smoke test it was already superseded, not
## just unused. If a quick single-document sanity check is ever wanted
## again, `extract_stage0(txt, fac = ..., doc_date = ...)` is still
## exported and callable directly from the console with any pasted
## text -- no harness scaffolding required to do that.
## ---------------------------------------------------------------------