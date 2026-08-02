# minutes_geraldton_extract_and_date.R
# Purpose: For the 90 confirmed Geraldton merge candidates, extract full_text
# (extension-branched, same logic as minutes_classify.R) and run the real
# meeting-date extraction (core/date_extract.R, sourced directly — this is
# already a pure, sourceable function library, unlike minutes_classify.R's
# top-level script, so no duplication needed here).
#
# has_legacy = FALSE throughout: these are new current-side documents with no
# legacy_date to fall back on, exactly like the current corpus in
# minutes_date_finalize.R. A document with no extractable date gets
# meeting_date = NA, date_source = "none", dedup_eligible = FALSE — never a
# filename-date guess (per the standing "wrong date is worse than no date"
# rule).
#
# This script does NOT touch minutes_index.csv, minutes_dedup_final.rds, or
# minutes_dedup_marked.rds. It produces a standalone dated-candidates file.
# The next step (appending into the corpus) needs the exact current column
# schema of those files confirmed first — not guessed at — before it's safe
# to write.
#
# Run from: E:/HospitalIntelligenceR (project root)
# Input:    roles/minutes/outputs/geraldton_merge_candidates_final.csv
#           roles/minutes/outputs/minutes_index_geraldton_addition.csv
#           roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL/
# Output:   roles/minutes/outputs/geraldton_dated_candidates.rds

rm(list = ls())

library(dplyr)
library(stringr)
library(pdftools)
library(officer)

source("core/logger.R")
source("core/date_extract.R")   # extract_meeting_dates() — pure, sourceable
init_logger(role = "minutes")

EXTRACT_DIR      <- "roles/minutes/outputs/extracted"
CANDIDATES_FILE  <- "roles/minutes/outputs/geraldton_merge_candidates_final.csv"
ADDITION_FILE    <- "roles/minutes/outputs/minutes_index_geraldton_addition.csv"
OUTPUT_FILE      <- "roles/minutes/outputs/geraldton_dated_candidates.rds"

WINDOW_TIGHT <- 300
WINDOW_WIDE  <- 600

# ── 1. Load candidates + addition metadata ──────────────────────────────────
if (!file.exists(CANDIDATES_FILE)) stop(sprintf("Not found: %s", CANDIDATES_FILE))
if (!file.exists(ADDITION_FILE))   stop(sprintf("Not found: %s", ADDITION_FILE))

