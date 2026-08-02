# =============================================================================
# minutes_governance_scan_gg002_gg003.R
# Purpose: BEFORE deciding how GG_002 and GG_003 should be modeled, understand
#          what's actually in the master for these FACs. Guiding principle:
#          the partnership construct exists to eliminate reporting of duplicate
#          minutes under different FACs — nothing more. So the question this
#          script answers is purely: for each group, which meeting_dates are
#          shared across more than one FAC in the group (candidate duplicate/
#          joint filings), and which are unique to a single FAC (candidate
#          FAC-specific local minutes, i.e. NOT a duplicate of anything)?
#
# THIS SCRIPT MAKES NO PARTNERSHIP DECISIONS. It does not touch
# governance_membership.csv, governance_events.csv, or write anything back to
# minutes_analytical_master.rds. Diagnostic only — output is a review CSV per
# group plus a console summary, both meant to be read by a person before any
# further governance-join logic is written or changed.
#
# SCHEMA NOTE: the only master columns this script depends on are `fac` and
# `meeting_date`, both already confirmed to exist. Every other column present
# on the master is carried through into the review CSVs unmodified and
# unguessed — nothing else is assumed about the schema.
#
# Run from: E:/HospitalIntelligenceR (project root)
# =============================================================================

rm(list = ls())

library(dplyr)
library(readr)
library(stringr)

source("core/logger.R")
init_logger(role = "minutes")

MASTER_FILE <- "roles/minutes/outputs/minutes_analytical_master.rds"
OUTPUT_DIR  <- "roles/minutes/outputs"

stopifnot(file.exists(MASTER_FILE))

master <- readRDS(MASTER_FILE) |> mutate(fac = as.character(fac))
stopifnot(is.character(master$fac))

cat("===================================================================\n")
cat("MASTER SCHEMA CHECK — columns actually present\n")
cat("===================================================================\n")
print(names(master))
cat(sprintf("Total rows: %d\n", nrow(master)))
cat("===================================================================\n\n")

stopifnot(all(c("fac", "meeting_date") %in% names(master)))

# ── Reusable scan function ───────────────────────────────────────────────────
scan_group <- function(group_facs, group_label, master_df) {
  
  stopifnot(is.character(group_facs))
  
  subset_df <- master_df |> filter(fac %in% group_facs)
  
  n_total <- nrow(subset_df)
  n_by_fac <- subset_df |> count(fac, name = "n_docs_total")
  
  cat(sprintf("=== %s — FACs: %s ===\n", group_label, paste(group_facs, collapse = ", ")))
  cat(sprintf("Total documents across group: %d\n", n_total))
  print(as.data.frame(n_by_fac))
  cat("\n")
  
  # Split out documents with no resolvable meeting_date — these can't be
  # classified as shared or unique by date at all. Flagged separately, not
  # silently dropped or silently bucketed either way.
  no_date <- subset_df |> filter(is.na(meeting_date))
  has_date <- subset_df |> filter(!is.na(meeting_date))
  
  cat(sprintf("Documents with NO resolvable meeting_date: %d (excluded from date classification below)\n",
              nrow(no_date)))
  if (nrow(no_date) > 0) {
    print(as.data.frame(no_date |> count(fac, name = "n_no_date_docs")))
  }
  cat("\n")
  
  # For documents WITH a date: classify each date by how many distinct FACs
  # in this group filed something under it.
  date_summary <- has_date |>
    group_by(meeting_date) |>
    summarise(
      n_docs_this_date   = n(),
      n_distinct_facs    = n_distinct(fac),
      facs_present       = paste(sort(unique(fac)), collapse = ";"),
      .groups = "drop"
    ) |>
    mutate(
      date_classification = if_else(n_distinct_facs > 1, "shared_date", "unique_to_one_fac")
    )
  
  shared_dates <- date_summary |> filter(date_classification == "shared_date")
  unique_dates <- date_summary |> filter(date_classification == "unique_to_one_fac")
  
  cat(sprintf("Distinct meeting_dates with a resolvable date: %d\n", nrow(date_summary)))
  cat(sprintf("  Shared across >1 FAC in group (candidate joint/duplicate filings): %d dates, %d documents\n",
              nrow(shared_dates), sum(shared_dates$n_docs_this_date)))
  cat(sprintf("  Unique to a single FAC (candidate FAC-specific, NOT a duplicate): %d dates, %d documents\n",
              nrow(unique_dates), sum(unique_dates$n_docs_this_date)))
  
  # Unique-to-one-FAC broken down by which FAC, so it's visible which member
  # of the group is carrying the FAC-specific documents.
  unique_by_fac <- has_date |>
    inner_join(unique_dates |> select(meeting_date), by = "meeting_date") |>
    count(fac, name = "n_unique_docs")
  cat("\n  Unique-to-one-FAC documents, broken down by FAC:\n")
  print(as.data.frame(unique_by_fac))
  cat("\n")
  
  # Full document-level review export: every document in the group, tagged
  # with its date classification, with ALL original columns preserved.
  review_df <- subset_df |>
    left_join(date_summary |> select(meeting_date, n_distinct_facs, facs_present, date_classification),
              by = "meeting_date") |>
    mutate(
      date_classification = if_else(is.na(meeting_date), "no_resolvable_date", date_classification)
    ) |>
    arrange(meeting_date, fac)
  
  out_file <- file.path(OUTPUT_DIR, sprintf("gov_scan_%s_review.csv", group_label))
  write_csv(review_df, out_file)
  cat(sprintf("Review file written: %s (%d rows)\n", out_file, nrow(review_df)))
  cat("===================================================================\n\n")
  
  invisible(review_df)
}

# ── Run for GG_002 and GG_003 separately ────────────────────────────────────
gg002_review <- scan_group(c("597", "626"), "GG_002", master)
gg003_review <- scan_group(c("638", "685", "723"), "GG_003", master)

cat("Done. Two review files written to roles/minutes/outputs/:\n")
cat("  gov_scan_GG_002_review.csv\n")
cat("  gov_scan_GG_003_review.csv\n")
cat("Read these before deciding how full-rollup vs date-scoped rollup should work for these two groups.\n")