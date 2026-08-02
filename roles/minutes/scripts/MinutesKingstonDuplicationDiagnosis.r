# minutes_kingston_duplication_diagnose.R
# roles/minutes/scripts/minutes_kingston_duplication_diagnose.R
#
# READ-ONLY. This script does not write, overwrite, or modify anything —
# no saveRDS(), no write.csv(), nothing. It only reads the two live corpus
# files and prints diagnostic tables.
#
# PURPOSE: characterize the FAC 978 (Kingston) anomaly found on July 29,
# 2026 while confirming Geraldton's pre-merge baseline counts. The live
# corpus had 34 more rows in minutes_dedup_final.rds and 56 more in
# minutes_dedup_marked.rds than MINUTES_STATE.md documented — exactly
# Kingston's own July 23-25 close-out numbers (34 current-side kept, 56
# total Kingston-tagged rows including the legacy-wins drops) — but the
# extra rows carry tier = NA and dedup_status = "kept" (past tense), not
# the documented tier = "kingston_minutesonly" / dedup_status = "keep".
# This script answers, in order:
#
#   Q1. What does FAC 978 actually look like right now, corpus-wide?
#   Q2. Are the anomalous current-side rows 34 DISTINCT documents each
#       appearing exactly twice (clean duplication), or something messier?
#   Q3. For rows that do appear twice, are the two copies identical in
#       every other column, or do they differ (different scrape, different
#       extracted date, etc.)?
#   Q4. Does the documented tier value "kingston_minutesonly" exist ANYWHERE
#       in the live corpus, for any FAC — or has it vanished entirely?
#   Q5. Does this same tier=NA / dedup_status="kept" pattern appear for any
#       FAC other than 978 — i.e. is this Kingston-specific, or did
#       whatever wrote these rows touch other hospitals too?
#   Q6. Sanity-check the dropped ("legacy-wins") side the same way.
#
# No conclusions or fixes are baked in here — this is meant to surface the
# real shape of the problem before a remediation script gets written.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
init_logger(role = "minutes")

FINAL_PATH  <- "roles/minutes/outputs/minutes_dedup_final.rds"
MARKED_PATH <- "roles/minutes/outputs/minutes_dedup_marked.rds"

stopifnot(file.exists(FINAL_PATH), file.exists(MARKED_PATH))

final  <- readRDS(FINAL_PATH)  |> mutate(fac = as.character(fac))
marked <- readRDS(MARKED_PATH) |> mutate(fac = as.character(fac))

log_info(sprintf("Loaded minutes_dedup_final.rds: %d rows", nrow(final)))
log_info(sprintf("Loaded minutes_dedup_marked.rds: %d rows", nrow(marked)))

k_final  <- final  |> filter(fac == "978")
k_marked <- marked |> filter(fac == "978")

# ═══════════════════════════════════════════════════════════════════════════
# Q1. FAC 978 shape, right now, corpus-wide
# ═══════════════════════════════════════════════════════════════════════════

cat("\n══════ Q1: FAC 978 — minutes_dedup_final.rds, by tier/corpus/dedup_status ══════\n\n")
print(as.data.frame(
  k_final |> count(tier, corpus, dedup_status, name = "n_docs") |> arrange(desc(n_docs))
), row.names = FALSE)

cat("\n══════ Q1: FAC 978 — minutes_dedup_marked.rds, by tier/dedup_status ══════\n\n")
print(as.data.frame(
  k_marked |> count(tier, dedup_status, name = "n_docs") |> arrange(desc(n_docs))
), row.names = FALSE)

cat(sprintf("\nFAC 978 meeting_date range (dedup_final): %s to %s\n",
            min(k_final$meeting_date, na.rm = TRUE), max(k_final$meeting_date, na.rm = TRUE)))

# ═══════════════════════════════════════════════════════════════════════════
# Q2. Are the anomalous current-side rows 34 distinct docs x2, or messier?
# ═══════════════════════════════════════════════════════════════════════════

anomalous <- k_final |> filter(is.na(tier))
log_info(sprintf("FAC 978 rows with tier == NA (the anomalous current-side batch): %d", nrow(anomalous)))

cat("\n══════ Q2: filename repeat-count distribution within the anomalous batch ══════\n\n")
filename_counts <- anomalous |> count(filename, name = "n_copies")
print(as.data.frame(filename_counts |> count(n_copies, name = "n_filenames_with_this_many_copies")),
      row.names = FALSE)

n_distinct_filenames <- n_distinct(anomalous$filename)
cat(sprintf("\nDistinct filenames in the anomalous batch: %d (batch has %d total rows)\n",
            n_distinct_filenames, nrow(anomalous)))
cat(sprintf("If this is clean 2x duplication of 34 documents: expect 34 distinct filenames, all with n_copies == 2.\n"))

# ═══════════════════════════════════════════════════════════════════════════
# Q3. For filenames appearing more than once, are the copies identical
#     elsewhere, or do they differ (different scrape/extraction/path)?
# ═══════════════════════════════════════════════════════════════════════════

dupe_filenames <- filename_counts |> filter(n_copies > 1) |> pull(filename)