candidates <- read.csv(CANDIDATES_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

addition <- read.csv(ADDITION_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

# Bring in source_url / download_date / file_size_kb from the addition file.
merged_meta <- candidates |>
  left_join(
    addition |> select(fac, filename, source_url, download_date),
    by = c("fac", "filename")
  )

missing_meta <- sum(is.na(merged_meta$source_url))
if (missing_meta > 0) {
  stop(sprintf(
    "%d candidate row(s) have no matching source_url in %s — fac+filename join failed for at least one row. Hard-stopping rather than proceeding with incomplete metadata.",
    missing_meta, ADDITION_FILE
  ))
}

log_info(sprintf("Loaded %d candidates with metadata joined cleanly", nrow(merged_meta)))

# ── 2. Extension-branched text extraction (duplicated from minutes_classify.R —
#    same rationale as minutes_geraldton_ocr_fix.R: that script runs a full
#    rm(list=ls()) top-level loop and isn't built to be sourced for one
#    function) ─────────────────────────────────────────────────────────────
.assert_supported_ext <- function(ext, fac, fname) {
  if (!ext %in% c("pdf", "docx")) {
    stop(sprintf(
      "Unsupported file extension '%s' for FAC %s file '%s'. Only .pdf and .docx are handled.",
      ext, fac, fname
    ))
  }
}

extract_text_from_file <- function(local_path, fac, fname) {
  ext <- str_to_lower(tools::file_ext(fname))
  .assert_supported_ext(ext, fac, fname)
  
  if (ext == "pdf") {
    return(tryCatch(
      paste(pdftools::pdf_text(local_path), collapse = "\n\n"),
      error = function(e) {
        log_warning(sprintf("FAC %s: pdf_text() failed — %s | %s", fac, fname, conditionMessage(e)))
        ""
      }
    ))
  }
  
  tryCatch({
    doc <- officer::read_docx(local_path)
    body <- officer::docx_summary(doc)
    paste(body$text, collapse = "\n\n")
  }, error = function(e) {
    log_warning(sprintf("FAC %s: read_docx()/docx_summary() failed — %s | %s",
                        fac, fname, conditionMessage(e)))
    ""
  })
}

log_info("Extracting full_text for all candidates...")

merged_meta$full_text <- vapply(seq_len(nrow(merged_meta)), function(i) {
  row <- merged_meta[i, ]
  local_path <- file.path(EXTRACT_DIR, row$folder_name, row$filename)
  if (!file.exists(local_path)) {
    log_warning(sprintf("FAC %s: file not found at extraction time — %s", row$fac, row$filename))
    return(NA_character_)
  }
  extract_text_from_file(local_path, row$fac, row$filename)
}, character(1))

n_empty <- sum(is.na(merged_meta$full_text) | merged_meta$full_text == "")
if (n_empty > 0) {
  stop(sprintf(
    "%d candidate(s) produced empty/missing full_text on re-extraction — this contradicts the classify pass, which already confirmed these as corpus_include = TRUE. Hard-stopping for inspection rather than silently carrying blank text forward.",
    n_empty
  ))
}

log_info("full_text extraction complete for all candidates.")

# ── 3. Real meeting-date extraction (core/date_extract.R, v6) ──────────────
log_info("Running extract_meeting_dates()...")
date_results <- extract_meeting_dates(
  merged_meta$full_text,
  window_tight = WINDOW_TIGHT,
  window_wide  = WINDOW_WIDE
)

dated <- bind_cols(merged_meta, date_results) |>
  mutate(
    filename_date = suppressWarnings(as.Date(str_extract(filename, "\\d{4}-\\d{2}-\\d{2}")))
  )

# ── 4. Finalize meeting_date + date_source — has_legacy = FALSE ────────────
# Identical logic to finalize_dates() in minutes_date_finalize.R, has_legacy
# = FALSE branch (no legacy_date exists for these documents).
dated <- dated |>
  mutate(
    meeting_date = case_when(
      !no_date_detected ~ extracted_date,
      TRUE              ~ as.Date(NA)
    ),
    date_source = case_when(
      !no_date_detected & labelled_date ~ "extracted_labelled",
      !no_date_detected                 ~ "extracted",
      TRUE                               ~ "none"
    ),
    dedup_eligible = !is.na(meeting_date)
  )

# ── 5. Save ──────────────────────────────────────────────────────────────
saveRDS(dated, OUTPUT_FILE)

# ── 6. Summary ────────────────────────────────────────────────────────────
cat(strrep("=", 72), "\n")
cat("  GERALDTON — DATE EXTRACTION SUMMARY\n")
cat(strrep("=", 72), "\n")
cat(sprintf("  Documents processed  : %d\n", nrow(dated)))
cat("\n  date_source:\n")
print(as.data.frame(dated |> count(date_source, name = "n_docs") |> arrange(desc(n_docs))),
      row.names = FALSE)
cat(sprintf("\n  dedup_eligible: %d of %d\n", sum(dated$dedup_eligible), nrow(dated)))

if (any(dated$date_source == "none")) {
  cat("\n  NO DATE FOUND — these are excluded from dedup blocking, not guessed at:\n")
  print(as.data.frame(dated |> filter(date_source == "none") |> select(filename)),
        row.names = FALSE)
}

future_dates <- dated |> filter(!is.na(meeting_date), meeting_date > Sys.Date())
if (nrow(future_dates) > 0) {
  cat(sprintf("\n  \u26a0 %d document(s) dated in the FUTURE — likely a misread year. Inspect:\n",
              nrow(future_dates)))
  print(as.data.frame(future_dates |> select(filename, meeting_date)), row.names = FALSE)
}

if (nrow(dated |> filter(!is.na(meeting_date))) > 0) {
  cat("\n  meeting_date range: ",
      as.character(min(dated$meeting_date, na.rm = TRUE)), " to ",
      as.character(max(dated$meeting_date, na.rm = TRUE)), "\n", sep = "")
}

cat(sprintf("\n  Written to: %s\n", OUTPUT_FILE))
cat("\n  NEXT (not run by this script): confirm the exact column schema of\n")
cat("  minutes_dedup_final.rds / minutes_dedup_marked.rds / minutes_index.csv\n")
cat("  before building the append step — do not assume the schema.\n")
cat(strrep("=", 72), "\n")

log_run_summary()