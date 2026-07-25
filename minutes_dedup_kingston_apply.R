# minutes_dedup_kingston_apply.R
# roles/minutes/scripts/minutes_dedup_kingston_apply.R
#
# PURPOSE: Apply the FAC 978 dedup decision confirmed by manual review:
#   - 22 balanced cross-corpus pairs (same meeting, both corpora, dates and
#     start times confirmed matching on manual review) — LEGACY WINS, per the
#     standing corpus-wide rule. The current-side copy is marked dropped.
#   - 24 current-only dates (34 documents), including the June AGM-season
#     multi-document stacks — confirmed legitimate distinct meetings on
#     manual review. ALL KEPT, untouched.
#   - 1 legacy-only date — not a dedup question, stays as-is.
#
# MARK, DON'T DELETE. Per standing project principle, the marked file retains
# all 56 current-corpus rows with a dedup_status column; the final file is the
# applied result. Nothing is destroyed — the dropped current-side documents
# remain recoverable in minutes_kingston_marked.rds for audit, the same way
# minutes_dedup_marked.rds retains the corpus-wide drops.
#
# THIS SCRIPT REBUILDS THE CLUSTERS FROM SOURCE, not from anything left over
# in a prior session — the compare script's console output confirmed the
# shape, but the apply step re-derives its own blocking rather than trusting
# state that isn't in a file. If the source files changed since the compare
# run, this will produce different numbers and the hard-halt below will catch
# it rather than silently applying stale decisions.
#
# HARD HALT: this script asserts the expected counts (22 dropped / 34 kept /
# 57 total) before writing anything. A mismatch means either the source files
# changed or the cluster logic disagrees with the reviewed compare output —
# either way, it should stop, not write a wrong result quietly.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
init_logger(role = "minutes")

LEGACY_FILE   <- "roles/minutes/outputs/minutes_legacy_final.rds"
KINGSTON_FILE <- "roles/minutes/outputs/minutes_kingston_dated.rds"

MARKED_OUT <- "roles/minutes/outputs/minutes_kingston_marked.rds"
FINAL_OUT  <- "roles/minutes/outputs/minutes_kingston_final.rds"

FAC_TARGET <- "978"

# Expected counts, confirmed by manual review — the hard-halt checks against
# these, not the other way around.
EXPECTED_LEGACY_TOTAL   <- 23
EXPECTED_CURRENT_TOTAL  <- 56
EXPECTED_BALANCED_DATES <- 22
EXPECTED_CURRENT_DROP   <- 22   # 1 doc dropped per balanced date
EXPECTED_CURRENT_KEEP   <- 34
EXPECTED_FINAL_TOTAL    <- 57   # 23 legacy + 34 current

stopifnot(file.exists(LEGACY_FILE), file.exists(KINGSTON_FILE))

# ═══════════════════════════════════════════════════════════════════════════
# 1. LOAD AND RE-BLOCK — identical logic to the compare script
# ═══════════════════════════════════════════════════════════════════════════

legacy_978 <- readRDS(LEGACY_FILE) |>
  mutate(fac = as.character(fac)) |>
  filter(fac == FAC_TARGET)

kingston <- readRDS(KINGSTON_FILE) |>
  mutate(fac = as.character(fac))

log_info(sprintf("Legacy FAC 978: %d documents", nrow(legacy_978)))
log_info(sprintf("Current (Kingston): %d documents", nrow(kingston)))

if (nrow(legacy_978) != EXPECTED_LEGACY_TOTAL) {
  stop(sprintf("Legacy FAC 978 count is %d, expected %d — source file changed since review. Halting.",
               nrow(legacy_978), EXPECTED_LEGACY_TOTAL))
}
if (nrow(kingston) != EXPECTED_CURRENT_TOTAL) {
  stop(sprintf("Current Kingston count is %d, expected %d — source file changed since review. Halting.",
               nrow(kingston), EXPECTED_CURRENT_TOTAL))
}

legacy_dates <- legacy_978 |>
  mutate(meeting_date_chr = format(meeting_date, "%Y-%m-%d")) |>
  count(meeting_date_chr, name = "n_legacy")

current_dates <- kingston |>
  mutate(meeting_date_chr = format(meeting_date, "%Y-%m-%d")) |>
  count(meeting_date_chr, name = "n_current")

date_balance <- full_join(legacy_dates, current_dates, by = "meeting_date_chr") |>
  mutate(
    n_legacy  = coalesce(n_legacy, 0L),
    n_current = coalesce(n_current, 0L),
    cluster_type = case_when(
      n_legacy == 0 & n_current > 0  ~ "current_only",
      n_legacy > 0  & n_current == 0 ~ "legacy_only",
      n_legacy == 1 & n_current == 1 ~ "balanced_pair",
      TRUE                           ~ "unbalanced_review"
    )
  )

balanced_dates <- date_balance |> filter(cluster_type == "balanced_pair") |> pull(meeting_date_chr)
unbalanced     <- date_balance |> filter(cluster_type == "unbalanced_review")

