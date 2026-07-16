# ==============================================================================
# minutes_ingest_manual_dates.R
# ------------------------------------------------------------------------------
# Ingest the 83 manually-reviewed dates into the current corpus.
#
# Contract:
#   - Join key is fac + filename (no doc_id in COMMON_COLS).
#   - Non-blank manual_date -> meeting_date set, date_source = "manual",
#     dedup_eligible = TRUE.
#   - Blank manual_date -> left untouched: meeting_date = NA,
#     date_source = "none", dedup_eligible = FALSE.
#   - The filename date is NEVER promoted. Only the human-entered manual_date
#     is used. Huron rows where manual_date coincides with the filename ISO are
#     human-verified table reads, not filename promotion.
#
# Hard reconciliation before any write:
#   - The CSV fac+filename set must EQUAL the corpus date_source == "none" set,
#     both directions. Any mismatch stops the run.
#   - Parsed non-blank count must equal (n_rows - n_blank).
#
# Post-ingest targets (asserted):
#   - row count unchanged (2,064)
#   - date_source "none": 83 -> 2
#   - date_source "manual": 0 -> 81
#   - dedup_eligible TRUE: 2,062 / 2,064
#
# Writes a timestamped backup of the corpus before overwriting (outputs/ is
# gitignored — no Git safety net).
# ==============================================================================

# ---- SECTION 0 — SETUP -------------------------------------------------------

library(dplyr)
library(readr)
library(lubridate)

source("core/logger.R")
init_logger(role = "minutes")

PROJECT_ROOT <- "E:/HospitalIntelligenceR"

# CONFIRM these two paths before running.
# CSV now lives in analysis/data/ (tracked as a curated asset, not a role output).
csv_path    <- file.path(PROJECT_ROOT, "analysis/data/minutes_nodate_review.csv")
corpus_path <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_current_dated.rds")

stopifnot(file.exists(csv_path), file.exists(corpus_path))
log_info(sprintf("CSV:    %s", csv_path))
log_info(sprintf("Corpus: %s", corpus_path))


# ---- SECTION 1 — READ THE CSV (EXPLICIT TYPES, NO INFERENCE) ------------------

# Every column typed explicitly. FAC is character. manual_date stays character
# and is parsed with an explicit month-day-year order in Section 2.
review <- read_csv(
  csv_path,
  col_types = cols(
    fac           = col_character(),
    hospital_name = col_character(),
    filename      = col_character(),
    file_path     = col_character(),
    manual_date   = col_character(),
    date_note     = col_character(),
    filename_date = col_character(),
    tier          = col_character(),
    opening_600   = col_character()
  )
)

n_rows  <- nrow(review)
n_blank <- sum(is.na(review$manual_date) | trimws(review$manual_date) == "")
log_info(sprintf("CSV rows: %d | blank manual_date: %d | dated: %d",
                 n_rows, n_blank, n_rows - n_blank))

# Sanity: FAC must be digit-only strings (character-safe, no leading-zero loss).
bad_fac <- unique(review$fac[!grepl("^[0-9]+$", review$fac)])
if (length(bad_fac) > 0) {
  stop(sprintf("Non-digit FAC values in CSV: %s", paste(bad_fac, collapse = ", ")))
}

# INSPECT before continuing: expect 83 rows, 2 blank (FAC 889, 928).
print(review |> count(is.na(manual_date) | trimws(manual_date) == ""))


# ---- SECTION 2 — PARSE DATES (EXPLICIT M/D/Y) --------------------------------

# lubridate::mdy() is robust to single-digit month/day on Windows, unlike a
# bare "%m/%d/%Y" strptime. Any non-blank value that fails to parse is a stop.
review <- review |>
  mutate(
    manual_date_raw    = manual_date,
    manual_date_parsed = suppressWarnings(mdy(manual_date))
  )

parse_failures <- review |>
  filter(!is.na(manual_date_raw) & trimws(manual_date_raw) != "" &
           is.na(manual_date_parsed))

if (nrow(parse_failures) > 0) {
  print(parse_failures |> select(fac, filename, manual_date_raw))
  stop(sprintf("%d non-blank manual_date values failed to parse.",
               nrow(parse_failures)))
}

n_parsed <- sum(!is.na(review$manual_date_parsed))
if (n_parsed != (n_rows - n_blank)) {
  stop(sprintf("Parsed count %d != expected %d.", n_parsed, n_rows - n_blank))
}

# Range guard: no date may exceed the corpus max meeting date.
CORPUS_MAX <- as.Date("2026-06-04")
future <- review |> filter(!is.na(manual_date_parsed) & manual_date_parsed > CORPUS_MAX)
if (nrow(future) > 0) {
  print(future |> select(fac, filename, manual_date_parsed))
  stop("Manual dates beyond the corpus maximum (2026-06-04).")
}

