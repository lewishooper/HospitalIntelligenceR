# minutes_export_nodate_review.R
# roles/minutes/scripts/minutes_export_nodate_review.R
#
# PURPOSE: export the 83 current-corpus documents with no extractable internal
# date to a CSV for manual dating in Excel.
#
# WHY MANUAL. The 83 are not one problem, they are four, and none of them is
# worth automating:
#   - missing year in the text (FAC 936 London)
#   - typos in the source document ("2020@March17")
#   - OCR damage: superscript "th" read as a double-quote, breaking the date
#   - text extraction dropped the opening table row entirely (FAC 655/663 Huron)
# Half a day of human reading beats a week of regex chasing four different
# failure modes across 83 documents.
#
# CSV IS CORRECT HERE. The project standard is .rds for analytical data; CSV is
# reserved for human-review exports and collaborator sharing. This is exactly
# that case. The dates come BACK as .rds via the ingestion script.
#
# HOW TO USE:
#   1. Run this. It writes minutes_nodate_review.csv.
#   2. Open in Excel. Fill in manual_date and date_note. LEAVE THE KEY COLUMNS
#      ALONE — fac + filename is how the dates are joined back.
#   3. manual_date format: YYYY-MM-DD. Leave BLANK if genuinely undateable —
#      blank means NA, and NA is an acceptable answer.
#   4. Save as CSV (not .xlsx).
#   5. Tomorrow: the ingestion script joins on fac + filename and sets
#      date_source = "manual".
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)
library(stringr)
library(readr)

source("core/logger.R")
init_logger(role = "minutes")

NODATE_FILE  <- "roles/minutes/outputs/current_date_not_found.rds"
OUTPUT_CSV   <- "roles/minutes/outputs/minutes_nodate_review.csv"

PROJECT_ROOT <- "E:/HospitalIntelligenceR"

stopifnot(file.exists(NODATE_FILE))
nd <- readRDS(NODATE_FILE) |> mutate(fac = as.character(fac))
log_info(sprintf("No-date documents loaded: %d", nrow(nd)))

# Absolute path, so the file opens from the spreadsheet without hunting for it.
# Handles either an already-absolute local_path or one relative to the root.
abs_path <- function(p) {
  p <- str_replace_all(p, "\\\\", "/")
  ifelse(str_detect(p, "^[A-Za-z]:/"), p, file.path(PROJECT_ROOT, p))
}

review <- nd |>
  mutate(
    file_path     = abs_path(local_path),
    filename_date = as.character(filename_date),   # HINT ONLY — not authoritative
    manual_date   = "",                            # YYYY-MM-DD, or blank for NA
    date_note     = ""                             # why: typo / OCR / missing / none
  ) |>
  select(
    fac, hospital_name, filename, file_path,
    manual_date,        # <- you fill this
    date_note,          # <- and this
    filename_date,      # hint. Date-filed or date-approved. Do NOT trust blindly.
    tier,
    opening_600         # the extracted text, so most cases resolve without the PDF
  ) |>
  arrange(fac, filename)

write_excel_csv(review, OUTPUT_CSV)   # write_excel_csv: UTF-8 BOM, so Excel reads
# accented hospital names correctly

log_info(sprintf("Review CSV written: %d rows -> %s", nrow(review), OUTPUT_CSV))

cat(sprintf("\n══════ NO-DATE REVIEW EXPORT ══════\n\n"))
cat(sprintf("%d documents -> %s\n\n", nrow(review), OUTPUT_CSV))

print(as.data.frame(
  review |> count(fac, hospital_name, name = "n_docs") |> arrange(desc(n_docs))
), row.names = FALSE)

cat("\nFill in:\n")
cat("  manual_date  YYYY-MM-DD, or leave BLANK for genuinely undateable\n")
cat("  date_note    typo | ocr | missing_year | not_extracted | none | file_date\n")
cat("\nDo NOT edit fac or filename — they are the join key back into the corpus.\n")
cat("Save as CSV. Ingestion tomorrow sets date_source = \"manual\".\n\n")