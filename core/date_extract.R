# core/date_extract.R  (v6)
# Extract the MEETING DATE from board minutes text.
# Sourceable function library — no side effects, no I/O.
#
#   extract_meeting_date(text, window_tight = 300, window_wide = 600,
#                        prefer_written = TRUE, fuzzy = TRUE, escalate = TRUE,
#                        stamped_rule = TRUE)
#   extract_meeting_dates(texts, ...)
#
# WHY THIS EXISTS: dedup blocks on the meeting date, and historical placement
# depends on it. Filename dates are date-filed or date-approved depending on the
# hospital (17% coverage in legacy). The document knows what meeting it is. Ask
# the document.
#
# DATE PRIORITY, PROJECT-WIDE:
#   1. extracted_date  — from the document's own text. Use it.
#   2. legacy_date     — not ground truth, but hand-touched and close enough.
#                        The fallback when nothing is extractable.
#   3. filename_date   — last resort.
#
# ─────────────────────────────────────────────────────────────────────────────
# VERSION HISTORY — every change is evidence-driven.
#
# v2  Window 1200 -> 300, and prefer_written added. Legacy run: dates live at
#     median position 67 chars, 95th pct 145. The 1200 window meant 30.3% of docs
#     carried >1 candidate date — the surface that lets the extractor reach the
#     "approval of the minutes of [date]" agenda item. Also: the ISO pattern was
#     2/14 correct, so written-month dates are preferred and numeric is a
#     fallback only.
#
# v3  Fuzzy OCR fallback pass. Review of the 16 undetected legacy docs found
#     misspelled months, missing spaces, and stray OCR characters.
#
# v4  Escalating window, to fix the regression the tight window introduced.
#
# v5  Escalation capped at 600.
#
# v6  LABELLED-DATE PASS for stamped minutes (this version). See below.
#
# ─────────────────────────────────────────────────────────────────────────────
# v6 — THE STAMPED-MINUTES PROBLEM, RESOLVED
#
#   FAC 888 (New Liskeard Temiskaming) publishes minutes through a board portal
#   that stamps THREE dates into the opening region:
#
#     "Generated on: 2022-03-11 08:19:19  CONFIRMED MINUTES  OPEN BOARD OF
#      DIRECTORS MEETING  At the Open Board of Directors Meeting on Mar 1, 2022
#      these minutes were confirmed as presented.  Name: Temiskaming Hospital
#      Date: Tuesday, January 25, 2022  Time: 5:30 PM"
#
#       1. 2022-03-11        after "Generated on:"        PRINT STAMP
#       2. Mar 1, 2022       before "these minutes were   CONFIRMATION MEETING
#                            confirmed as presented"      (a LATER meeting)
#       3. January 25, 2022  after "Date:"                THE MEETING  <-- want
#
#   v5 demotes the ISO stamp (prefer_written), then takes the first WRITTEN date
#   — landing on #2, the confirmation meeting. Consistently 63-98 days late.
#
#   THE FIX IS POSITIVE IDENTIFICATION, NOT DISQUALIFICATION. The document
#   ASSERTS its own meeting date, labelled "Date:". Take the labelled one.
#   Rejecting the other two by stamp vocabulary would work, but it depends on
#   that vocabulary being exhaustive. The label does not.
#
#   GATED ON THE SIGNATURE, NOT ON FAC. A hardcoded fac == "888" is a magic
#   constant: it silently stops working the day Temiskaming changes portals, and
#   silently does nothing if another hospital adopts the same one. The gate is
#   the DOCUMENT-GENERATION SIGNATURE — a print stamp AND a confirmation sentence
#   in the opening region.
#
#   MEASURED BEFORE BUILT (minutes_stamp_scan.R, both corpora, 3,803 documents):
#
#       Full signature (stamp AND confirmation) : 29 docs — FAC 888 ONLY
#                                                 (13 legacy, 16 current)
#       All 29 carry an explicit "Date:" label  : 29/29
#       Confirmation language ALONE             : 826 Kenora (28), 953 Sunnybrook
#                                                 (15), + 5 singletons — ordinary
#                                                 board language ("approved as
#                                                 circulated"), no date caught
#                                                 inside it. Not exposed.
#       Stamp ALONE                             : 967 Cornwall (1 doc)
#
#   No other hospital carries BOTH. The rule fires on exactly 29 documents and
#   cannot misfire elsewhere. NOTE: 888 has ~75 documents across both corpora —
#   the signature is present in only 29. The rest behave normally and are NOT
#   touched. This is why the gate is per-document, never per-hospital.
#
#   NON-REGRESSIVE BY CONSTRUCTION: PASS 0 runs only when the signature is
#   present. If it finds no labelled date, the document falls through to the v5
#   passes unchanged. Detection count cannot fall. stamped_rule = FALSE
#   reproduces v5 exactly.
#
# ── CORRECTION TO THE v5 HEADER ─────────────────────────────────────────────
#
#   v5 recorded an open question hypothesizing that "legacy is RIGHT for 888 and
#   this extractor is WRONG for its 59 documents." THE FIRST HALF IS FALSE.
#
#   Legacy doc 1538:  legacy_date 2021-02-23, document says "Date: Tuesday,
#                     February 23, 2021"                          legacy RIGHT
#   Legacy doc 1540:  legacy_date 2021-05-25, document says "Date: Tuesday,
#                     April 27, 2021". 2021-05-25 is the CONFIRMATION date.
#                                                                 legacy WRONG
#
#   The old script fell into the same trap on some documents and not others.
#   legacy_date IS NOT GROUND TRUTH FOR 888, and 888 therefore has no validation
#   set. v6 is validated by reading the 29 openings directly.
#
#   This does not demote legacy_date generally. It remains the fallback when no
#   internal date can be extracted — hand-touched, and more reliable than the
#   filename. It is simply not a reference to score an extractor against here.
#
# ─────────────────────────────────────────────────────────────────────────────
# STANDING DESIGN DECISIONS
#
# A. ANCHOR TO THE OPENING REGION, NEVER THE WHOLE DOCUMENT. Minutes carry TWO
#    dates: the meeting's own (header) and the previous meeting's (in the
#    "approval of the minutes of [date]" item).
# B. TAKE THE FIRST DATE within the preferred class.
# C. NORMALIZE WHITESPACE FOR MATCHING ONLY. Original text never altered.
# D. NO SILENT FALLBACKS. No date -> NA, confidence "none", no_date_detected.
# E. AMBIGUOUS NUMERIC DATES FLAGGED, NOT RESOLVED ("05/01/2017").
# F. FUZZY, WIDE, AND LABELLED ARE STRICTLY ADDITIVE. None can overwrite a match
#    found by a safer pass. All are flagged so they can be excluded downstream.
#
# PASS ORDER (first hit wins):
#   0. labelled @ tight  — stamped documents only          } FLAGGED stamped_doc
#   1. exact    @ tight (300)  — the safe, validated path
#   2. fuzzy    @ tight (300)  — OCR damage recovery       } FLAGGED fuzzy_matched
#   3. exact    @ wide  (600)  — long-letterhead rescue    } FLAGGED wide_window
#   4. fuzzy    @ wide  (600)  — both problems at once     } FLAGGED both
#
# CONFIDENCE LEVELS:
#   high    — written month name, exact match ("January 5, 2017")
#   medium  — unambiguous numeric (ISO, or d/m/y where the first part > 12)
#   low     — ambiguous numeric (both components <= 12)
#   fuzzy   — recovered by the fuzzy pass. AUDIT SEPARATELY.
#   none    — no date found
# ─────────────────────────────────────────────────────────────────────────────