if (length(dupe_filenames) > 0) {
  cat(sprintf("\n══════ Q3: comparing the %d repeated filename(s) copy-to-copy ══════\n\n",
              length(dupe_filenames)))
  
  compare_cols <- intersect(
    c("meeting_date", "date_source", "local_path", "extracted_date",
      "n_pages_extracted", "corpus_include", "qa_flag"),
    names(anomalous)
  )
  
  comparison <- anomalous |>
    filter(filename %in% dupe_filenames) |>
    group_by(filename) |>
    summarise(
      n_copies = n(),
      across(all_of(compare_cols), n_distinct, .names = "n_distinct_{.col}"),
      full_text_identical = n_distinct(full_text) == 1,
      .groups = "drop"
    ) |>
    arrange(filename)
  
  print(as.data.frame(comparison), row.names = FALSE)
  
  cat("\nInterpretation guide: n_distinct_* == 1 for a column means both copies agree on\n")
  cat("that column. If EVERY n_distinct_* column is 1 and full_text_identical is TRUE,\n")
  cat("the two copies are true byte-for-byte duplicates. Any column with n_distinct_* > 1\n")
  cat("means the copies actually differ there — worth listing out in full before deciding\n")
  cat("which copy (if either) is canonical.\n")
} else {
  cat("\nNo repeated filenames found in the anomalous batch — Q2's distribution above is\n")
  cat("the full story; the '68 vs 34' discrepancy is not simple filename-level duplication.\n")
}

# ═══════════════════════════════════════════════════════════════════════════
# Q4. Does "kingston_minutesonly" exist ANYWHERE in the live corpus?
# ═══════════════════════════════════════════════════════════════════════════

cat("\n══════ Q4: does the documented tier value 'kingston_minutesonly' exist anywhere? ══════\n\n")
n_kingston_tier <- sum(final$tier == "kingston_minutesonly", na.rm = TRUE)
cat(sprintf("Rows with tier == 'kingston_minutesonly', corpus-wide: %d\n", n_kingston_tier))
if (n_kingston_tier == 0) {
  cat("This tier value does not exist ANYWHERE in the live file — not just absent for 978.\n")
  cat("Either it was never actually written by whatever process appended these rows, or it\n")
  cat("was overwritten/renamed corpus-wide at some point. Worth checking git history on\n")
  cat("minutes_dedup_final.rds for when this diverged from MINUTES_STATE.md's description.\n")
}

cat("\nFull tier value distribution, corpus-wide (minutes_dedup_final.rds):\n")
print(as.data.frame(final |> count(tier, name = "n_docs") |> arrange(desc(n_docs))), row.names = FALSE)

# ═══════════════════════════════════════════════════════════════════════════
# Q5. Is the tier==NA / dedup_status=="kept" pattern Kingston-specific, or
#     did whatever wrote these rows touch other hospitals too?
# ═══════════════════════════════════════════════════════════════════════════

cat("\n══════ Q5: does this pattern appear for any FAC other than 978? ══════\n\n")

other_na_tier <- final |> filter(is.na(tier), fac != "978")
cat(sprintf("Rows with tier == NA, FAC != 978 (minutes_dedup_final.rds): %d\n", nrow(other_na_tier)))
if (nrow(other_na_tier) > 0) {
  print(as.data.frame(other_na_tier |> count(fac, name = "n_docs") |> arrange(desc(n_docs))),
        row.names = FALSE)
}

other_kept <- marked |> filter(dedup_status == "kept", fac != "978")
cat(sprintf("\nRows with dedup_status == 'kept' (past tense), FAC != 978 (minutes_dedup_marked.rds): %d\n",
            nrow(other_kept)))
if (nrow(other_kept) > 0) {
  print(as.data.frame(other_kept |> count(fac, name = "n_docs") |> arrange(desc(n_docs))),
        row.names = FALSE)
}

cat("\nFull dedup_status value distribution, corpus-wide (minutes_dedup_marked.rds):\n")
print(as.data.frame(marked |> count(dedup_status, name = "n_docs") |> arrange(desc(n_docs))),
      row.names = FALSE)

# ═══════════════════════════════════════════════════════════════════════════
# Q6. Sanity-check the dropped ("legacy-wins") side the same way
# ═══════════════════════════════════════════════════════════════════════════

cat("\n══════ Q6: FAC 978 dropped rows (dedup_status == 'dropped_cross_corpus_legacy_wins') ══════\n\n")
dropped_978 <- k_marked |> filter(dedup_status == "dropped_cross_corpus_legacy_wins")
cat(sprintf("Total: %d (documented Kingston legacy-wins drops: 22; 2x would be 44)\n", nrow(dropped_978)))

dropped_filename_counts <- dropped_978 |> count(filename, name = "n_copies")
cat("\nRepeat-count distribution among dropped rows:\n")
print(as.data.frame(dropped_filename_counts |> count(n_copies, name = "n_filenames_with_this_many_copies")),
      row.names = FALSE)

cat(sprintf("\nDistinct filenames among dropped rows: %d (dropped batch has %d total rows)\n",
            n_distinct(dropped_978$filename), nrow(dropped_978)))

# ═══════════════════════════════════════════════════════════════════════════
# SUMMARY — read this, then decide on remediation. Nothing has been written.
# ═══════════════════════════════════════════════════════════════════════════

cat("\n══════════════════════════════════════════════════════════════════════\n")
cat("  This script wrote NOTHING. Every table above is diagnostic only.\n")
cat("  Bring the output back before any remediation script gets written.\n")
cat("══════════════════════════════════════════════════════════════════════\n")