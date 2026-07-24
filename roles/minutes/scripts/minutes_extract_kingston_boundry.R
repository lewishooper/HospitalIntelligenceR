# minutes_extract_kingston_boundary.R
# roles/minutes/scripts/minutes_extract_kingston_boundary.R
#
# PURPOSE: Trim Kingston's (FAC 978) 56 "MinutesOnly" documents to the real
# minutes body, discarding the agenda / consent-item "meeting book" front
# matter that minutes_extract_minutesonly.R's no-gate design did not expect.
#
# BACKGROUND (July 23-24 finding): Kingston's documents are full "Open Meeting
# Package" packages — agenda, consent items, embedded prior-meeting draft
# minutes, and reports — with the REAL minutes for THIS meeting beginning
# several pages in, at a distinctive header:
#
#   "BOARD OF DIRECTORS OPEN MEETING: MARCH 30, 2026
#    A regular meeting of the Kingston Health Sciences Centre Board of
#    Directors was held ... The following are the open minutes."
#
# Stage 1 (llama3.1:8b) correctly called these "MinutesOnly" in the sense
# that real minutes ARE present start-to-finish somewhere in the document —
# but minutes_extract_minutesonly.R's no-gate design assumed that meant no
# front matter to trim around, which is false for this hospital. 46/56
# documents carry 1+ page breaks before the real header. Confirmed harm:
# 2/56 date extractions failed outright (front matter had no day-level date
# within the 600-char window). An unknown number of the other 54 may also be
# silently wrong — that recheck comes AFTER this trim, not before, per the
# July 24 decision to fix the boundary problem first.
#
# DESIGN — SIGNATURE-GATED, NOT FAC-GATED, same principle as date_extract.R
# v6's FAC 888 stamped-doc gate: the trim only fires when the confirmation
# anchor is actually found, so it cannot silently misfire on a document that
# doesn't have this structure. Documents where the anchor can't be resolved
# are FLAGGED for manual review, never guessed at or silently left untrimmed.
#
# NON-DESTRUCTIVE: original full_text is retained in full. A new column,
# minutes_body_text, carries the trimmed version. Downstream date extraction
# and analysis for this hospital should point at minutes_body_text once this
# is confirmed correct — not at full_text.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
init_logger(role = "minutes")

INPUT_FILE  <- "roles/minutes/outputs/minutes_extract_minutesonly_TEST.rds"
OUTPUT_FILE <- "roles/minutes/outputs/minutes_kingston_boundary_trimmed.rds"

LOOKBACK_CHARS <- 600L   # how far before the confirmation phrase to search for the header line

stopifnot(file.exists(INPUT_FILE))

# ═══════════════════════════════════════════════════════════════════════════
# SIGNATURE PATTERNS
# ═══════════════════════════════════════════════════════════════════════════

# CONFIRM — proven anchor: found in 53/56 documents in the July 23-24
# diagnostic (str_locate on raw full_text, no normalization needed — it
# survived OCR intact in the vast majority of documents).
CONFIRM_RE <- regex("the\\s+following\\s+are\\s+the\\s+(open|closed)\\s+minutes",
                    ignore_case = TRUE)

# HEADER — the meeting-label line with its date, e.g.
# "BOARD OF DIRECTORS OPEN MEETING: MARCH 30, 2026". Requires a colon before
# the date specifically to AVOID matching the front matter's phrasing
# ("KHSC Board of Directors - Open Meeting Package - March 2026"), which uses
# a hyphen and the word "Package" instead of a colon and no "Package".
HEADER_RE <- regex(
  paste0(
    "board\\s+of\\s+directors\\s+(open|closed|regular|special|annual)?\\s*meeting\\s*:\\s*",
    "([a-z]+\\.?\\s+\\d{1,2}\\s*,?\\s*\\d{4}|\\d{1,2}[/-]\\d{1,2}[/-]\\d{2,4})"
  ),
  ignore_case = TRUE
)

# PAGE BREAK MARKER — inserted between OCR'd pages by
# minutes_extract_minutesonly.R ("\n\n--- PAGE BREAK ---\n\n"). A deterministic
# structural fact, independent of OCR wording — more reliable than trusting an
# anchor's exact character offset.
PAGE_BREAK_RE <- fixed("--- PAGE BREAK ---")

# How far an anchor may sit from its page's start before we stop trusting that
# it's genuinely a page-opening header and flag it for a manual look instead.
ANCHOR_PAGEBREAK_DISTANCE_THRESHOLD <- 600L

