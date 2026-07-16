# ==============================================================================
# minutes_dedup_collapse_crosscorpus.R
# ------------------------------------------------------------------------------
# Step 1 of resolution: collapse the cross-corpus duplicates (legacy wins),
# then rerun the fac + meeting_date blocker on what remains to see the true
# within-corpus residual.
#
# Non-destructive: marks documents with dedup_status / dedup_reason on an
# in-memory copy. Writes NO corpus file. Writes two review CSVs and reports.
#
# GUARD: a cross-corpus cluster is only auto-collapsed when legacy and current
# hold the SAME number of documents for that fac+date (the clean 1x1 case, or a
# matched Nx N). If n_legacy != n_current, dropping the current side could throw
# away a real same-day meeting the legacy copy is missing (e.g. a June AGM +
# regular pair captured on only one side). Those clusters are NOT collapsed —
# they are flagged for manual review instead.
# ==============================================================================

# ---- SECTION 0 — SETUP -------------------------------------------------------

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
init_logger(role = "minutes")

PROJECT_ROOT <- "E:/HospitalIntelligenceR"
LEGACY_PATH  <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_legacy_final.rds")
CURRENT_PATH <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_current_dated.rds")
GUARD_CSV    <- file.path(PROJECT_ROOT, "roles/minutes/outputs/dedup_crosscorpus_guard.csv")
RESIDUAL_CSV <- file.path(PROJECT_ROOT, "roles/minutes/outputs/dedup_residual_candidates.csv")

stopifnot(file.exists(LEGACY_PATH), file.exists(CURRENT_PATH))


# ---- SECTION 1 — HARMONIZE (same minimal key set as the finder) --------------

legacy  <- readRDS(LEGACY_PATH)  |> mutate(fac = as.character(fac))
current <- readRDS(CURRENT_PATH) |> mutate(fac = as.character(fac))

mk_snip <- function(x) str_trim(str_replace_all(substr(x, 1, 150), "\\s+", " "))

legacy_min <- legacy |>
  transmute(corpus = "legacy", fac, meeting_date, dedup_eligible,
            doc = legacy_filename,
            tier     = if ("tier" %in% names(legacy)) tier else NA_character_,
            hospital = if ("hospital_name" %in% names(legacy)) hospital_name else NA_character_,
            opening_150 = mk_snip(full_text))

current_min <- current |>
  transmute(corpus = "current", fac, meeting_date, dedup_eligible,
            doc = filename,
            tier     = if ("tier" %in% names(current)) tier else NA_character_,
            hospital = if ("hospital_name" %in% names(current)) hospital_name else NA_character_,
            opening_150 = mk_snip(full_text))

both <- bind_rows(legacy_min, current_min) |>
  mutate(row_key = row_number())          # stable id for marking

eligible <- both |> filter(dedup_eligible)


# ---- SECTION 2 — CLASSIFY CLUSTERS, APPLY THE GUARD --------------------------

cluster_type <- eligible |>
  group_by(fac, meeting_date) |>
  summarise(n = n(),
            n_legacy  = sum(corpus == "legacy"),
            n_current = sum(corpus == "current"),
            type = case_when(all(corpus == "legacy")  ~ "within_legacy",
                             all(corpus == "current") ~ "within_current",
                             TRUE                     ~ "cross_corpus"),
            .groups = "drop") |>
  filter(n > 1)

# GUARD: cross-corpus clusters where the two sides disagree on count.
guarded <- cluster_type |>
  filter(type == "cross_corpus", n_legacy != n_current)

# Clean cross-corpus clusters that are safe to auto-collapse (sides balanced).
collapsible <- cluster_type |>
  filter(type == "cross_corpus", n_legacy == n_current)

cat("\n══════ CROSS-CORPUS GUARD ══════\n")
cat(sprintf("Cross-corpus clusters total      : %d\n",
            sum(cluster_type$type == "cross_corpus")))
cat(sprintf("  balanced (auto-collapse)       : %d\n", nrow(collapsible)))
cat(sprintf("  UNBALANCED (held for review)   : %d\n", nrow(guarded)))

