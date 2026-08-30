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
  "APPROVAL OF AGENDA", "CALL TO ORDER", "QUORUM", "ADJOURN", "OTHER BUSINESS"
)
## REVISION (2026-08-28): "IN-CAMERA" / "IN CAMERA" removed from this list
## per Skip's direction. These headings/mentions were being fully excluded
## before Stage 2 ever saw them -- correct for the actual redacted/closed
## content itself (which was never extracted from source in the first
## place, per the extraction mandate), but wrong for the sentence in the
## OPEN, public minutes that simply notes the board moved in/out of an
## in-camera or closed session. That mention is exactly what the v2
## taxonomy's new "In-Camera / Closed Meeting session" item (Governance &
## Compliance -> Oversight, Flag-Only action type) exists to count --
## frequency of use, not content. v2's own Procedural Markers table (the
## canonical "never assign a domain" list) never included In-Camera
## either, which is corroborating evidence this exclusion was a Stage-0
## keyword-list gap, not a deliberate taxonomy decision.
## NOTE: "OTHER BUSINESS" remains excluded here and is NOT one of the four
## documented Procedural Markers categories (Agenda approval / Prior
## minutes approval / Call to order-quorum / Adjournment) either -- a
## pre-existing scope decision, not raised as an issue, left as-is.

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
## Copy these nine keys exactly from board_taxonomy_reference.rds's
## `domain` column if this list is ever touched again -- don't retype by
## hand. Also added: Community_Relations_Partnerships (v2's new 9th
## domain) with a starter keyword set -- these are PROPOSED, not
## validated against the corpus yet, and should be reviewed/adjusted by
## Skip rather than treated as final, same as any other DOMAIN_KEYWORDS
## expansion (this list's own long-standing convention: expanding it is a
## scope decision, not a mechanical one).
DOMAIN_KEYWORDS <- list(
  "Executive_Leadership" = c("CEO", "CHIEF EXECUTIVE", "CHAIR'S REPORT"),
  "Medical_Staff_Clinical_Governance" = c("MEDICAL ADVISORY", "MEDICAL AFFAIRS",
                                          "PROFESSIONAL STAFF", "CREDENTIAL", "PRIVILEGE", "MAC", "PHYSICIAN"),
  "Financial_Stewardship" = c("BUDGET", "FINANC", "AUDIT", "RESOURCES COMMITTEE",
                              "RESOURCES CONVERSATION", "CONTRACT", "PROCUREMENT", "INVESTMENT", "SIGNING"),
  "Strategic_Direction" = c("STRATEG"),
  "Quality_Patient_Safety" = c("QUALITY", "PATIENT SAFETY", "ACCREDITATION"),
  "Corporate_Constitutional" = c("BYLAW", "BY-LAW", "CORPORATE OBJECTS"),
  "Governance_Compliance" = c("CONFLICT OF INTEREST", "GOVERNANCE", "COMPLIANCE",
                              "BOARD DEVELOPMENT", "BOARD EVALUATION"),
  "Risk_Management" = c("RISK", "GENERATOR", "INFRASTRUCTURE", "EMERGENCY PREPAREDNESS"),
  ## PROPOSED -- new v2 domain, not yet validated against the corpus.
  "Community_Relations_Partnerships" = c("VOLUNTEER", "LIAISON COMMITTEE",
                                         "PARTNERSHIP", "ONTARIO HEALTH", "LHIN")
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
         "domain_hint", "needs_narrative_split", "word_count", "unit_text")]
}

## ---------------------------------------------------------------------
## 7. Test harness against the two pasted samples
## ---------------------------------------------------------------------
if (sys.nframe() == 0) {
  samples <- list(
    campbellford = "samples/campbellford_328.txt",
    sinai = "samples/sinai_3328.txt"
  )
  for (nm in names(samples)) {
    path <- samples[[nm]]
    if (!file.exists(path)) next
    txt <- paste(readLines(path, warn = FALSE), collapse = "\n")
    out <- extract_stage0(txt, fac = nm, doc_date = NA)
    cat("\n============================\n", nm, " -- ", nrow(out), " units\n============================\n", sep = "")
    for (i in seq_len(nrow(out))) {
      r <- out[i, ]
      cat(sprintf("[%2d] sec=%-4s subsec=%-24s item=%-4s motion=%-11s kind=%-10s mot=%-5s bund=%-5s excl=%-5s narsplit=%-5s wc=%-4d dom=%s\n    %s\n",
                  r$unit_id, r$section_num, substr(ifelse(is.na(r$subsection_title),"",r$subsection_title),1,22),
                  r$item_num, ifelse(is.na(r$motion_num),"",r$motion_num), r$unit_kind,
                  r$is_motion, r$is_bundled, r$is_procedural_excluded, r$needs_narrative_split,
                  r$word_count, ifelse(is.na(r$domain_hint),"-",r$domain_hint),
                  substr(paste0(ifelse(is.na(r$item_title),"",r$item_title)," | ",r$unit_text),1,160)))
    }
    write.csv(out, paste0("output_", nm, ".csv"), row.names = FALSE, na = "")
  }
}