library(dplyr)
library(stringr)
library(purrr)

.MONTH_MAP <- c(
  jan = 1L, feb = 2L, mar = 3L, apr = 4L, may = 5L, jun = 6L,
  jul = 7L, aug = 8L, sep = 9L, oct = 10L, nov = 11L, dec = 12L
)

.MONTH_FULL <- c("january", "february", "march", "april", "may", "june",
                 "july", "august", "september", "october", "november", "december")

.MONTH_PAT <- "(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\\.?"
.ORD       <- "(?:st|nd|rd|th)?"

.YEAR_MIN <- 1990L
.YEAR_MAX <- as.integer(format(Sys.Date(), "%Y")) + 1L

.WRITTEN_PATTERNS <- c("month_day_year", "day_month_year", "fuzzy_month_day_year",
                       "labelled_date")

# ── v6: STAMPED-DOCUMENT SIGNATURE ──────────────────────────────────────────
# Both must be present for PASS 0 to run. Measured across 3,803 documents:
# only FAC 888 carries both, in 29 of its ~75 documents.

.STAMP_RE   <- "generated\\s+on|printed\\s+on|created\\s+on|produced\\s+on|report\\s+date|run\\s+date"
.CONFIRM_RE <- "these\\s+minutes\\s+were\\s+(confirmed|approved|adopted)|(confirmed|approved|adopted)\\s+as\\s+(presented|circulated)"

