# # minutes_geraldton_build_dropped_duplicate_row.R
# Purpose: Build a full audit-trail row for september-15-2020-bod-minutes.pdf
# — confirmed genuine minutes, but a duplicate scrape of the existing
# "2020-09-15_board_minutes.pdf" already in the corpus under a different
# filename. It was correctly excluded from geraldton_merge_candidates_final.csv
# (and therefore never entered geraldton_dated_candidates.rds), but per the
# Kingston precedent (22 dropped duplicates still carried in
# minutes_dedup_marked.rds with dedup_status/dedup_reason, never silently
# gone), this document needs its own documented row before the Geraldton
# merge — it just doesn't belong in minutes_dedup_final.rds.
#
# Runs the real OCR + date extraction (same as the rest of the corpus)
# rather than leaving date fields thin, so this row matches the same
# standard as the 90 merge candidates.
#
# Does NOT touch minutes_dedup_final.rds or minutes_dedup_marked.rds — this
# produces a standalone row to be folded in at the actual merge step.
#
# Run from: E:/HospitalIntelligenceR (project root)
# Input:    roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL/
#             september-15-2020-bod-minutes.pdf
#           roles/minutes/outputs/minutes_corpus_audit_geraldton_resolved.csv
#           roles/minutes/outputs/minutes_index_geraldton_addition.csv
#           roles/minutes/outputs/geraldton_dedup_resolution.csv
# Output:   roles/minutes/outputs/geraldton_dropped_duplicate_row.rds

rm(list = ls())

library(dplyr)
library(stringr)
library(pdftools)
library(tesseract)

source("core/logger.R")
source("core/date_extract.R")
init_logger(role = "minutes")

TARGET_FAC      <- "662"
TARGET_FILENAME <- "september-15-2020-bod-minutes.pdf"
TARGET_PATH     <- file.path(
  "roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL",
  TARGET_FILENAME
)

RESOLVED_FILE     <- "roles/minutes/outputs/minutes_corpus_audit_geraldton_resolved.csv"
ADDITION_FILE     <- "roles/minutes/outputs/minutes_index_geraldton_addition.csv"
DEDUP_RES_FILE    <- "roles/minutes/outputs/geraldton_dedup_resolution.csv"
OUTPUT_FILE       <- "roles/minutes/outputs/geraldton_dropped_duplicate_row.rds"

WINDOW_TIGHT <- 300
WINDOW_WIDE  <- 600

if (!file.exists(TARGET_PATH))   stop(sprintf("Not found: %s", TARGET_PATH))
if (!file.exists(RESOLVED_FILE)) stop(sprintf("Not found: %s", RESOLVED_FILE))
if (!file.exists(ADDITION_FILE)) stop(sprintf("Not found: %s", ADDITION_FILE))
if (!file.exists(DEDUP_RES_FILE)) stop(sprintf("Not found: %s", DEDUP_RES_FILE))

