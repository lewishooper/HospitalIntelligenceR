# =============================================================================
# minutes_governance_join.R
# Purpose: Join confirmed governance partnerships (analysis/data/governance_membership.csv)
#          onto the minutes analytical master, adding partnership / master_fac columns
#          so downstream descriptive analysis (foci, sentiment, trends) can roll
#          partner FACs up to a single board without touching HIT, strategy, or
#          quality data.
#
# DOES NOT MODIFY minutes_analytical_master.rds. Writes a new file
# (minutes_analytical_master_gov.rds) so the ungoverned master remains available
# and this join can be re-run/re-verified without risk to the upstream file.
# Mark-don't-delete discipline: nothing is dropped, only columns added.
#
# SCHEMA — CONFIRMED:
#   minutes_analytical_master.rds contains, at minimum:
#     fac           (character)
#     meeting_date  (Date, promoted per the extracted -> legacy -> none hierarchy;
#                    NA where no date could be resolved. No separate date_source
#                    column exists on the master — NA on meeting_date is the only
#                    signal of "date unknown".)
#   If meeting_date is missing or named differently, this script hard-halts at
#   the schema check in Section 1 rather than guess.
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
OUTPUT_FILE     <- "roles/minutes/outputs/minutes_analytical_master_gov.rds"

stopifnot(file.exists(MASTER_FILE))
stopifnot(file.exists(MEMBERSHIP_FILE))

# ── 1. Load and schema-check the master ─────────────────────────────────────
master <- readRDS(MASTER_FILE) |> mutate(fac = as.character(fac))

required_cols <- c("fac", "meeting_date")
missing_cols  <- setdiff(required_cols, names(master))
if (length(missing_cols) > 0) {
  stop(sprintf(
    "minutes_governance_join.R: minutes_analytical_master.rds is missing expected column(s): %s. Update SCHEMA ASSUMPTIONS in this script's header before proceeding — do not guess.",
    paste(missing_cols, collapse = ", ")
  ))
}
stopifnot(is.character(master$fac))

log_info(sprintf("Master loaded: %d rows, %d columns", nrow(master), ncol(master)))

# ── 2. Load membership, keep confirmed rows only ────────────────────────────
membership_raw <- read_csv(
  MEMBERSHIP_FILE,
  col_types = cols(
    fac                  = col_character(),
    group_id             = col_character(),
    group_label          = col_character(),
    registry_name        = col_character(),
    domain                = col_character(),
    detected_by           = col_character(),
    n_docs_current         = col_integer(),
    role                  = col_character(),
    valid_from            = col_date(format = ""),
    valid_to              = col_date(format = ""),
    minutes_filed_under    = col_character(),
    confidence            = col_character(),
    note                  = col_character()
  ),
  show_col_types = FALSE
)

confirmed <- membership_raw |> filter(confidence == "confirmed")

log_info(sprintf(
  "Confirmed governance rows: %d (%d groups)",
  nrow(confirmed), n_distinct(confirmed$group_id)
))

# ── 3. Hard-halt integrity checks on confirmed membership ───────────────────
# 3a. No FAC should be assigned to more than one confirmed group.
dupe_fac <- confirmed |>
  count(fac, name = "n_groups") |>
  filter(n_groups > 1)
if (nrow(dupe_fac) > 0) {
  stop(sprintf(
    "minutes_governance_join.R: FAC(s) %s appear in more than one confirmed governance group. Resolve in governance_membership.csv before joining — refusing to guess which group wins.",
    paste(dupe_fac$fac, collapse = ", ")
  ))
}

# 3b. master_fac (minutes_filed_under) must be consistent within each group,
#     and must itself be a member of that group.
group_master_check <- confirmed |>
  group_by(group_id) |>
  summarise(
    n_master_values = n_distinct(minutes_filed_under),
    master_fac      = first(minutes_filed_under),
    master_in_group = master_fac %in% fac,
    .groups = "drop"
  )
if (any(group_master_check$n_master_values != 1)) {
  bad <- group_master_check$group_id[group_master_check$n_master_values != 1]
  stop(sprintf(
    "minutes_governance_join.R: inconsistent minutes_filed_under within group(s): %s.",
    paste(bad, collapse = ", ")
  ))
}
if (!all(group_master_check$master_in_group)) {
  bad <- group_master_check$group_id[!group_master_check$master_in_group]
  stop(sprintf(
    "minutes_governance_join.R: master_fac not found among its own group's FACs for group(s): %s.",
    paste(bad, collapse = ", ")
  ))
}

# 3c. Exactly one row per group should carry role == "master".
role_check <- confirmed |>
  group_by(group_id) |>
  summarise(n_masters = sum(role == "master"), .groups = "drop") |>
  filter(n_masters != 1)
if (nrow(role_check) > 0) {
  stop(sprintf(
    "minutes_governance_join.R: group(s) %s do not have exactly one role=='master' row.",
    paste(role_check$group_id, collapse = ", ")
  ))
}

# ── 4. Build per-FAC lookup ──────────────────────────────────────────────────
gov_lookup <- confirmed |>
  select(fac, group_id, group_label, role,
         master_fac = minutes_filed_under,
         valid_from, valid_to)

# ── 5. Join onto master ──────────────────────────────────────────────────────
n_before <- nrow(master)

master_gov <- master |>
  left_join(gov_lookup, by = "fac")

