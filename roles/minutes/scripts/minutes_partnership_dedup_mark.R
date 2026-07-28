# =============================================================================
# minutes_partnership_dedup_mark.R
# Purpose: (1) Correctly determine which documents are genuine partnership
#          duplicates — same board, same meeting, filed under >1 FAC — using
#          shared meeting_date within a confirmed group as the actual test,
#          NOT raw group membership. (2) Mark the non-master copy of each
#          partnership-duplicate cluster as excluded from analysis, per the
#          project's guiding principle at this stage: eliminate reporting of
#          duplicate minutes under different FACs. Nothing is deleted — this
#          adds new columns only (mark-don't-delete).
#
# THIS SUPERSEDES minutes_governance_join.R / minutes_analytical_master_gov.rds
# from the earlier session. That script set partnership = TRUE for ANY
# document under a confirmed group's FACs, which is wrong for groups like
# GG_002 where one member (Almonte, 597) has a substantial run of standalone
# local minutes with no partner counterpart. This script fixes that by
# requiring the date itself to be shared before treating a document as part
# of the partnership.
#
# SCHEMA: depends only on `fac` and `meeting_date` from the master, both
# confirmed present. All other master columns are carried through unmodified.
#
# Run from: E:/HospitalIntelligenceR (project root)
# =============================================================================

rm(list = ls())

library(dplyr)
library(readr)
library(stringr)

source("core/logger.R")
init_logger(role = "minutes")

MASTER_FILE     <- "roles/minutes/outputs/minutes_analytical_master.rds"
MEMBERSHIP_FILE <- "analysis/data/governance_membership.csv"
OUTPUT_FILE     <- "roles/minutes/outputs/minutes_analytical_master_gov_v2.rds"

stopifnot(file.exists(MASTER_FILE))
stopifnot(file.exists(MEMBERSHIP_FILE))

master <- readRDS(MASTER_FILE) |> mutate(fac = as.character(fac))
stopifnot(is.character(master$fac))
stopifnot(all(c("fac", "meeting_date") %in% names(master)))

n_before <- nrow(master)
log_info(sprintf("Master loaded: %d rows", n_before))

# ── Load confirmed governance membership ────────────────────────────────────
membership_raw <- read_csv(
  MEMBERSHIP_FILE,
  col_types = cols(
    fac                 = col_character(),
    group_id            = col_character(),
    group_label         = col_character(),
    registry_name       = col_character(),
    domain              = col_character(),
    detected_by         = col_character(),
    n_docs_current      = col_integer(),
    role                = col_character(),
    valid_from          = col_date(format = ""),
    valid_to            = col_date(format = ""),
    minutes_filed_under = col_character(),
    confidence          = col_character(),
    note                = col_character()
  ),
  show_col_types = FALSE
)

confirmed <- membership_raw |> filter(confidence == "confirmed")

# Integrity checks (same as prior script — re-verified defensively here since
# this script stands alone)
dupe_fac <- confirmed |> count(fac, name = "n_groups") |> filter(n_groups > 1)
if (nrow(dupe_fac) > 0) {
  stop(sprintf("FAC(s) in more than one confirmed group: %s", paste(dupe_fac$fac, collapse = ", ")))
}
group_master_check <- confirmed |>
  group_by(group_id) |>
  summarise(n_master_values = n_distinct(minutes_filed_under),
            master_fac = first(minutes_filed_under),
            master_in_group = master_fac %in% fac, .groups = "drop")
if (any(group_master_check$n_master_values != 1) || !all(group_master_check$master_in_group)) {
  stop("governance_membership.csv integrity check failed — inconsistent master_fac within a group.")
}

group_ids <- unique(confirmed$group_id)

# ── Per-group: apply date window (if any), then classify shared vs unique dates ──
process_group <- function(gid) {
  
  members    <- confirmed |> filter(group_id == gid)
  group_facs <- members$fac
  master_fac <- unique(members$minutes_filed_under)
  valid_from <- unique(members$valid_from)
  valid_to   <- unique(members$valid_to)
  
  subset_df <- master |>
    filter(fac %in% group_facs) |>
    select(fac, meeting_date) |>
    mutate(row_id = row_number())  # placeholder, replaced by real join key below
  
  # Re-pull with a stable key: use fac + meeting_date + a within-group sequence
  # since we don't have a confirmed unique document id column.
  subset_df <- master |>
    mutate(.orig_row = row_number()) |>
    filter(fac %in% group_facs) |>
    select(.orig_row, fac, meeting_date)
  
  # Apply date window: docs outside [valid_from, valid_to] are NOT eligible
  # for partnership consideration at all — they stand alone, regardless of
  # whether the date happens to coincide with another FAC's document.
  subset_df <- subset_df |>
    mutate(
      in_window = case_when(
        is.na(valid_from) & is.na(valid_to) ~ TRUE,      # unbounded group -> always eligible
        is.na(meeting_date) ~ NA,                          # bounded group, date unknown -> can't judge
        TRUE ~ (is.na(valid_from) | meeting_date >= valid_from) &
          (is.na(valid_to)   | meeting_date <= valid_to)
      )
    )
  
  # Among in-window docs only: classify each date as shared (>1 distinct FAC
  # present) or unique (only 1 FAC present).
  eligible <- subset_df |> filter(coalesce(in_window, FALSE), !is.na(meeting_date))
  
  date_summary <- eligible |>
    group_by(meeting_date) |>
    summarise(
      n_distinct_facs = n_distinct(fac),
      facs_present    = paste(sort(unique(fac)), collapse = ";"),
      master_present  = master_fac %in% fac,
      .groups = "drop"
    ) |>
    mutate(date_classification = if_else(n_distinct_facs > 1, "shared_date", "unique_to_one_fac"))
  
  subset_df |>
    left_join(date_summary, by = "meeting_date") |>
    mutate(
      group_id    = gid,
      master_fac  = master_fac,
      valid_from  = valid_from,
      valid_to    = valid_to
    )
}

