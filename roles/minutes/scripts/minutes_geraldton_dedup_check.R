# minutes_geraldton_dedup_check.R
# Purpose: READ-ONLY. Check for meeting_date collisions before assigning any
# dedup_status to the 90 Geraldton candidates — dedup blocks on
# fac + meeting_date (Standing Dedup Design, MINUTES_STATE.md), and we
# already have real extracted meeting_date for all 90 from
# minutes_geraldton_extract_and_date.R, so there's no reason to guess or
# default everything to "keep" before actually looking.
#
# Two checks:
#   1. WITHIN the 90 candidates — any two sharing a meeting_date (plausible
#      for the 4 "mixed"/AGM documents, which sometimes bundle a same-day
#      regular meeting).
#   2. AGAINST the existing FAC 662 corpus — in case any of the 90 lands on
#      the same date as a record already in minutes_dedup_final.rds beyond
#      the one duplicate already resolved (september-15-2020).
#
# Makes no changes to any file.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
init_logger(role = "minutes")

CANDIDATES_FILE  <- "roles/minutes/outputs/geraldton_dated_candidates.rds"
DEDUP_FINAL_FILE <- "roles/minutes/outputs/minutes_dedup_final.rds"
TARGET_FAC       <- "662"

if (!file.exists(CANDIDATES_FILE)) stop(sprintf("Not found: %s", CANDIDATES_FILE))
if (!file.exists(DEDUP_FINAL_FILE)) stop(sprintf("Not found: %s", DEDUP_FINAL_FILE))

candidates <- readRDS(CANDIDATES_FILE) |> mutate(fac = as.character(fac))
existing   <- readRDS(DEDUP_FINAL_FILE) |> mutate(fac = as.character(fac)) |>
  filter(fac == TARGET_FAC)

cat(strrep("=", 72), "\n")
cat("  GERALDTON — MEETING_DATE COLLISION CHECK (read-only)\n")
cat(strrep("=", 72), "\n\n")

cat(sprintf("Candidates checked      : %d\n", nrow(candidates)))
cat(sprintf("Existing FAC %s records : %d\n\n", TARGET_FAC, nrow(existing)))

# ── 1. Within-candidate collisions ──────────────────────────────────────────
cat("── Check 1: collisions WITHIN the 90 candidates ──\n")

internal_dupes <- candidates |>
  filter(!is.na(meeting_date)) |>
  count(meeting_date, name = "n_docs") |>
  filter(n_docs > 1)

if (nrow(internal_dupes) == 0) {
  cat("  None found — every candidate has a unique meeting_date.\n\n")
} else {
  cat(sprintf("  %d meeting_date(s) shared by more than one candidate:\n\n", nrow(internal_dupes)))
  for (i in seq_len(nrow(internal_dupes))) {
    d <- internal_dupes$meeting_date[i]
    cat(sprintf("  meeting_date = %s:\n", as.character(d)))
    matching <- candidates |> filter(meeting_date == d) |>
      select(filename, doc_class, date_confidence, date_source)
    print(as.data.frame(matching), row.names = FALSE)
    cat("\n")
  }
}

# ── 2. Candidates colliding with existing corpus records ───────────────────
cat("── Check 2: candidates colliding with EXISTING FAC 662 corpus records ──\n")

if (nrow(existing) == 0) {
  cat("  No existing FAC 662 records found in minutes_dedup_final.rds at all —\n")
  cat("  unexpected, given the September 15 2020 record was confirmed present\n")
  cat("  earlier in this session. Worth double-checking before proceeding.\n\n")
} else {
  existing_dates <- existing |>
    filter(!is.na(meeting_date)) |>
    select(filename, meeting_date, dedup_status)
  
  cat("  Existing FAC 662 record(s) on file:\n")
  print(as.data.frame(existing_dates), row.names = FALSE)
  cat("\n")
  
  cross_collisions <- candidates |>
    filter(!is.na(meeting_date)) |>
    inner_join(existing_dates |> rename(existing_filename = filename,
                                        existing_dedup_status = dedup_status),
               by = "meeting_date")
  
  if (nrow(cross_collisions) == 0) {
    cat("  None found — no candidate shares a meeting_date with an existing\n")
    cat("  FAC 662 corpus record.\n\n")
  } else {
    cat(sprintf("  %d candidate(s) share a meeting_date with an existing record:\n\n",
                nrow(cross_collisions)))
    print(as.data.frame(cross_collisions |>
                          select(filename, meeting_date, doc_class, existing_filename, existing_dedup_status)),
          row.names = FALSE)
  }
}

# ── 3. No-date candidates — flagged, not silently dropped ──────────────────
no_date <- candidates |> filter(is.na(meeting_date))
if (nrow(no_date) > 0) {
  cat(sprintf("\n── %d candidate(s) with NO meeting_date (excluded from dedup blocking) ──\n",
              nrow(no_date)))
  print(as.data.frame(no_date |> select(filename, doc_class, date_source)), row.names = FALSE)
}

cat("\n", strrep("=", 72), "\n", sep = "")
cat("  Nothing has been changed. Review the collisions above (if any) before\n")
cat("  dedup_status gets assigned to the 90 candidates — clean cases can\n")
cat("  default to \"keep\", but any collision found here needs the same\n")
cat("  guard-first review (distinct meeting kinds/times -> keep both;\n")
cat("  positive same-meeting evidence -> collapse) as the rest of the corpus.\n")
cat(strrep("=", 72), "\n")

log_run_summary()