# Row count must not change — each fac maps to at most one confirmed group
# (enforced in 3a). If this fires, the join fanned out unexpectedly.
if (nrow(master_gov) != n_before) {
  stop(sprintf(
    "minutes_governance_join.R: row count changed after join (%d -> %d). The left_join produced duplicate matches — investigate gov_lookup before proceeding.",
    n_before, nrow(master_gov)
  ))
}

# ── 6. Date-scope confirmed partnerships against meeting_date ───────────────
# A document only counts as part of a partnership if its meeting_date falls
# within [valid_from, valid_to] (open-ended bounds treated as unbounded).
# Documents with no group match at all get partnership = FALSE, no flag.
# Documents matched to a date-scoped group but with meeting_date = NA
# (date unresolved for this document) cannot be judged either way — flagged
# for manual review rather than silently defaulted to TRUE or FALSE.

master_gov <- master_gov |>
  mutate(
    has_group_match = !is.na(group_id),
    has_date_bound   = has_group_match & (!is.na(valid_from) | !is.na(valid_to)),
    
    in_window = case_when(
      !has_group_match ~ NA,                                   # no partnership candidate at all
      !has_date_bound   ~ TRUE,                                 # unbounded confirmed group -> always in scope
      is.na(meeting_date) ~ NA,                                 # bounded group, but date unknown -> can't resolve
      TRUE ~ (is.na(valid_from) | meeting_date >= valid_from) &
        (is.na(valid_to)   | meeting_date <= valid_to)
    ),
    
    partnership_governance_flag = case_when(
      has_group_match & has_date_bound & is.na(meeting_date) ~ "date_unknown_scoped_group",
      has_group_match & has_date_bound & !is.na(meeting_date) & !in_window ~ "before_valid_from_excluded",
      TRUE ~ NA_character_
    ),
    
    partnership = case_when(
      !has_group_match ~ FALSE,
      is.na(in_window)  ~ NA,     # unresolved — needs manual review, not silently TRUE or FALSE
      TRUE              ~ in_window
    ),
    
    # Clear group attribution when the document falls outside the confirmed window
    # or can't be resolved, so master_fac/group_id/role never imply a partnership
    # that partnership == FALSE or NA contradicts.
    master_fac  = if_else(coalesce(partnership, FALSE), master_fac, NA_character_),
    group_id    = if_else(coalesce(partnership, FALSE), group_id, NA_character_),
    group_label = if_else(coalesce(partnership, FALSE), group_label, NA_character_),
    role        = if_else(coalesce(partnership, FALSE), role, NA_character_)
  ) |>
  select(-has_group_match, -has_date_bound, -in_window, -valid_from, -valid_to)

# ── 7. Save ───────────────────────────────────────────────────────────────
saveRDS(master_gov, OUTPUT_FILE)

# ── 8. Summary block ─────────────────────────────────────────────────────
cat("\n===================================================================\n")
cat("GOVERNANCE PARTNERSHIP JOIN — SUMMARY\n")
cat("===================================================================\n")
cat(sprintf("Master rows in:  %d\n", n_before))
cat(sprintf("Master rows out: %d (unchanged, as expected)\n", nrow(master_gov)))
cat(sprintf("Confirmed groups joined: %d\n", n_distinct(confirmed$group_id)))
cat("\nPartnership resolution:\n")
print(as.data.frame(master_gov |> count(partnership, name = "n_docs")))
cat("\nFlagged for manual review or exclusion:\n")
print(as.data.frame(master_gov |> filter(!is.na(partnership_governance_flag)) |>
                      count(group_id, partnership_governance_flag, name = "n_docs")))
cat("\nDocs per confirmed group_id (partnership == TRUE only):\n")
print(as.data.frame(master_gov |> filter(coalesce(partnership, FALSE)) |>
                      count(group_id, master_fac, name = "n_docs")))
cat("===================================================================\n")
cat(sprintf("Output written: %s\n", OUTPUT_FILE))
cat("NOTE: minutes_analytical_master.rds itself was NOT modified.\n")
cat("===================================================================\n")

# ── 9. QA — n_docs_current drift check ───────────────────────────────────
# n_docs_current in governance_membership.csv was hand-curated at confirmation
# time and is NOT recomputed here. This section only flags drift for review —
# it does not correct governance_membership.csv or the join output. Drift is
# expected and NOT an error for GG_003, where the curated total includes
# pre-2017 documents this join deliberately excludes from the TRUE count.

join_counts <- master_gov |>
  filter(coalesce(partnership, FALSE)) |>
  count(fac, name = "n_docs_joined")

curated_counts <- confirmed |>
  select(fac, group_id, n_docs_current)

drift_check <- curated_counts |>
  left_join(join_counts, by = "fac") |>
  mutate(
    n_docs_joined = coalesce(n_docs_joined, 0L),
    drift         = n_docs_joined - n_docs_current
  ) |>
  filter(drift != 0)

cat("\n===================================================================\n")
cat("QA — n_docs_current (curated) vs n_docs_joined (this run), by FAC\n")
cat("===================================================================\n")
if (nrow(drift_check) == 0) {
  cat("No drift — curated counts match join output exactly for every confirmed FAC.\n")
} else {
  cat("Drift found. Expected for GG_003 (pre-2017 docs correctly excluded from\n")
  cat("the TRUE count). Any drift on OTHER groups is unexpected — investigate\n")
  cat("before trusting the join for those groups.\n\n")
  print(as.data.frame(drift_check))
}
cat("===================================================================\n")