if (nrow(guarded) > 0) {
  log_warning(sprintf("%d unbalanced cross-corpus clusters — NOT auto-collapsed.",
                      nrow(guarded)))
  guard_detail <- eligible |>
    semi_join(guarded, by = c("fac", "meeting_date")) |>
    left_join(guarded |> select(fac, meeting_date, n_legacy, n_current),
              by = c("fac", "meeting_date")) |>
    arrange(fac, meeting_date, corpus, doc) |>
    select(fac, hospital, meeting_date, n_legacy, n_current, corpus, tier, doc, opening_150)
  write.csv(guard_detail, GUARD_CSV, row.names = FALSE)
  cat(sprintf("Guard detail written: %s\n", GUARD_CSV))
  print(as.data.frame(guard_detail |> select(fac, meeting_date, n_legacy, n_current, corpus, tier)))
}


# ---- SECTION 3 — MARK: LEGACY WINS THE BALANCED CROSS-CORPUS CLUSTERS ---------

# In each collapsible cross-corpus cluster, keep legacy, drop the current twin.
drop_keys <- eligible |>
  semi_join(collapsible, by = c("fac", "meeting_date")) |>
  filter(corpus == "current") |>
  pull(row_key)

marked <- both |>
  mutate(
    dedup_status = if_else(row_key %in% drop_keys, "drop", "keep"),
    dedup_reason = if_else(row_key %in% drop_keys, "cross_corpus_legacy_wins", NA_character_)
  )

cat("\n══════ MARKING ══════\n")
cat(sprintf("Documents marked drop : %d (current twins of balanced cross-corpus clusters)\n",
            length(drop_keys)))
cat(sprintf("Documents marked keep : %d\n", sum(marked$dedup_status == "keep")))


# ---- SECTION 4 — RERUN BLOCKER ON THE 'keep' RESIDUAL ------------------------

residual_elig <- marked |> filter(dedup_status == "keep", dedup_eligible)

residual_type <- residual_elig |>
  group_by(fac, meeting_date) |>
  summarise(n = n(),
            n_legacy  = sum(corpus == "legacy"),
            n_current = sum(corpus == "current"),
            type = case_when(all(corpus == "legacy")  ~ "within_legacy",
                             all(corpus == "current") ~ "within_current",
                             TRUE                     ~ "cross_corpus"),
            .groups = "drop") |>
  filter(n > 1) |>
  mutate(is_june = as.integer(format(meeting_date, "%m")) == 6)

cat("\n══════ RESIDUAL DUPLICATES (after cross-corpus collapse) ══════\n")
cat(sprintf("Residual clusters  : %d\n", nrow(residual_type)))
cat(sprintf("Documents involved : %d\n",
            residual_elig |> semi_join(residual_type, by = c("fac","meeting_date")) |> nrow()))

cat("\nBy type (clusters | docs | June-same-year clusters | June docs):\n")
residual_docs <- residual_elig |>
  semi_join(residual_type, by = c("fac", "meeting_date")) |>
  left_join(residual_type |> select(fac, meeting_date, type, is_june),
            by = c("fac", "meeting_date"))
print(as.data.frame(
  residual_docs |>
    group_by(type) |>
    summarise(clusters      = n_distinct(paste(fac, meeting_date)),
              docs          = n(),
              june_clusters = n_distinct(paste(fac, meeting_date)[is_june]),
              june_docs     = sum(is_june),
              .groups = "drop")
))

cat("\nResidual by cluster size:\n")
print(as.data.frame(residual_type |> count(n, name = "clusters") |> rename(cluster_size = n)))


# ---- SECTION 5 — WRITE RESIDUAL REVIEW CSV -----------------------------------

residual_review <- residual_docs |>
  arrange(fac, meeting_date, corpus, doc) |>
  select(fac, hospital, meeting_date, type, is_june, corpus, tier, doc, opening_150)

write.csv(residual_review, RESIDUAL_CSV, row.names = FALSE)
log_info(sprintf("Residual candidates written: %s (%d rows)", RESIDUAL_CSV, nrow(residual_review)))
cat(sprintf("\nResidual CSV: %s\n", RESIDUAL_CSV))
cat("\nNothing dropped on disk. Cross-corpus twins are marked, not deleted.\n")
cat("Residual = genuine within-corpus multiples + any unbalanced clusters held\n")
cat("by the guard. June-same-year counts are the AGM question, now clean.\n")