if (nrow(unbalanced) > 0) {
  cat("⚠ Unbalanced cluster(s) found on re-block — these were not part of the reviewed decision:\n")
  print(as.data.frame(unbalanced))
  stop("Halting — unbalanced clusters require their own review, not the balanced-pair rule.")
}

if (length(balanced_dates) != EXPECTED_BALANCED_DATES) {
  stop(sprintf("Found %d balanced-pair dates, expected %d — halting rather than applying an unreviewed count.",
               length(balanced_dates), EXPECTED_BALANCED_DATES))
}

log_info(sprintf("Re-block confirms %d balanced-pair dates, matching the reviewed compare output.",
                 length(balanced_dates)))

# ═══════════════════════════════════════════════════════════════════════════
# 2. MARK — current side only. Legacy is never touched; legacy wins.
# ═══════════════════════════════════════════════════════════════════════════

kingston_marked <- kingston |>
  mutate(meeting_date_chr = format(meeting_date, "%Y-%m-%d")) |>
  mutate(
    dedup_status = if_else(
      meeting_date_chr %in% balanced_dates,
      "dropped_cross_corpus_legacy_wins",
      "kept"
    ),
    dedup_reason = if_else(
      dedup_status == "dropped_cross_corpus_legacy_wins",
      "Balanced cross-corpus pair; legacy text-layer copy retained per standing rule. Manually confirmed matching date/start-time on review.",
      NA_character_
    )
  ) |>
  select(-meeting_date_chr)

n_dropped <- sum(kingston_marked$dedup_status == "dropped_cross_corpus_legacy_wins")
n_kept    <- sum(kingston_marked$dedup_status == "kept")

if (n_dropped != EXPECTED_CURRENT_DROP) {
  stop(sprintf("Marked %d current documents as dropped, expected %d — halting before writing anything.",
               n_dropped, EXPECTED_CURRENT_DROP))
}
if (n_kept != EXPECTED_CURRENT_KEEP) {
  stop(sprintf("Marked %d current documents as kept, expected %d — halting before writing anything.",
               n_kept, EXPECTED_CURRENT_KEEP))
}

# ═══════════════════════════════════════════════════════════════════════════
# 3. FINAL — legacy (all 23, untouched) + current kept (34) = 57
# ═══════════════════════════════════════════════════════════════════════════

kingston_final_current <- kingston_marked |> filter(dedup_status == "kept")

final_total <- nrow(legacy_978) + nrow(kingston_final_current)

if (final_total != EXPECTED_FINAL_TOTAL) {
  stop(sprintf("Final total is %d, expected %d — halting before writing anything.",
               final_total, EXPECTED_FINAL_TOTAL))
}

# ═══════════════════════════════════════════════════════════════════════════
# 4. REPORT
# ═══════════════════════════════════════════════════════════════════════════

cat(sprintf("\n══════ FAC 978 DEDUP — APPLIED ══════\n\n"))
cat(sprintf("Legacy   : %d documents, all kept (legacy wins on every balanced pair)\n", nrow(legacy_978)))
cat(sprintf("Current  : %d documents -> %d dropped (cross-corpus duplicate) / %d kept\n",
            nrow(kingston), n_dropped, n_kept))
cat(sprintf("\nFINAL FAC 978 CORPUS: %d documents (%d legacy + %d current)\n\n",
            final_total, nrow(legacy_978), nrow(kingston_final_current)))

cat("Dropped current-side documents (dates, for audit):\n")
print(as.data.frame(
  kingston_marked |> filter(dedup_status == "dropped_cross_corpus_legacy_wins") |>
    mutate(meeting_date_chr = format(meeting_date, "%Y-%m-%d")) |>
    select(meeting_date_chr, filename) |> arrange(meeting_date_chr)
), row.names = FALSE)

# ═══════════════════════════════════════════════════════════════════════════
# 5. SAVE — mark, don't delete
# ═══════════════════════════════════════════════════════════════════════════

saveRDS(kingston_marked, MARKED_OUT)
log_info(sprintf("Marked file written: %d documents (all 56, both statuses) -> %s",
                 nrow(kingston_marked), MARKED_OUT))

saveRDS(kingston_final_current, FINAL_OUT)
log_info(sprintf("Final current-side file written: %d documents -> %s",
                 nrow(kingston_final_current), FINAL_OUT))

cat("\n══════ NEXT ══════\n")
cat("FAC 978 dedup is closed: 57 documents (23 legacy + 34 current), confirmed by manual review\n")
cat("and re-derived from source rather than trusted from the compare-script session.\n\n")
cat("Remaining before merge into the analytical master:\n")
cat("1. minutes_merge_corpus.R needs the 'minutesonly' tier branch it doesn't yet handle (per\n")
cat("   PROJECT_STATE.md Next Session item 6) — Kingston's current-side documents are MinutesOnly\n")
cat("   tier and won't flow through the existing prescreen/summary/remainder branches.\n")
cat("2. Once merged, re-run minutes_dedup_final / the analytical master build — FAC coverage moves\n")
cat("   from 68/138 hospitals and 3,386 documents to include Kingston's contribution.\n\n")