group_results <- bind_rows(lapply(group_ids, process_group))

# ── Assign partnership_dedup_status per document ────────────────────────────
group_results <- group_results |>
  mutate(
    partnership_dedup_status = case_when(
      is.na(in_window) ~ "date_unknown_scoped_group",                                  # bounded group, date unresolved
      !in_window ~ "not_in_partnership_outside_date_window",                            # e.g. GG_003 pre-2017
      is.na(date_classification) ~ "not_in_partnership_outside_date_window",            # safety net, shouldn't occur given eligible filter
      date_classification == "unique_to_one_fac" ~ "standalone_not_partnership_duplicate",
      date_classification == "shared_date" & !master_present ~ "shared_date_master_absent_manual_review",
      date_classification == "shared_date" & master_present & fac == master_fac ~ "kept_master",
      date_classification == "shared_date" & master_present & fac != master_fac ~ "excluded_partnership_duplicate",
      TRUE ~ "unclassified_investigate"   # should never fire; hard signal something's unhandled
    )
  )

if (any(group_results$partnership_dedup_status == "unclassified_investigate")) {
  stop("minutes_partnership_dedup_mark.R: rows fell through to 'unclassified_investigate' — logic gap, do not proceed.")
}

# ── Join back onto full master ──────────────────────────────────────────────
add_cols <- group_results |>
  select(.orig_row, group_id, master_fac, partnership_dedup_status)

master_out <- master |>
  mutate(.orig_row = row_number()) |>
  left_join(add_cols, by = ".orig_row") |>
  mutate(
    partnership_dedup_status = coalesce(partnership_dedup_status, "not_in_partnership"),
    # The single actionable flag: TRUE means exclude this copy from analysis
    # as a partnership duplicate. Everything else (including the manual-review
    # and date-unknown cases) defaults to NOT excluded — ambiguous cases stay
    # usable until a person resolves them, they are never silently dropped.
    partnership_duplicate_exclude = partnership_dedup_status == "excluded_partnership_duplicate"
  ) |>
  select(-.orig_row)

if (nrow(master_out) != n_before) {
  stop(sprintf("Row count changed (%d -> %d) — join fanned out unexpectedly.", n_before, nrow(master_out)))
}

saveRDS(master_out, OUTPUT_FILE)

# ── Summary ──────────────────────────────────────────────────────────────
cat("\n===================================================================\n")
cat("PARTNERSHIP DEDUP MARKING — SUMMARY\n")
cat("===================================================================\n")
cat(sprintf("Master rows in / out: %d / %d\n", n_before, nrow(master_out)))
cat("\nStatus counts, overall:\n")
print(as.data.frame(master_out |> count(partnership_dedup_status, name = "n_docs")))
cat("\nStatus counts, by group_id (confirmed-group rows only):\n")
print(as.data.frame(master_out |> filter(!is.na(group_id)) |>
                      count(group_id, partnership_dedup_status, name = "n_docs")))
cat(sprintf("\nDocuments flagged partnership_duplicate_exclude == TRUE: %d\n",
            sum(master_out$partnership_duplicate_exclude)))
cat("\nAny 'shared_date_master_absent_manual_review' or 'date_unknown_scoped_group'\n")
cat("rows need a human look before you trust the exclusion set is complete:\n")
review_needed <- master_out |>
  filter(partnership_dedup_status %in% c("shared_date_master_absent_manual_review", "date_unknown_scoped_group"))
cat(sprintf("Rows needing manual review: %d\n", nrow(review_needed)))
if (nrow(review_needed) > 0) {
  print(as.data.frame(review_needed |> count(group_id, partnership_dedup_status, name = "n")))
}
cat("===================================================================\n")
cat(sprintf("Output written: %s\n", OUTPUT_FILE))
cat("This supersedes minutes_analytical_master_gov.rds from the prior session.\n")
cat("minutes_analytical_master.rds itself was NOT modified.\n")
cat("===================================================================\n")

str(master_out