# The label that precedes the true meeting date. Allows for OCR eating the space
# after the colon ("Date:Tuesday"). Weekday optional — the observed corpus always
# carries it, but requiring it would make the rule brittle for no gain.
.DATE_LABEL_RE <- "date\\s*:\\s*((mon|tues|wednes|thurs|fri|satur|sun)day,?\\s*)?$"

.LABEL_LOOKBACK <- 25L   # chars before a candidate to test for the label

.safe_date <- function(y, m, d) {
  if (any(is.na(c(y, m, d)))) return(as.Date(NA))
  if (m < 1 || m > 12 || d < 1 || d > 31) return(as.Date(NA))
  if (y < .YEAR_MIN || y > .YEAR_MAX) return(as.Date(NA))
  suppressWarnings(as.Date(sprintf("%04d-%02d-%02d", y, m, d)))
}

.empty_cands <- function() {
  tibble(date = as.Date(character()), confidence = character(),
         pattern = character(), matched = character(), position = integer())
}

# ── EXACT PATTERNS (validated) ──────────────────────────────────────────────
.find_date_candidates <- function(s) {
  cands <- list()
  
  # A: "January 5, 2017" / "Jan. 5 2017" / "Tuesday, January 5, 2017"
  pat_a <- str_c(.MONTH_PAT, "\\s+(\\d{1,2})", .ORD, ",?\\s+(\\d{4})")
  m <- str_match_all(s, regex(pat_a, ignore_case = TRUE))[[1]]
  if (nrow(m) > 0) {
    pos <- str_locate_all(s, regex(pat_a, ignore_case = TRUE))[[1]][, 1]
    for (i in seq_len(nrow(m))) {
      mm <- .MONTH_MAP[[tolower(substr(m[i, 2], 1, 3))]]
      cands[[length(cands) + 1]] <- tibble(
        date = .safe_date(as.integer(m[i, 4]), mm, as.integer(m[i, 3])),
        confidence = "high", pattern = "month_day_year",
        matched = m[i, 1], position = pos[i])
    }
  }
  
  # B: "5 January 2017" / "5th of Jan, 2017"
  pat_b <- str_c("(\\d{1,2})", .ORD, "\\s+(?:of\\s+)?", .MONTH_PAT, ",?\\s+(\\d{4})")
  m <- str_match_all(s, regex(pat_b, ignore_case = TRUE))[[1]]
  if (nrow(m) > 0) {
    pos <- str_locate_all(s, regex(pat_b, ignore_case = TRUE))[[1]][, 1]
    for (i in seq_len(nrow(m))) {
      mm <- .MONTH_MAP[[tolower(substr(m[i, 3], 1, 3))]]
      cands[[length(cands) + 1]] <- tibble(
        date = .safe_date(as.integer(m[i, 4]), mm, as.integer(m[i, 2])),
        confidence = "high", pattern = "day_month_year",
        matched = m[i, 1], position = pos[i])
    }
  }
  
  # C: ISO "2017-01-05" — demoted by prefer_written (was 2/14 correct).
  pat_c <- "(\\d{4})-(\\d{1,2})-(\\d{1,2})"
  m <- str_match_all(s, pat_c)[[1]]
  if (nrow(m) > 0) {
    pos <- str_locate_all(s, pat_c)[[1]][, 1]
    for (i in seq_len(nrow(m))) {
      cands[[length(cands) + 1]] <- tibble(
        date = .safe_date(as.integer(m[i, 2]), as.integer(m[i, 3]), as.integer(m[i, 4])),
        confidence = "medium", pattern = "iso",
        matched = m[i, 1], position = pos[i])
    }
  }
  
  # D: "05/01/2017" — ambiguous unless the first component > 12.
  pat_d <- "(\\d{1,2})[/.](\\d{1,2})[/.](\\d{4})"
  m <- str_match_all(s, pat_d)[[1]]
  if (nrow(m) > 0) {
    pos <- str_locate_all(s, pat_d)[[1]][, 1]
    for (i in seq_len(nrow(m))) {
      p1 <- as.integer(m[i, 2]); p2 <- as.integer(m[i, 3]); yy <- as.integer(m[i, 4])
      if (!is.na(p1) && p1 > 12) { conf <- "medium"; pat <- "numeric_dmy_forced" }
      else                       { conf <- "low";    pat <- "numeric_ambiguous"  }
      cands[[length(cands) + 1]] <- tibble(
        date = .safe_date(yy, p2, p1),
        confidence = conf, pattern = pat,
        matched = m[i, 1], position = pos[i])
    }
  }
  
  if (length(cands) == 0) return(.empty_cands())
  bind_rows(cands) |> filter(!is.na(date)) |> arrange(position)
}