#' Snap a character position back to the start of its containing page.
#' Returns the page-start position (1 if the anchor is on the first page)
#' and the distance from that page start to the anchor itself.
snap_to_page_start <- function(text, anchor_pos) {
  marker_ends <- str_locate_all(text, PAGE_BREAK_RE)[[1]][, 2]
  preceding <- marker_ends[marker_ends < anchor_pos]
  page_start <- if (length(preceding) == 0) 1L else as.integer(max(preceding) + 1L)
  list(page_start = page_start, distance = as.integer(anchor_pos - page_start))
}

# SENTENCE — the confirmation sentence itself, used as a fallback anchor when
#
# THREE STRUCTURAL VARIANTS CONFIRMED IN THE CORPUS (July 24 finding):
#   Regular meeting, newer (2025-26): "A regular meeting of the Kingston
#     Health Sciences Centre Board of Directors was held..."
#   Regular meeting, COVID-era (2020-21): "A regular meeting of the Board of
#     Directors of the Kingston Health Sciences Centre was held..."
#   AGM: "The Annual General Meeting of the Members of the Corporation of the
#     Kingston Health Sciences Centre was held..."
#   Special Members' Meeting: "A special meeting of the Members of the
#     Corporation of the Kingston Health Sciences Centre was held..."
# All four are legitimate, distinct KHSC meeting types — not formatting noise.
SENTENCE_RE <- regex(
  paste0(
    "(a|the)\\s+(annual\\s+general|regular|special|annual)?\\s*meeting\\s+of\\s+the\\s+",
    "(board\\s+of\\s+directors\\s+of\\s+the\\s+kingston\\s+health\\s+sciences\\s+centre|",
    "kingston\\s+health\\s+sciences\\s+centre\\s+board\\s+of\\s+directors|",
    "members\\s+of\\s+the\\s+corporation\\s+of\\s+the\\s+kingston\\s+health\\s+sciences\\s+centre)",
    "\\s+was\\s+held"
  ),
  ignore_case = TRUE
)

# ═══════════════════════════════════════════════════════════════════════════
# BOUNDARY DETECTION — one document at a time, first hit wins
# ═══════════════════════════════════════════════════════════════════════════

find_boundary <- function(text) {
  if (is.na(text) || !nzchar(text)) {
    return(list(position = NA_integer_, source = "empty_text",
                anchor_position = NA_integer_, pagebreak_distance = NA_integer_))
  }
  
  confirm_pos <- str_locate(text, CONFIRM_RE)[1, 1]
  if (is.na(confirm_pos)) {
    return(list(position = NA_integer_, source = "confirm_not_found",
                anchor_position = NA_integer_, pagebreak_distance = NA_integer_))
  }
  
  lookback_start <- max(1L, confirm_pos - LOOKBACK_CHARS)
  window <- substr(text, lookback_start, confirm_pos)
  
  anchor_pos <- NA_integer_
  source_tag <- NA_character_
  
  header_matches <- str_locate_all(window, HEADER_RE)[[1]]
  if (nrow(header_matches) > 0) {
    # Take the LAST header match before the confirm phrase — closest to it.
    anchor_pos <- as.integer(lookback_start + header_matches[nrow(header_matches), 1] - 1L)
    source_tag <- "header_and_confirm"
  } else {
    sentence_matches <- str_locate_all(window, SENTENCE_RE)[[1]]
    if (nrow(sentence_matches) > 0) {
      anchor_pos <- as.integer(lookback_start + sentence_matches[nrow(sentence_matches), 1] - 1L)
      source_tag <- "sentence_and_confirm"
    }
  }
  
  if (is.na(anchor_pos)) {
    # Confirm phrase found, but neither anchor precedes it within the lookback
    # window. Do NOT guess further back — flag for manual review.
    return(list(position = NA_integer_, source = "confirm_only_no_header",
                anchor_position = NA_integer_, pagebreak_distance = NA_integer_))
  }
  
  # Snap to the start of the anchor's page rather than trusting the exact
  # character offset — the page break is a deterministic structural fact,
  # the regex offset is not.
  snapped <- snap_to_page_start(text, anchor_pos)
  list(position = snapped$page_start, source = source_tag,
       anchor_position = anchor_pos, pagebreak_distance = snapped$distance)
}

# ═══════════════════════════════════════════════════════════════════════════
# LOAD + APPLY
# ═══════════════════════════════════════════════════════════════════════════

kingston <- readRDS(INPUT_FILE) |>
  mutate(fac = as.character(fac)) |>
  filter(corpus_include == TRUE)

log_info(sprintf("Kingston minutes documents loaded: %d", nrow(kingston)))

boundaries <- lapply(kingston$full_text, find_boundary)

