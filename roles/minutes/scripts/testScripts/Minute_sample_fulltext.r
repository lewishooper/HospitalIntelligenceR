# minutes_sample_fulltext.R
# roles/minutes/scripts/minutes_sample_fulltext.R
#
# PURPOSE: draw a random sample of 20 documents from
# minutes_analytical_master.rds and export fac, MOHMasterName, meeting_date
# and full_text to roles/minutes/outputs/sample.csv for human review.
#
# NOTES
#   - Sample is drawn from ALL rows in the master (no corpus/exclusion filter).
#     To restrict, set FILTER_INCLUDED_ONLY <- TRUE (keeps exclusion_reason NA).
#   - Seed is fixed so the same 20 rows come back on re-run. Change SEED for a
#     fresh draw.
#   - CSV is a human-review export (house style). Do NOT open in Excel: it
#     reformats ISO dates, and it truncates any cell over 32,767 characters,
#     which long full_text values will hit. Open in R, a text editor, or
#     readr::read_csv().
#   - Two-phase DRY_RUN gate: run once with DRY_RUN <- TRUE, check the
#     diagnostic output, then set FALSE to write.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)

source("core/logger.R")
init_logger(role = "minutes")

# ── 0. Settings ───────────────────────────────────────────────────────────────
DRY_RUN              <- FALSE
SEED                 <- 20261203
N_SAMPLE             <- 20
FILTER_INCLUDED_ONLY <- FALSE

MASTER_IN  <- "roles/minutes/outputs/minutes_analytical_master.rds"
OUT_DIR    <- "roles/minutes/outputs"
SAMPLE_OUT <- file.path(OUT_DIR, "sample.csv")

stopifnot(file.exists(MASTER_IN), dir.exists(OUT_DIR))

# ── 1. Load and check ─────────────────────────────────────────────────────────
master <- readRDS(MASTER_IN)

required_cols <- c("fac", "MOHMasterName", "meeting_date", "full_text")
missing_cols  <- setdiff(required_cols, names(master))
if (length(missing_cols) > 0) {
  stop("\n\nMaster is missing required column(s): ",
       paste(missing_cols, collapse = ", "),
       "\nColumns present: ", paste(names(master), collapse = ", "), "\n",
       call. = FALSE)
}

# FAC is always character, zero-padded to 3 digits (copied from
# step0_batch_run.R's normalize_fac(), not re-derived)
normalize_fac <- function(x) {
  chr <- trimws(as.character(x))
  is_num <- grepl("^[0-9]+$", chr)
  chr[is_num] <- formatC(as.integer(chr[is_num]), width = 3, flag = "0")
  chr
}

pool <- master
if (FILTER_INCLUDED_ONLY) {
  stopifnot("exclusion_reason" %in% names(pool))
  pool <- pool |> filter(is.na(exclusion_reason))
}

cat(sprintf("Master rows:            %d\n", nrow(master)))
cat(sprintf("Sampling pool rows:     %d (FILTER_INCLUDED_ONLY = %s)\n",
            nrow(pool), FILTER_INCLUDED_ONLY))
cat(sprintf("Pool rows, NA full_text: %d\n", sum(is.na(pool$full_text))))
cat(sprintf("Pool rows, NA meeting_date: %d\n", sum(is.na(pool$meeting_date))))

stopifnot(nrow(pool) >= N_SAMPLE)

# ── 2. Sample ─────────────────────────────────────────────────────────────────
set.seed(SEED)
sample_df <- pool |>
  slice_sample(n = N_SAMPLE) |>
  transmute(
    fac           = normalize_fac(fac),
    MOHMasterName = as.character(MOHMasterName),
    meeting_date  = substr(as.character(meeting_date), 1, 10),  # ISO YYYY-MM-DD
    full_text     = as.character(full_text)
  ) |>
  arrange(fac, meeting_date)

stopifnot(
  nrow(sample_df) == N_SAMPLE,
  is.character(sample_df$fac),
  identical(names(sample_df), required_cols)
)

cat("\n══════ SAMPLE PREVIEW ══════\n\n")
print(as.data.frame(
  sample_df |> mutate(n_chars = nchar(full_text)) |> select(-full_text)
), row.names = FALSE)

n_over_excel <- sum(nchar(sample_df$full_text) > 32767, na.rm = TRUE)
if (n_over_excel > 0) {
  cat(sprintf("\nNOTE: %d full_text value(s) exceed Excel's 32,767-char cell limit.\n",
              n_over_excel))
}

# ── 3. Write ──────────────────────────────────────────────────────────────────
if (DRY_RUN) {
  cat("\nDRY_RUN = TRUE. Nothing written. Check the preview above, then set\n")
  cat("DRY_RUN <- FALSE and re-run to write:\n  ", SAMPLE_OUT, "\n", sep = "")
} else {
  write.csv(sample_df, SAMPLE_OUT, row.names = FALSE, fileEncoding = "UTF-8")
  log_info(sprintf("Wrote %d sampled rows -> %s", nrow(sample_df), SAMPLE_OUT))
  cat(sprintf("\nWritten: %s\n", SAMPLE_OUT))
}