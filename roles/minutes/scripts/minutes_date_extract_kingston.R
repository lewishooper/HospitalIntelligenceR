# minutes_date_extract_kingston.R
# roles/minutes/scripts/minutes_date_extract_kingston.R
#
# PURPOSE: Run internal meeting-date extraction on Kingston's (FAC 978) 56
# confirmed minutes documents, ahead of merging them into the corpus (see
# PROJECT_STATE.md, Next Session item 2).
#
# THIS IS A ONE-OFF SCOPED RUN, NOT A GENERAL-PURPOSE SCRIPT. Kingston is
# currently the only hospital whose MinutesOnly documents have been through
# minutes_extract_minutesonly.R (run in TEST_FAC = "978" mode) — the full
# ~1,879-document MinutesOnly batch hasn't run yet, so there is no general
# "current corpus" date-extraction pass to reuse here.
#
# WHY NOT minutes_date_finalize.R: that script's CURRENT_IN points at
# minutes_merged_corpus.rds, which Kingston isn't in yet (date extraction
# happens BEFORE the merge in this sequence, not after). Once the merge is
# done, Kingston's dates travel with it — no dates get re-extracted or
# recomputed downstream.
#
# DATE LOGIC — identical to minutes_date_finalize.R's CURRENT-corpus branch:
#   1. extracted_date — from the document's own text via core/date_extract.R
#      (v6: labelled-date PASS 0, exact/fuzzy, tight/wide window escalation).
#   2. NOTHING. These are current-corpus documents with no legacy_date to
#      fall back on. date_source = "none", excluded from dedup_eligible.
#   filename_date is extracted for AUDIT ONLY and never promoted into
#   meeting_date — per date_extract.R's standing design decision (a wrong
#   date is worse than no date; it blocks against the wrong meeting silently).
#
# EXPECTED OVERLAP: legacy FAC 978 already has 23 documents in the corpus
# (2019-01-28 to 2022-01-31). Kingston's new documents span 2019-01-28 to
# 2026-03-30. The standing cross-corpus rule (legacy wins on collision) is
# confirmed sufficient — no new dedup logic needed. That resolution happens
# at the merge/dedup step, not here; this script only produces meeting_date.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
source("core/date_extract.R")
init_logger(role = "minutes")

INPUT_FILE  <- "roles/minutes/outputs/minutes_extract_minutesonly_TEST.rds"
OUTPUT_FILE <- "roles/minutes/outputs/minutes_kingston_dated.rds"

WINDOW_TIGHT <- 300
WINDOW_WIDE  <- 600

stopifnot(file.exists(INPUT_FILE))

# ═══════════════════════════════════════════════════════════════════════════
# 1. LOAD — scoped to corpus_include == TRUE (56 expected)
# ═══════════════════════════════════════════════════════════════════════════

kingston <- readRDS(INPUT_FILE) |>
  mutate(fac = as.character(fac)) |>
  filter(corpus_include == TRUE)

log_info(sprintf("Kingston MinutesOnly documents loaded: %d", nrow(kingston)))

if (n_distinct(kingston$fac) != 1 || !all(kingston$fac == "978")) {
  log_warning(sprintf("Expected FAC 978 only — found: %s",
                      paste(unique(kingston$fac), collapse = ", ")))
}

# ═══════════════════════════════════════════════════════════════════════════
# 2. EXTRACT — core/date_extract.R, same windows as the rest of the pipeline
# ═══════════════════════════════════════════════════════════════════════════

log_info("Extracting internal meeting dates...")
dates <- extract_meeting_dates(kingston$full_text,
                               window_tight = WINDOW_TIGHT,
                               window_wide  = WINDOW_WIDE)

kingston_dated <- bind_cols(kingston, dates) |>
  mutate(
    # Parsed for AUDIT ONLY. Never promoted into meeting_date. See header.
    filename_date = suppressWarnings(as.Date(str_extract(filename, "\\d{4}-\\d{2}-\\d{2}")))
  )