# ── FUZZY FALLBACK ──────────────────────────────────────────────────────────
# Targets the three observed OCR failure modes:
#   (1) misspelled month -> edit-distance match against month names
#   (2) missing spaces   -> separators are zero-or-more, not one-or-more
#   (3) stray OCR junk   -> a short run of non-alphanumeric noise tolerated
.MONTH_TOKEN_RE <- "([A-Za-z0-9]{3,12})[^A-Za-z0-9]{0,3}(\\d{1,2})(?:st|nd|rd|th)?[^A-Za-z0-9]{0,4}(\\d{4})"

.fuzzy_month <- function(tok) {
  tok <- tolower(str_replace_all(tok, "[^a-z0-9]", ""))
  if (nchar(tok) < 3) return(NA_integer_)
  
  # Reverse common OCR digit-for-letter substitutions before matching.
  tok <- str_replace_all(tok, "0", "o")
  tok <- str_replace_all(tok, "1", "l")
  tok <- str_replace_all(tok, "5", "s")
  tok <- str_replace_all(tok, "8", "b")
  
  d_full <- as.integer(adist(tok, .MONTH_FULL, ignore.case = TRUE))
  d_abbr <- as.integer(adist(substr(tok, 1, 3), names(.MONTH_MAP), ignore.case = TRUE))
  
  # Threshold scales with name length. A flat threshold would be far too loose
  # for "may" — at distance 2 it would collide with many 3-letter words.
  thr_full <- ifelse(nchar(.MONTH_FULL) >= 5, 2L, 1L)
  ok_full  <- which(d_full <= thr_full)
  if (length(ok_full) > 0) return(ok_full[which.min(d_full[ok_full])])
  
  ok_abbr <- which(d_abbr <= 1L)
  if (length(ok_abbr) > 0) return(ok_abbr[which.min(d_abbr[ok_abbr])])
  
  NA_integer_
}

.find_date_fuzzy <- function(s) {
  m <- str_match_all(s, .MONTH_TOKEN_RE)[[1]]
  if (nrow(m) == 0) return(.empty_cands())
  pos <- str_locate_all(s, .MONTH_TOKEN_RE)[[1]][, 1]
  
  cands <- list()
  for (i in seq_len(nrow(m))) {
    mm <- .fuzzy_month(m[i, 2])
    if (is.na(mm)) next
    cands[[length(cands) + 1]] <- tibble(
      date = .safe_date(as.integer(m[i, 4]), mm, as.integer(m[i, 3])),
      confidence = "fuzzy", pattern = "fuzzy_month_day_year",
      matched = m[i, 1], position = pos[i])
  }
  if (length(cands) == 0) return(.empty_cands())
  bind_rows(cands) |> filter(!is.na(date)) |> arrange(position)
}

# ── v6: STAMPED-DOCUMENT DETECTION AND LABELLED-DATE PASS ───────────────────

#' Does this opening region carry the board-portal stamp signature?
#' Requires BOTH a print stamp and a confirmation sentence. Either alone is
#' ordinary and appears at hospitals whose dates extract correctly.
.is_stamped_doc <- function(s) {
  str_detect(s, regex(.STAMP_RE,   ignore_case = TRUE)) &&
    str_detect(s, regex(.CONFIRM_RE, ignore_case = TRUE))
}

#' Find the date the document LABELS as its own ("Date: Tuesday, January 25, 2022").
#'
#' No new date regex — reuses .find_date_candidates() and keeps only candidates
#' whose immediately preceding characters carry the "Date:" label. The extractor
#' and this pass therefore see identical candidates and cannot drift apart.
.find_labelled_date <- function(s) {
  cands <- .find_date_candidates(s)
  if (nrow(cands) == 0) return(.empty_cands())
  
  labelled <- cands |>
    mutate(
      pre = map_chr(position, function(p) {
        substr(s, max(1L, p - .LABEL_LOOKBACK), max(1L, p - 1L))
      }),
      is_labelled = str_detect(pre, regex(.DATE_LABEL_RE, ignore_case = TRUE))
    ) |>
    filter(is_labelled)
  
  if (nrow(labelled) == 0) return(.empty_cands())
  
  labelled |>
    mutate(pattern = "labelled_date", confidence = "high") |>
    select(date, confidence, pattern, matched, position)
}

.prep <- function(text, chars) {
  str_trim(str_replace_all(substr(text, 1, chars), "\\s+", " "))
}