log_info(sprintf("Parsed %d dates | range %s -> %s",
                 n_parsed,
                 as.character(min(review$manual_date_parsed, na.rm = TRUE)),
                 as.character(max(review$manual_date_parsed, na.rm = TRUE))))


# ---- SECTION 3 — LOAD CORPUS, VERIFY SCHEMA ----------------------------------

corpus <- readRDS(corpus_path)
log_info(sprintf("Corpus loaded: %d rows", nrow(corpus)))

required_cols <- c("fac", "filename", "meeting_date", "date_source", "dedup_eligible")
missing_cols  <- setdiff(required_cols, names(corpus))
if (length(missing_cols) > 0) {
  stop(sprintf("Corpus missing required columns: %s",
               paste(missing_cols, collapse = ", ")))
}

# FAC must be character in the corpus too — no silent numeric coercion on join.
if (!is.character(corpus$fac)) {
  stop("corpus$fac is not character. Fix upstream in staging, not here.")
}

CORPUS_N <- nrow(corpus)


# ---- SECTION 4 — HARD RECONCILIATION (STOP ON ANY MISMATCH) ------------------

# The set the CSV claims to cover vs. the set that is actually undated.
csv_keys  <- review |> transmute(fac, filename)
none_keys <- corpus |> filter(date_source == "none") |> transmute(fac, filename)

log_info(sprintf("CSV keys: %d | corpus date_source=='none': %d",
                 nrow(csv_keys), nrow(none_keys)))

in_csv_not_corpus <- anti_join(csv_keys,  none_keys, by = c("fac", "filename"))
in_corpus_not_csv <- anti_join(none_keys, csv_keys,  by = c("fac", "filename"))

if (nrow(in_csv_not_corpus) > 0) {
  print(in_csv_not_corpus)
  stop(sprintf("%d CSV rows have no matching undated corpus doc (fac+filename). ",
               nrow(in_csv_not_corpus)))
}
if (nrow(in_corpus_not_csv) > 0) {
  print(in_corpus_not_csv)
  stop(sprintf("%d undated corpus docs are absent from the CSV. ",
               nrow(in_corpus_not_csv)))
}

log_info("Reconciliation PASS: CSV set == corpus undated set, both directions.")


# ---- SECTION 5 — APPLY UPDATES (IN MEMORY, VERIFY BEFORE WRITE) ---------------

updates <- review |>
  filter(!is.na(manual_date_parsed)) |>
  transmute(fac, filename, manual_date_parsed)

before <- corpus |> count(date_source, name = "n")

corpus_updated <- corpus |>
  left_join(updates, by = c("fac", "filename")) |>
  mutate(
    meeting_date   = if_else(!is.na(manual_date_parsed), manual_date_parsed, meeting_date),
    date_source    = if_else(!is.na(manual_date_parsed), "manual",          date_source),
    dedup_eligible = if_else(!is.na(manual_date_parsed), TRUE,              dedup_eligible)
  ) |>
  select(-manual_date_parsed)

after <- corpus_updated |> count(date_source, name = "n")

cat("\n--- date_source BEFORE ---\n"); print(before)
cat("\n--- date_source AFTER  ---\n"); print(after)
cat("\n--- dedup_eligible AFTER ---\n"); print(corpus_updated |> count(dedup_eligible, name = "n"))

# Assertions against the locked targets.
n_after_manual <- corpus_updated |> filter(date_source == "manual") |> nrow()
n_after_none   <- corpus_updated |> filter(date_source == "none")   |> nrow()

stopifnot(
  nrow(corpus_updated) == CORPUS_N,          # row count unchanged
  n_after_manual == n_parsed,                # 81 manual
  n_after_none   == n_blank,                 # 2 remain none
  # every manual row now has a non-NA meeting_date and is dedup-eligible
  all(!is.na(corpus_updated$meeting_date[corpus_updated$date_source == "manual"])),
  all(corpus_updated$dedup_eligible[corpus_updated$date_source == "manual"])
)

log_info(sprintf("Update verified: manual %d, none %d, rows %d (unchanged).",
                 n_after_manual, n_after_none, nrow(corpus_updated)))


# ---- SECTION 6 — BACKUP THEN WRITE (RUN ONLY AFTER SECTIONS 1-5 PASS) ---------

backup_path <- sub("\\.rds$",
                   sprintf("_backup_%s.rds", format(Sys.time(), "%Y%m%d_%H%M%S")),
                   corpus_path)
file.copy(corpus_path, backup_path, overwrite = FALSE)
log_info(sprintf("Backup written: %s", backup_path))

saveRDS(corpus_updated, corpus_path)
log_info(sprintf("Corpus overwritten: %s (%d rows)", corpus_path, nrow(corpus_updated)))

cat("\nDONE. 83 undated -> 81 manual + 2 none. Next: re-run the 995->981 collision check on meeting_date.\n")