log_info(sprintf("Dates found: %d / %d",
                 sum(!kingston_dated$no_date_detected), nrow(kingston_dated)))

# ═══════════════════════════════════════════════════════════════════════════
# 3. FINALIZE — meeting_date + date_source (no legacy fallback for these docs)
# ═══════════════════════════════════════════════════════════════════════════

kingston_final <- kingston_dated |>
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
    # The dedup gate. Blocking on a date we're not sure of is worse than not
    # blocking at all — it would match the document to the wrong meeting.
    dedup_eligible = !is.na(meeting_date)
  )

# ═══════════════════════════════════════════════════════════════════════════
# 4. REPORT
# ═══════════════════════════════════════════════════════════════════════════

cat(sprintf("\n══════ KINGSTON (FAC 978) — %d documents ══════\n\n", nrow(kingston_final)))

cat("date_source:\n")
print(as.data.frame(
  kingston_final |> count(date_source, name = "n_docs") |>
    mutate(pct = round(100 * n_docs / nrow(kingston_final), 1)) |>
    arrange(desc(n_docs))
), row.names = FALSE)

cat(sprintf("\ndedup eligible : %d / %d (%.1f%%)\n",
            sum(kingston_final$dedup_eligible), nrow(kingston_final),
            100 * mean(kingston_final$dedup_eligible)))

dated <- kingston_final |> filter(!is.na(meeting_date))
if (nrow(dated) > 0) {
  cat(sprintf("date range     : %s to %s\n", min(dated$meeting_date), max(dated$meeting_date)))
}

# Sanity: a meeting cannot be in the future. If this fires, a year was misread.
future <- kingston_final |> filter(!is.na(meeting_date), meeting_date > Sys.Date())
if (nrow(future) > 0) {
  cat(sprintf("\n⚠ %d document(s) dated in the FUTURE — year misread. Inspect:\n", nrow(future)))
  print(as.data.frame(future |> select(filename, meeting_date, date_matched_string)), row.names = FALSE)
}

# Sanity: the stamped rule (PASS 0) should never fire here — that signature is
# FAC 888-only, measured across all 3,803 documents in both corpora.
st <- kingston_final |> filter(stamped_doc)
if (nrow(st) > 0) {
  cat(sprintf("\n⚠ %d stamped-document signature match(es) in FAC 978 — unexpected, inspect:\n", nrow(st)))
  print(as.data.frame(st |> select(filename, labelled_date, date_matched_string)), row.names = FALSE)
}

nodate <- kingston_final |> filter(date_source == "none")
if (nrow(nodate) > 0) {
  cat(sprintf("\n══════ NO DATE (%d documents) ══════\n\n", nrow(nodate)))
  cat("These carry NO meeting_date and are EXCLUDED from dedup blocking.\n")
  cat("Not guessed at from the filename — filename_date retained for audit only.\n\n")
  print(as.data.frame(nodate |> select(filename, filename_date, qa_flag)), row.names = FALSE)
}

cat("\nmeeting_date by year:\n")
print(as.data.frame(
  dated |> mutate(yr = format(meeting_date, "%Y")) |> count(yr, name = "n_docs")
), row.names = FALSE)

# ═══════════════════════════════════════════════════════════════════════════
# 5. SAVE
# ═══════════════════════════════════════════════════════════════════════════

saveRDS(kingston_final, OUTPUT_FILE)
log_info(sprintf("Kingston dated: %d documents -> %s", nrow(kingston_final), OUTPUT_FILE))

cat("\n══════ NEXT ══════\n")
cat("Fold these into the merged corpus via minutes_merge_corpus.R (Next Session item 2).\n")
cat("Expect heavy overlap with legacy FAC 978's 23 documents (2019-01-28 to 2022-01-31) —\n")
cat("the standing cross-corpus rule (legacy wins) is confirmed sufficient; no new dedup\n")
cat("logic needed. New documents mainly land 2022-02 onward.\n")


