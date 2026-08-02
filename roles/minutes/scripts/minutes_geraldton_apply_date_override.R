# minutes_geraldton_apply_date_override.R
# Purpose: Apply the manually-inserted analysis/data/minutes_date_overrides.csv
# row for agm-minutes--june-25-2019-.docx (FAC 662) to
# geraldton_dated_candidates.rds, correcting its meeting_date and re-checking
# that this resolves the collision found against
# agm-minutes--june-26-2018-.docx.
#
# Per Standing Date Extraction Design (MINUTES_STATE.md): overrides get
# date_source = "manual_corrected", with the override's reason carried into
# date_note (an audit column already present in minutes_dedup_final.rds's
# schema — added here so these rows match it before merge).
#
# Does NOT overwrite geraldton_dated_candidates.rds in place — writes a new
# file, original stays untouched (mark-don't-delete).
#
# Run from: E:/HospitalIntelligenceR (project root)
# Input:    roles/minutes/outputs/geraldton_dated_candidates.rds
#           analysis/data/minutes_date_overrides.csv
# Output:   roles/minutes/outputs/geraldton_dated_candidates_corrected.rds

rm(list = ls())

library(dplyr)

source("core/logger.R")
init_logger(role = "minutes")

CANDIDATES_FILE <- "roles/minutes/outputs/geraldton_dated_candidates.rds"
OVERRIDES_FILE  <- "analysis/data/minutes_date_overrides.csv"
OUTPUT_FILE     <- "roles/minutes/outputs/geraldton_dated_candidates_corrected.rds"

TARGET_FAC      <- "662"
TARGET_FILENAME <- "agm-minutes--june-25-2019-.docx"

if (!file.exists(CANDIDATES_FILE)) stop(sprintf("Not found: %s", CANDIDATES_FILE))
if (!file.exists(OVERRIDES_FILE))  stop(sprintf("Not found: %s", OVERRIDES_FILE))

candidates <- readRDS(CANDIDATES_FILE) |> mutate(fac = as.character(fac))
overrides  <- read.csv(OVERRIDES_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

# ── 1. Confirm the override row exists exactly once ─────────────────────────
override_row <- overrides |> filter(fac == TARGET_FAC, filename == TARGET_FILENAME)

if (nrow(override_row) != 1) {
  stop(sprintf(
    "Expected exactly one override row for fac=%s, filename='%s' in %s — found %d.",
    TARGET_FAC, TARGET_FILENAME, OVERRIDES_FILE, nrow(override_row)
  ))
}

corrected_date <- as.Date(override_row$corrected_date[1])
if (is.na(corrected_date)) {
  stop(sprintf(
    "corrected_date '%s' did not parse as a valid date — check the CSV wasn't touched by Excel (which silently rewrites ISO dates to locale format).",
    override_row$corrected_date[1]
  ))
}

# ── 2. Confirm the target row exists in the candidates exactly once ────────
target_idx <- which(candidates$fac == TARGET_FAC & candidates$filename == TARGET_FILENAME)
if (length(target_idx) != 1) {
  stop(sprintf(
    "Expected exactly one candidate row for fac=%s, filename='%s' — found %d.",
    TARGET_FAC, TARGET_FILENAME, length(target_idx)
  ))
}

before_date <- candidates$meeting_date[target_idx]
before_source <- candidates$date_source[target_idx]

# ── 3. Apply override ───────────────────────────────────────────────────────
if (!"date_note" %in% names(candidates)) {
  candidates$date_note <- NA_character_
}

candidates$meeting_date[target_idx]   <- corrected_date
candidates$date_source[target_idx]    <- "manual_corrected"
candidates$date_note[target_idx]      <- override_row$reason[1]
candidates$dedup_eligible[target_idx] <- !is.na(candidates$meeting_date[target_idx])

corrected <- candidates

saveRDS(corrected, OUTPUT_FILE)

# ── 4. Confirm the collision is resolved ────────────────────────────────────
collision_check <- corrected |>
  filter(!is.na(meeting_date)) |>
  count(meeting_date, name = "n_docs") |>
  filter(n_docs > 1)

# ── 5. Summary ────────────────────────────────────────────────────────────
cat(strrep("=", 72), "\n")
cat("  GERALDTON — DATE OVERRIDE APPLIED\n")
cat(strrep("=", 72), "\n")
cat(sprintf("  File               : %s\n", TARGET_FILENAME))
cat(sprintf("  Before: meeting_date = %s, date_source = %s\n",
            as.character(before_date), before_source))
cat(sprintf("  After : meeting_date = %s, date_source = manual_corrected\n",
            as.character(corrected_date)))
cat(sprintf("\n  Written to: %s\n", OUTPUT_FILE))

cat("\n  Remaining meeting_date collisions across all 90 candidates:\n")
if (nrow(collision_check) == 0) {
  cat("  None — the override resolved the only collision found.\n")
} else {
  cat(sprintf("  %d still present — needs further review:\n", nrow(collision_check)))
  print(as.data.frame(collision_check), row.names = FALSE)
}

cat(strrep("=", 72), "\n")
cat("  NEXT (not run by this script): with dates finalized and collision-free,\n")
cat("  the 90 candidates are ready for dedup_status assignment (\"keep\" across\n")
cat("  the board, given no remaining collisions) and building the actual rows\n")
cat("  for minutes_index.csv / minutes_dedup_final.rds / minutes_dedup_marked.rds.\n")
cat(strrep("=", 72), "\n")

log_run_summary()