#' Extract the meeting date from a single document's text.
#'
#' @param text           Full document text (raw; whitespace normalized here).
#' @param window_tight   Primary opening region. Default 300.
#' @param window_wide    Escalation region, used ONLY if tight finds nothing.
#' @param prefer_written Prefer written-month over numeric/ISO. Default TRUE.
#' @param fuzzy          Enable the fuzzy OCR pass. Default TRUE.
#' @param escalate       Enable the wide-window fallback. Default TRUE.
#' @param stamped_rule   Enable PASS 0 for stamped documents. Default TRUE.
#'                       FALSE reproduces v5 exactly.
extract_meeting_date <- function(text, window_tight = 300, window_wide = 600,
                                 prefer_written = TRUE, fuzzy = TRUE,
                                 escalate = TRUE, stamped_rule = TRUE) {
  none <- tibble(
    extracted_date       = as.Date(NA),
    date_confidence      = "none",
    date_pattern         = NA_character_,
    date_matched_string  = NA_character_,
    date_position        = NA_integer_,
    n_dates_in_opening   = 0L,
    n_written_in_opening = 0L,
    fuzzy_matched        = FALSE,
    wide_window          = FALSE,
    stamped_doc          = FALSE,   # v6: signature present
    labelled_date        = FALSE,   # v6: PASS 0 supplied the date
    window_used          = NA_integer_,
    fellback_to_numeric  = FALSE,
    no_date_detected     = TRUE
  )
  
  if (is.na(text) || !nzchar(text)) return(none)
  
  cands       <- .empty_cands()
  used_fuzzy  <- FALSE
  used_wide   <- FALSE
  used_label  <- FALSE
  win         <- window_tight
  
  s_tight <- .prep(text, window_tight)
  is_stamped <- stamped_rule && .is_stamped_doc(s_tight)
  
  # PASS 0 — labelled date. Stamped documents only. The document asserts its own
  # meeting date; take the one it labels. If this finds nothing, the document
  # falls through to the normal passes unchanged — detection cannot fall.
  if (is_stamped) {
    cands <- .find_labelled_date(s_tight)
    used_label <- nrow(cands) > 0
  }
  
  # PASS 1 — exact @ tight. The safe, validated path.
  if (nrow(cands) == 0) {
    cands <- .find_date_candidates(s_tight)
  }
  
  # PASS 2 — fuzzy @ tight. OCR damage recovery.
  if (nrow(cands) == 0 && fuzzy) {
    cands <- .find_date_fuzzy(s_tight)
    used_fuzzy <- nrow(cands) > 0
  }
  
  # PASS 3 — exact @ wide (600). Long-letterhead rescue (FAC 938, 936). FLAGGED.
  if (nrow(cands) == 0 && escalate && window_wide > window_tight) {
    cands <- .find_date_candidates(.prep(text, window_wide))
    if (nrow(cands) > 0) { used_wide <- TRUE; win <- window_wide }
  }
  
  # PASS 4 — fuzzy @ wide (600). Both problems at once. FLAGGED.
  if (nrow(cands) == 0 && escalate && fuzzy && window_wide > window_tight) {
    cands <- .find_date_fuzzy(.prep(text, window_wide))
    if (nrow(cands) > 0) {
      used_wide <- TRUE; used_fuzzy <- TRUE; win <- window_wide
    }
  }
  
  if (nrow(cands) == 0) {
    none$stamped_doc <- is_stamped
    return(none)
  }
  
  written <- cands |> filter(pattern %in% .WRITTEN_PATTERNS)
  
  if (prefer_written && nrow(written) > 0) {
    top <- written[1, ]; fellback <- FALSE
  } else {
    top <- cands[1, ]; fellback <- prefer_written && nrow(written) == 0
  }
  
  tibble(
    extracted_date       = top$date,
    date_confidence      = top$confidence,
    date_pattern         = top$pattern,
    date_matched_string  = top$matched,
    date_position        = as.integer(top$position),
    n_dates_in_opening   = nrow(cands),
    n_written_in_opening = nrow(written),
    fuzzy_matched        = used_fuzzy,
    wide_window          = used_wide,
    stamped_doc          = is_stamped,
    labelled_date        = used_label,
    window_used          = as.integer(win),
    fellback_to_numeric  = fellback,
    no_date_detected     = FALSE
  )
}

#' Vectorized wrapper. One row per element of `texts`, in order.
extract_meeting_dates <- function(texts, window_tight = 300, window_wide = 600,
                                  prefer_written = TRUE, fuzzy = TRUE,
                                  escalate = TRUE, stamped_rule = TRUE) {
  map_dfr(texts, function(t) {
    extract_meeting_date(t, window_tight = window_tight, window_wide = window_wide,
                         prefer_written = prefer_written, fuzzy = fuzzy,
                         escalate = escalate, stamped_rule = stamped_rule)
  })
}