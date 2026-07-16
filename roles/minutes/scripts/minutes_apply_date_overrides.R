# ==============================================================================
# minutes_apply_date_overrides.R
# ------------------------------------------------------------------------------
# Apply manual date corrections for SOURCE-MISDATED documents — cases where the
# document's own header carries the wrong date (a hospital error), so the
# extractor faithfully read a wrong date. These are NOT extraction failures and
# NOT undated docs; they are correctly-extracted WRONG dates that must be
# overridden from external evidence (filename, next-meeting date, sequence).
#
# Override source of truth: analysis/data/minutes_date_overrides.csv
#   columns: fac, filename, corrected_date (YYYY-MM-DD), reason
#   Tracked as a curated asset (like minutes_nodate_review.csv). One row per
#   correction. Add rows here as new source-misdated docs are found.
#
# Effect per matched row:
#   meeting_date   <- corrected_date
#   date_source    <- "manual_corrected"
#   date_note      <- reason  (audit trail)
#   dedup_eligible <- TRUE    (a corrected real date is dedup-eligible)
#
# Non-destructive: backs up the corpus before overwriting (outputs/ is
# gitignored). Reconciles every override against the corpus, reports before/
# after on each touched row, and re-checks the fac+corrected_date collision so a
# correction that moves a doc into a NEW collision is surfaced, not hidden.
#
# Currently corrects: FAC 940 / 2020-02-06_board_minutes.pdf
#   (header misdated 2019-12-05 -> corrected 2020-02-06). Confirmed no existing
#   2020-02-06 doc for FAC 940, so this creates no new collision.
# ==============================================================================

# ---- SECTION 0 — SETUP -------------------------------------------------------

rm(list = ls())

library(dplyr)
library(readr)

source("core/logger.R")
init_logger(role = "minutes")

PROJECT_ROOT  <- "E:/HospitalIntelligenceR"
OVERRIDE_CSV  <- file.path(PROJECT_ROOT, "analysis/data/minutes_date_overrides.csv")
CURRENT_PATH  <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_current_dated.rds")

stopifnot(file.exists(OVERRIDE_CSV), file.exists(CURRENT_PATH))


# ---- SECTION 1 — READ OVERRIDES (EXPLICIT TYPES) -----------------------------

overrides <- read_csv(
  OVERRIDE_CSV,
  col_types = cols(
    fac            = col_character(),
    filename       = col_character(),
    corrected_date = col_date(format = "%Y-%m-%d"),
    reason         = col_character()
  )
)

if (any(is.na(overrides$corrected_date))) {
  print(overrides |> filter(is.na(corrected_date)))
  stop("One or more corrected_date values failed to parse as YYYY-MM-DD.")
}
if (any(!grepl("^[0-9]+$", overrides$fac))) stop("Non-digit fac in override table.")
if (anyDuplicated(overrides |> select(fac, filename))) {
  stop("Duplicate fac+filename in override table — one correction per document.")
}

log_info(sprintf("Overrides loaded: %d row(s)", nrow(overrides)))
print(as.data.frame(overrides |> select(fac, filename, corrected_date)))


# ---- SECTION 2 — LOAD CORPUS, RECONCILE OVERRIDES ----------------------------

current <- readRDS(CURRENT_PATH) |> mutate(fac = as.character(fac))

req <- c("fac", "filename", "meeting_date", "date_source", "dedup_eligible")
miss <- setdiff(req, names(current))
if (length(miss) > 0) stop(sprintf("Corpus missing columns: %s", paste(miss, collapse = ", ")))
if (!"date_note" %in% names(current)) current$date_note <- NA_character_

# Every override MUST match exactly one corpus document.
match_counts <- overrides |>
  left_join(current |> count(fac, filename, name = "n_match"),
            by = c("fac", "filename")) |>
  mutate(n_match = coalesce(n_match, 0L))

bad_match <- match_counts |> filter(n_match != 1)
if (nrow(bad_match) > 0) {
  print(as.data.frame(bad_match |> select(fac, filename, corrected_date, n_match)))
  stop("Every override must match exactly one corpus doc. Fix the table or the key.")
}
log_info("Reconciliation PASS: each override matches exactly one corpus document.")


# ---- SECTION 3 — SHOW BEFORE STATE ------------------------------------------

before <- current |>
  inner_join(overrides |> select(fac, filename, corrected_date),
             by = c("fac", "filename")) |>
  select(fac, filename, meeting_date, date_source, dedup_eligible, corrected_date)

cat("\n══════ BEFORE ══════\n")
print(as.data.frame(before))


# ---- SECTION 4 — APPLY OVERRIDES --------------------------------------------

current_fixed <- current |>
  left_join(overrides, by = c("fac", "filename")) |>
  mutate(
    meeting_date   = if_else(!is.na(corrected_date), corrected_date,       meeting_date),
    date_note      = if_else(!is.na(corrected_date), reason,               date_note),
    date_source    = if_else(!is.na(corrected_date), "manual_corrected",   date_source),
    dedup_eligible = if_else(!is.na(corrected_date), TRUE,                 dedup_eligible)
  ) |>
  select(-corrected_date, -reason)

after <- current_fixed |>
  inner_join(overrides |> select(fac, filename), by = c("fac", "filename")) |>
  select(fac, filename, meeting_date, date_source, dedup_eligible, date_note)

cat("\n══════ AFTER ══════\n")
print(as.data.frame(after |> select(fac, filename, meeting_date, date_source, dedup_eligible)))

# Row count and targeted-change assertions.
stopifnot(nrow(current_fixed) == nrow(current))
n_corrected <- sum(current_fixed$date_source == "manual_corrected")
if (n_corrected < nrow(overrides)) {
  stop(sprintf("Expected >= %d manual_corrected rows, found %d.",
               nrow(overrides), n_corrected))
}


# ---- SECTION 5 — COLLISION RE-CHECK ON THE CORRECTED DATES -------------------
# A correction can move a doc OUT of a false collision and INTO a real one.
# Surface both so nothing is hidden.

for (i in seq_len(nrow(overrides))) {
  f <- overrides$fac[i]; d <- overrides$corrected_date[i]
  same_date <- current_fixed |>
    filter(fac == f, meeting_date == d, dedup_eligible)
  cat(sprintf("\nFAC %s @ %s after correction: %d document(s) on that date.\n",
              f, as.character(d), nrow(same_date)))
  if (nrow(same_date) > 1) {
    log_warning(sprintf("Correction moved FAC %s into a collision on %s (%d docs).",
                        f, as.character(d), nrow(same_date)))
    print(as.data.frame(same_date |> select(fac, filename, meeting_date, date_source)))
  } else {
    cat("  No new collision — corrected date is unique for this FAC.\n")
  }
}


# ---- SECTION 6 — BACKUP THEN WRITE ------------------------------------------

backup_path <- sub("\\.rds$",
                   sprintf("_backup_%s.rds", format(Sys.time(), "%Y%m%d_%H%M%S")),
                   CURRENT_PATH)
file.copy(CURRENT_PATH, backup_path, overwrite = FALSE)
log_info(sprintf("Backup written: %s", backup_path))

saveRDS(current_fixed, CURRENT_PATH)
log_info(sprintf("Corpus overwritten: %s (%d rows, %d corrected)",
                 CURRENT_PATH, nrow(current_fixed), n_corrected))

cat("\nDONE. Source-misdated documents corrected via the override table.\n")
cat("Re-run minutes_dedup_candidates.R to confirm the false collision is gone.\n")