kingston_trimmed <- kingston |>
  mutate(
    boundary_position   = vapply(boundaries, function(b) b$position, integer(1)),
    boundary_source     = vapply(boundaries, function(b) b$source, character(1)),
    anchor_position     = vapply(boundaries, function(b) b$anchor_position, integer(1)),
    pagebreak_distance  = vapply(boundaries, function(b) b$pagebreak_distance, integer(1)),
    pagebreaks_trimmed = ifelse(
      is.na(boundary_position), NA_integer_,
      str_count(substr(full_text, 1, boundary_position), "--- PAGE BREAK ---")
    ),
    minutes_body_text = ifelse(
      boundary_source %in% c("header_and_confirm", "sentence_and_confirm"),
      str_trim(substr(full_text, boundary_position, nchar(full_text))),
      NA_character_   # not trimmed — see boundary_source, needs manual review
    ),
    needs_boundary_review = boundary_source %in%
      c("confirm_not_found", "confirm_only_no_header", "empty_text"),
    # Anchor matched and snapped to a page start, but sits unusually far into
    # that page — worth a manual look rather than trusting the snap blindly.
    anchor_far_from_pagebreak = !is.na(pagebreak_distance) &
      pagebreak_distance > ANCHOR_PAGEBREAK_DISTANCE_THRESHOLD
  )

# ═══════════════════════════════════════════════════════════════════════════
# REPORT
# ═══════════════════════════════════════════════════════════════════════════

cat(sprintf("\n══════ KINGSTON BOUNDARY DETECTION — %d documents ══════\n\n",
            nrow(kingston_trimmed)))

cat("boundary_source:\n")
print(as.data.frame(
  kingston_trimmed |> count(boundary_source, name = "n_docs") |>
    mutate(pct = round(100 * n_docs / nrow(kingston_trimmed), 1)) |>
    arrange(desc(n_docs))
), row.names = FALSE)

cat("\npage breaks trimmed off (front-matter depth, among successfully trimmed docs):\n")
print(as.data.frame(
  kingston_trimmed |> filter(!is.na(pagebreaks_trimmed)) |> count(pagebreaks_trimmed)
), row.names = FALSE)

cat("\nanchor distance from its page's start (should be small — anchor near top of page):\n")
print(summary(kingston_trimmed$pagebreak_distance[!is.na(kingston_trimmed$pagebreak_distance)]))

if (any(kingston_trimmed$anchor_far_from_pagebreak, na.rm = TRUE)) {
  cat(sprintf("\n⚠ %d document(s) where the anchor sits >%d chars into its page — inspect:\n",
              sum(kingston_trimmed$anchor_far_from_pagebreak, na.rm = TRUE),
              ANCHOR_PAGEBREAK_DISTANCE_THRESHOLD))
  print(as.data.frame(
    kingston_trimmed |> filter(anchor_far_from_pagebreak) |>
      select(filename, boundary_source, pagebreak_distance)
  ), row.names = FALSE)
}

cat(sprintf("\nneeds_boundary_review: %d / %d\n",
            sum(kingston_trimmed$needs_boundary_review), nrow(kingston_trimmed)))

if (any(kingston_trimmed$needs_boundary_review)) {
  cat("\nDocuments needing manual boundary review:\n")
  print(as.data.frame(
    kingston_trimmed |> filter(needs_boundary_review) |> select(filename, boundary_source)
  ), row.names = FALSE)
}

# Sanity: how much did trimming actually remove? A near-zero reduction would
# suggest the boundary landed too early (little front matter actually cut).
trimmed_ok <- kingston_trimmed |> filter(!is.na(minutes_body_text))
if (nrow(trimmed_ok) > 0) {
  cat("\nCharacters removed by trimming (front matter length):\n")
  print(summary(nchar(trimmed_ok$full_text) - nchar(trimmed_ok$minutes_body_text)))
}

# ═══════════════════════════════════════════════════════════════════════════
# SAVE
# ═══════════════════════════════════════════════════════════════════════════

saveRDS(kingston_trimmed, OUTPUT_FILE)
log_info(sprintf("Kingston boundary-trimmed: %d documents -> %s", nrow(kingston_trimmed), OUTPUT_FILE))

cat("\n══════ NEXT ══════\n")
cat("1. Spot-check several header_and_confirm / sentence_and_confirm trims against\n")
cat("   the real PDFs — confirm the boundary lands at the real page-3 header, as\n")
cat("   you found manually for 2026-03-30 and 2025-10-27.\n")
cat("2. Manually resolve any needs_boundary_review documents (likely a wording\n")
cat("   variant — e.g. a special meeting or AGM header) before proceeding.\n")
cat("3. Once satisfied, re-run date extraction against minutes_body_text (not\n")
cat("   full_text) for this hospital — coming back to that next.\n")