# ── 1. Classify-stage metadata (already confirmed: doc_class "minutes",
#       corpus_include TRUE) ────────────────────────────────────────────────
resolved <- read.csv(RESOLVED_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

classify_row <- resolved |> filter(fac == TARGET_FAC, filename == TARGET_FILENAME)
if (nrow(classify_row) != 1) {
  stop(sprintf("Expected exactly one classify row, found %d.", nrow(classify_row)))
}

# ── 2. Fetch metadata (source_url, download_date, file_size_kb) ───────────
addition <- read.csv(ADDITION_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

fetch_row <- addition |> filter(fac == TARGET_FAC, filename == TARGET_FILENAME)
if (nrow(fetch_row) != 1) {
  stop(sprintf("Expected exactly one addition-file row, found %d.", nrow(fetch_row)))
}

# ── 3. Dedup resolution details (already documented) ────────────────────────
dedup_res <- read.csv(DEDUP_RES_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

dedup_row <- dedup_res |> filter(fac == TARGET_FAC, dropped_filename == TARGET_FILENAME)
if (nrow(dedup_row) != 1) {
  stop(sprintf("Expected exactly one dedup resolution row, found %d.", nrow(dedup_row)))
}

# ── 4. OCR extraction (same pattern as minutes_geraldton_ocr_fix.R) ─────────
log_info("Running OCR on the dropped duplicate for its audit row...")
eng <- tesseract::tesseract("eng")
images <- pdftools::pdf_convert(TARGET_PATH, format = "png", dpi = 300, verbose = FALSE)
on.exit(unlink(images), add = TRUE)
pages <- unlist(lapply(images, function(img_path) tesseract::ocr(img_path, engine = eng)))
full_text <- paste(pages, collapse = "\n\n")
word_count <- str_count(str_squish(full_text), "\\S+")

log_info(sprintf("OCR complete — %d pages, %d words", length(pages), word_count))

# ── 5. Real meeting-date extraction ─────────────────────────────────────────
date_result <- extract_meeting_dates(full_text, window_tight = WINDOW_TIGHT, window_wide = WINDOW_WIDE)

# ── 6. Assemble the row ─────────────────────────────────────────────────────
row <- bind_cols(
  data.frame(
    fac           = TARGET_FAC,
    hospital_name = classify_row$hospital_name[1],
    filename      = TARGET_FILENAME,
    local_path    = TARGET_PATH,
    tier          = "minutes",   # per Skip's confirmed naming — this is a straightforward
    # minutes document, not worth a special tier label
    source_url    = fetch_row$source_url[1],
    download_date = fetch_row$download_date[1],
    file_size_kb  = fetch_row$file_size_kb[1],
    doc_class     = classify_row$doc_class[1],
    corpus_include = classify_row$corpus_include[1],
    full_text     = full_text,
    word_count    = word_count,
    stringsAsFactors = FALSE
  ),
  date_result
) |>
  mutate(
    filename_date = suppressWarnings(as.Date(str_extract(filename, "\\d{4}-\\d{2}-\\d{2}"))),
    meeting_date  = if (!no_date_detected) extracted_date else as.Date(NA),
    date_source   = case_when(
      !no_date_detected & labelled_date ~ "extracted_labelled",
      !no_date_detected                 ~ "extracted",
      TRUE                               ~ "none"
    ),
    dedup_eligible = !is.na(meeting_date),
    dedup_status   = "drop_duplicate",
    dedup_reason   = sprintf(
      "Duplicate scrape of retained record '%s' (same meeting, confirmed by direct text comparison, July 28, 2026 — see geraldton_dedup_resolution.csv for full detail). %s",
      dedup_row$retained_filename[1], dedup_row$reason[1]
    )
  )

saveRDS(row, OUTPUT_FILE)

# ── 7. Summary ────────────────────────────────────────────────────────────
cat(strrep("=", 72), "\n")
cat("  DROPPED-DUPLICATE AUDIT ROW BUILT\n")
cat(strrep("=", 72), "\n")
cat(sprintf("  filename       : %s\n", row$filename))
cat(sprintf("  meeting_date   : %s\n", as.character(row$meeting_date)))
cat(sprintf("  date_source    : %s\n", row$date_source))
cat(sprintf("  doc_class      : %s\n", row$doc_class))
cat(sprintf("  corpus_include : %s (classify-stage — unrelated to the drop decision)\n",
            row$corpus_include))
cat(sprintf("  dedup_status   : %s\n", row$dedup_status))
cat(sprintf("  retained record: %s\n", dedup_row$retained_filename[1]))
cat(sprintf("\n  Written to: %s\n", OUTPUT_FILE))
cat("\n  NEXT (not run by this script): this row is destined for\n")
cat("  minutes_dedup_marked.rds ONLY (full audit trail) — it must NOT be\n")
cat("  added to minutes_dedup_final.rds, since the retained record\n")
cat("  '2020-09-15_board_minutes.pdf' already covers this meeting there.\n")
cat(strrep("=", 72), "\n")

log_run_summary()
# Purpose: Build a full audit-trail row for september-15-2020-bod-minutes.pdf
# — confirmed genuine minutes, but a duplicate scrape of the existing
# "2020-09-15_board_minutes.pdf" already in the corpus under a different
# filename. It was correctly excluded from geraldton_merge_candidates_final.csv
# (and therefore never entered geraldton_dated_candidates.rds), but per the
# Kingston precedent (22 dropped duplicates still carried in
# minutes_dedup_marked.rds with dedup_status/dedup_reason, never silently
# gone), this document needs its own documented row before the Geraldton
# merge — it just doesn't belong in minutes_dedup_final.rds.
#
# Runs the real OCR + date extraction (same as the rest of the corpus)
# rather than leaving date fields thin, so this row matches the same
# standard as the 90 merge candidates.
#
# Does NOT touch minutes_dedup_final.rds or minutes_dedup_marked.rds — this
# produces a standalone row to be folded in at the actual merge step.
#
# Run from: E:/HospitalIntelligenceR (project root)
# Input:    roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL/
#             september-15-2020-bod-minutes.pdf
#           roles/minutes/outputs/minutes_corpus_audit_geraldton_resolved.csv
#           roles/minutes/outputs/minutes_index_geraldton_addition.csv
#           roles/minutes/outputs/geraldton_dedup_resolution.csv
# Output:   roles/minutes/outputs/geraldton_dropped_duplicate_row.rds

rm(list = ls())

library(dplyr)
library(stringr)
library(pdftools)
library(tesseract)

source("core/logger.R")
source("core/date_extract.R")
init_logger(role = "minutes")

TARGET_FAC      <- "662"
TARGET_FILENAME <- "september-15-2020-bod-minutes.pdf"
TARGET_PATH     <- file.path(
  "roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL",
  TARGET_FILENAME
)

RESOLVED_FILE     <- "roles/minutes/outputs/minutes_corpus_audit_geraldton_resolved.csv"
ADDITION_FILE     <- "roles/minutes/outputs/minutes_index_geraldton_addition.csv"
DEDUP_RES_FILE    <- "roles/minutes/outputs/geraldton_dedup_resolution.csv"
OUTPUT_FILE       <- "roles/minutes/outputs/geraldton_dropped_duplicate_row.rds"

WINDOW_TIGHT <- 300
WINDOW_WIDE  <- 600

if (!file.exists(TARGET_PATH))   stop(sprintf("Not found: %s", TARGET_PATH))
if (!file.exists(RESOLVED_FILE)) stop(sprintf("Not found: %s", RESOLVED_FILE))
if (!file.exists(ADDITION_FILE)) stop(sprintf("Not found: %s", ADDITION_FILE))
if (!file.exists(DEDUP_RES_FILE)) stop(sprintf("Not found: %s", DEDUP_RES_FILE))

# ── 1. Classify-stage metadata (already confirmed: doc_class "minutes",
#       corpus_include TRUE) ────────────────────────────────────────────────
resolved <- read.csv(RESOLVED_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

classify_row <- resolved |> filter(fac == TARGET_FAC, filename == TARGET_FILENAME)
if (nrow(classify_row) != 1) {
  stop(sprintf("Expected exactly one classify row, found %d.", nrow(classify_row)))
}

# ── 2. Fetch metadata (source_url, download_date, file_size_kb) ───────────
addition <- read.csv(ADDITION_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

fetch_row <- addition |> filter(fac == TARGET_FAC, filename == TARGET_FILENAME)
if (nrow(fetch_row) != 1) {
  stop(sprintf("Expected exactly one addition-file row, found %d.", nrow(fetch_row)))
}

# ── 3. Dedup resolution details (already documented) ────────────────────────
dedup_res <- read.csv(DEDUP_RES_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

dedup_row <- dedup_res |> filter(fac == TARGET_FAC, dropped_filename == TARGET_FILENAME)
if (nrow(dedup_row) != 1) {
  stop(sprintf("Expected exactly one dedup resolution row, found %d.", nrow(dedup_row)))
}

# ── 4. OCR extraction (same pattern as minutes_geraldton_ocr_fix.R) ─────────
log_info("Running OCR on the dropped duplicate for its audit row...")
eng <- tesseract::tesseract("eng")
images <- pdftools::pdf_convert(TARGET_PATH, format = "png", dpi = 300, verbose = FALSE)
on.exit(unlink(images), add = TRUE)
pages <- unlist(lapply(images, function(img_path) tesseract::ocr(img_path, engine = eng)))
full_text <- paste(pages, collapse = "\n\n")
word_count <- str_count(str_squish(full_text), "\\S+")

log_info(sprintf("OCR complete — %d pages, %d words", length(pages), word_count))

# ── 5. Real meeting-date extraction ─────────────────────────────────────────
date_result <- extract_meeting_dates(full_text, window_tight = WINDOW_TIGHT, window_wide = WINDOW_WIDE)

# ── 6. Assemble the row ─────────────────────────────────────────────────────
row <- bind_cols(
  data.frame(
    fac           = TARGET_FAC,
    hospital_name = classify_row$hospital_name[1],
    filename      = TARGET_FILENAME,
    local_path    = TARGET_PATH,
    tier          = "minutes",   # per Skip's confirmed naming — this is a straightforward
    # minutes document, not worth a special tier label
    source_url    = fetch_row$source_url[1],
    download_date = fetch_row$download_date[1],
    file_size_kb  = fetch_row$file_size_kb[1],
    doc_class     = classify_row$doc_class[1],
    corpus_include = classify_row$corpus_include[1],
    full_text     = full_text,
    word_count    = word_count,
    stringsAsFactors = FALSE
  ),
  date_result
) |>
  mutate(
    filename_date = suppressWarnings(as.Date(str_extract(filename, "\\d{4}-\\d{2}-\\d{2}"))),
    meeting_date  = if (!no_date_detected) extracted_date else as.Date(NA),
    date_source   = case_when(
      !no_date_detected & labelled_date ~ "extracted_labelled",
      !no_date_detected                 ~ "extracted",
      TRUE                               ~ "none"
    ),
    dedup_eligible = !is.na(meeting_date),
    dedup_status   = "drop_duplicate",
    dedup_reason   = sprintf(
      "Duplicate scrape of retained record '%s' (same meeting, confirmed by direct text comparison, July 28, 2026 — see geraldton_dedup_resolution.csv for full detail). %s",
      dedup_row$retained_filename[1], dedup_row$reason[1]
    )
  )

saveRDS(row, OUTPUT_FILE)

# ── 7. Summary ────────────────────────────────────────────────────────────
cat(strrep("=", 72), "\n")
cat("  DROPPED-DUPLICATE AUDIT ROW BUILT\n")
cat(strrep("=", 72), "\n")
cat(sprintf("  filename       : %s\n", row$filename))
cat(sprintf("  meeting_date   : %s\n", as.character(row$meeting_date)))
cat(sprintf("  date_source    : %s\n", row$date_source))
cat(sprintf("  doc_class      : %s\n", row$doc_class))
cat(sprintf("  corpus_include : %s (classify-stage — unrelated to the drop decision)\n",
            row$corpus_include))
cat(sprintf("  dedup_status   : %s\n", row$dedup_status))
cat(sprintf("  retained record: %s\n", dedup_row$retained_filename[1]))
cat(sprintf("\n  Written to: %s\n", OUTPUT_FILE))
cat("\n  NEXT (not run by this script): this row is destined for\n")
cat("  minutes_dedup_marked.rds ONLY (full audit trail) — it must NOT be\n")
cat("  added to minutes_dedup_final.rds, since the retained record\n")
cat("  '2020-09-15_board_minutes.pdf' already covers this meeting there.\n")
cat(strrep("=", 72), "\n")

log_run_summary()