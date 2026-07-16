# ==============================================================================
# minutes_dedup_candidates.R
# ------------------------------------------------------------------------------
# Find candidate duplicate documents by the two clean keys: FAC + meeting_date.
#
# A duplicate is the same hospital's minutes for the same meeting. Block on
# fac + meeting_date across BOTH corpora; any block holding 2+ dedup-eligible
# documents is a candidate cluster. No similarity scoring — the job is to
# SURFACE candidates for human review, not to auto-merge.
#
# One pass catches all three duplicate types:
#   - within legacy      (same meeting filed twice in the legacy corpus)
#   - within current     (same meeting scraped twice from a website)
#   - cross-corpus        (the same meeting in BOTH legacy and current — the
#                          large 2011-2022 overlap window)
#
# Known, accepted limitations of pure blocking (resolved by human review, not code):
#   - a genuine same-day special + regular meeting shows up as a candidate
#   - the same minutes filed under two DIFFERENT dates will not collide here
#
# READ-ONLY. Writes one review CSV. Run AFTER minutes_ingest_manual_dates.R so
# the 81 newly-dated current documents are included.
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
OUT_CSV      <- file.path(PROJECT_ROOT, "roles/minutes/outputs/dedup_candidates.csv")

stopifnot(file.exists(LEGACY_PATH), file.exists(CURRENT_PATH))


# ---- SECTION 1 — HARMONIZE BOTH CORPORA TO A MINIMAL KEY SET ------------------

# Build an explicit, minimal frame from each corpus. No reliance on COMMON_COLS —
# we only need the keys, an identifier, and enough context for a human to locate
# and judge each document.

legacy <- readRDS(LEGACY_PATH) |> mutate(fac = as.character(fac))
current <- readRDS(CURRENT_PATH) |> mutate(fac = as.character(fac))

need_legacy  <- c("fac", "meeting_date", "dedup_eligible", "legacy_filename", "full_text")
need_current <- c("fac", "meeting_date", "dedup_eligible", "filename", "full_text")
stopifnot(all(need_legacy  %in% names(legacy)),
          all(need_current %in% names(current)))

mk_snip <- function(x) str_trim(str_replace_all(substr(x, 1, 150), "\\s+", " "))

legacy_min <- legacy |>
  transmute(
    corpus       = "legacy",
    fac,
    meeting_date,
    dedup_eligible,
    doc          = legacy_filename,
    tier         = if ("tier" %in% names(legacy)) tier else NA_character_,
    hospital     = if ("hospital_name" %in% names(legacy)) hospital_name else NA_character_,
    opening_150  = mk_snip(full_text)
  )

current_min <- current |>
  transmute(
    corpus       = "current",
    fac,
    meeting_date,
    dedup_eligible,
    doc          = filename,
    tier         = if ("tier" %in% names(current)) tier else NA_character_,
    hospital     = if ("hospital_name" %in% names(current)) hospital_name else NA_character_,
    opening_150  = mk_snip(full_text)
  )

both <- bind_rows(legacy_min, current_min)
log_info(sprintf("Stacked corpora: %d legacy + %d current = %d documents",
                 nrow(legacy_min), nrow(current_min), nrow(both)))


# ---- SECTION 2 — BLOCK ON fac + meeting_date ---------------------------------

eligible <- both |> filter(dedup_eligible)
log_info(sprintf("dedup-eligible documents: %d (excluded: %d undated)",
                 nrow(eligible), nrow(both) - nrow(eligible)))

clusters <- eligible |>
  group_by(fac, meeting_date) |>
  mutate(cluster_n = n()) |>
  ungroup() |>
  filter(cluster_n > 1)

# classify each cluster by where its documents live
cluster_type <- clusters |>
  group_by(fac, meeting_date) |>
  summarise(
    n         = n(),
    n_legacy  = sum(corpus == "legacy"),
    n_current = sum(corpus == "current"),
    type      = case_when(
      all(corpus == "legacy")  ~ "within_legacy",
      all(corpus == "current") ~ "within_current",
      TRUE                     ~ "cross_corpus"
    ),
    .groups = "drop"
  )


# ---- SECTION 3 — REPORT ------------------------------------------------------

cat("\n══════ DUPLICATE CANDIDATES — fac + meeting_date ══════\n")
cat(sprintf("Candidate clusters : %d\n", nrow(cluster_type)))
cat(sprintf("Documents involved : %d\n", nrow(clusters)))
cat(sprintf("Excess documents   : %d  (would drop if every cluster collapses to one)\n",
            nrow(clusters) - nrow(cluster_type)))

cat("\nBy type:\n")
print(as.data.frame(cluster_type |> count(type, name = "clusters")))

cat("\nBy cluster size:\n")
print(as.data.frame(cluster_type |> count(n, name = "clusters") |> rename(cluster_size = n)))

cat("\nTop FACs by candidate documents:\n")
print(as.data.frame(
  clusters |> count(fac, hospital, name = "docs") |> arrange(desc(docs)) |> head(15)
))

# the cross-corpus clusters are the headline — the legacy/current overlap
cat("\n── CROSS-CORPUS clusters (same meeting in legacy AND current) ──\n")
cross <- cluster_type |> filter(type == "cross_corpus") |> arrange(fac, meeting_date)
cat(sprintf("%d cross-corpus clusters.\n", nrow(cross)))
if (nrow(cross) > 0) print(as.data.frame(head(cross, 30)))


# ---- SECTION 4 — WRITE REVIEW CSV --------------------------------------------

review <- clusters |>
  left_join(cluster_type |> select(fac, meeting_date, type), by = c("fac", "meeting_date")) |>
  arrange(fac, meeting_date, corpus, doc) |>
  select(fac, hospital, meeting_date, type, cluster_n, corpus, tier, doc, opening_150)

write.csv(review, OUT_CSV, row.names = FALSE)
log_info(sprintf("Review CSV written: %s (%d rows)", OUT_CSV, nrow(review)))

cat(sprintf("\nReview CSV: %s\n", OUT_CSV))
cat("\nEach cluster = one candidate duplicate group. Review the CSV to decide,\n")
cat("per cluster, which document is canonical and which are dropped. The\n")
cat("opening_150 snippet is there to spot same-day special+regular pairs.\n")
