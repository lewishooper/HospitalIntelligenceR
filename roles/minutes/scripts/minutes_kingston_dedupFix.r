# minutes_kingston_dedup_fix.R
# roles/minutes/scripts/minutes_kingston_dedup_fix.R
#
# PURPOSE: fix the FAC 978 (Kingston) row duplication found on July 29, 2026
# (see minutes_kingston_duplication_diagnose.R output). The diagnostic
# confirmed: 34 current-side "kept" documents and 22 "legacy-wins dropped"
# documents each appear as EXACT duplicate rows (every column identical,
# including full_text) — an accidental double-write, not two genuinely
# different scrapes. This script collapses each duplicated pair down to
# one row.
#
# WHAT THIS DOES NOT DO, per explicit decision (July 29, 2026): it does NOT
# normalize the surviving rows' tier (NA) or dedup_status ("kept",
# "dropped_cross_corpus_legacy_wins") to the vocabulary documented elsewhere
# in the corpus ("kingston_minutesonly" / "keep" / "drop"). That mismatch is
# left as-is and simply noted in MINUTES_STATE.md — not rewritten here.
#
# SCOPE: strictly fac == "978" & is.na(tier). This deliberately does NOT
# touch FAC 978's 23 correctly-tagged legacy rows (which also have
# filename == NA, for the unrelated reason documented during the Geraldton
# merge session — legacy uses legacy_filename, not filename) or any other
# FAC. The diagnostic confirmed this NA-tier/"kept" pattern is unique to
# FAC 978 — nothing else in the corpus is touched.
#
# VERIFICATION BEFORE COLLAPSING: re-checks EVERY column (not just the
# subset the diagnostic sampled) agrees within each duplicated filename
# group. Hard-halts if any column disagrees anywhere — this script refuses
# to collapse rows that turn out not to be true duplicates.
#
# TARGETS (overwritten in place, backed up first):
#   roles/minutes/outputs/minutes_dedup_final.rds    (3,544 -> 3,510 rows)
#   roles/minutes/outputs/minutes_dedup_marked.rds   (4,006 -> 3,950 rows)
#
# minutes_index.csv is NOT touched by this script — the duplication was
# confirmed to be internal to the two dedup-stage .rds files only.
#
# Two-phase run, same pattern as minutes_geraldton_merge.R:
#   DRY_RUN = TRUE (default): builds everything, prints the summary,
#     WRITES NOTHING.
#   DRY_RUN = FALSE: backs up + overwrites the two target files.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)

source("core/logger.R")
init_logger(role = "minutes")

# ═══════════════════════════════════════════════════════════════════════════
# 0. CONFIRMATION GATE
# ═══════════════════════════════════════════════════════════════════════════

DRY_RUN <- FALSE

# ═══════════════════════════════════════════════════════════════════════════
# 1. PATHS + LOAD
# ═══════════════════════════════════════════════════════════════════════════

FINAL_PATH  <- "roles/minutes/outputs/minutes_dedup_final.rds"
MARKED_PATH <- "roles/minutes/outputs/minutes_dedup_marked.rds"

stopifnot(file.exists(FINAL_PATH), file.exists(MARKED_PATH))

final  <- readRDS(FINAL_PATH)  |> mutate(fac = as.character(fac))
marked <- readRDS(MARKED_PATH) |> mutate(fac = as.character(fac))

n_final_before  <- nrow(final)
n_marked_before <- nrow(marked)

log_info(sprintf("Loaded minutes_dedup_final.rds: %d rows", n_final_before))
log_info(sprintf("Loaded minutes_dedup_marked.rds: %d rows", n_marked_before))

# ═══════════════════════════════════════════════════════════════════════════
# 2. VERIFY — every column must agree within each duplicated filename group,
#    not just the columns the diagnostic happened to sample.
# ═══════════════════════════════════════════════════════════════════════════

#' Hard-halt unless every column is identical within each `filename` group
#' of the anomalous FAC 978 subset. Returns invisibly if clean.
verify_exact_duplicates <- function(df, label) {
  cols_to_check <- setdiff(names(df), "filename")
  bad_cols <- character(0)
  
  for (col in cols_to_check) {
    n_distinct_per_group <- tapply(df[[col]], df$filename, function(x) length(unique(x)))
    if (any(n_distinct_per_group > 1)) bad_cols <- c(bad_cols, col)
  }
  
  if (length(bad_cols) > 0) {
    stop(sprintf(
      "[%s] the following column(s) are NOT identical within at least one duplicated filename group: %s. These are NOT confirmed true duplicates — do not collapse. Inspect before proceeding.",
      label, paste(bad_cols, collapse = ", ")
    ))
  }
  log_info(sprintf("[%s] verified: every column identical within each duplicated filename group (%d groups checked). Safe to collapse.",
                   label, n_distinct(df$filename)))
}

kingston_final_anomalous  <- final  |> filter(fac == "978", is.na(tier))
kingston_marked_anomalous <- marked |> filter(fac == "978", is.na(tier))

stopifnot(nrow(kingston_final_anomalous) == 68)   # matches diagnostic exactly
stopifnot(nrow(kingston_marked_anomalous) == 112) # 68 kept + 44 dropped

verify_exact_duplicates(kingston_final_anomalous,  "minutes_dedup_final.rds, FAC 978 anomalous rows")

# marked has two distinct dedup_status values mixed in (kept / dropped) —
# check each stratum separately, since "identical within filename group"
# should hold within each status, not necessarily across statuses (a kept
# row and a dropped row for a different filename shouldn't be compared).
kingston_marked_kept    <- kingston_marked_anomalous |> filter(dedup_status == "kept")
kingston_marked_dropped <- kingston_marked_anomalous |> filter(dedup_status == "dropped_cross_corpus_legacy_wins")

stopifnot(nrow(kingston_marked_kept) == 68, nrow(kingston_marked_dropped) == 44)

verify_exact_duplicates(kingston_marked_kept,    "minutes_dedup_marked.rds, kept stratum")
verify_exact_duplicates(kingston_marked_dropped, "minutes_dedup_marked.rds, dropped stratum")

# ═══════════════════════════════════════════════════════════════════════════
# 3. COLLAPSE — keep the first-occurring row of each duplicated filename.
#    Since every column is confirmed identical, "first" vs "second" carries
#    no information difference; this is purely removing a redundant copy of
#    a row, not choosing between two different documents.
# ═══════════════════════════════════════════════════════════════════════════

kingston_final_dedup <- kingston_final_anomalous |> distinct(filename, .keep_all = TRUE)
stopifnot(nrow(kingston_final_dedup) == 34)

kingston_marked_kept_dedup    <- kingston_marked_kept    |> distinct(filename, .keep_all = TRUE)
kingston_marked_dropped_dedup <- kingston_marked_dropped |> distinct(filename, .keep_all = TRUE)
stopifnot(nrow(kingston_marked_kept_dedup) == 34, nrow(kingston_marked_dropped_dedup) == 22)

final_untouched  <- final  |> filter(!(fac == "978" & is.na(tier)))
marked_untouched <- marked |> filter(!(fac == "978" & is.na(tier)))

final_new  <- bind_rows(final_untouched,  kingston_final_dedup)
marked_new <- bind_rows(marked_untouched, kingston_marked_kept_dedup, kingston_marked_dropped_dedup)

stopifnot(
  nrow(final_new)  == n_final_before  - 34,
  nrow(marked_new) == n_marked_before - 56,
  identical(sort(names(final_new)),  sort(names(final))),
  identical(sort(names(marked_new)), sort(names(marked)))
)

# ═══════════════════════════════════════════════════════════════════════════
# 4. SUMMARY
# ═══════════════════════════════════════════════════════════════════════════

cat("\n══════ FAC 978 (KINGSTON) DUPLICATE-ROW FIX — SUMMARY ══════\n\n")
cat(sprintf("minutes_dedup_final.rds   : %d -> %d  (-%d)\n",
            n_final_before,  nrow(final_new),  n_final_before  - nrow(final_new)))
cat(sprintf("minutes_dedup_marked.rds  : %d -> %d  (-%d)\n\n",
            n_marked_before, nrow(marked_new), n_marked_before - nrow(marked_new)))

cat("FAC 978 shape after collapse (minutes_dedup_final.rds):\n")
print(as.data.frame(final_new |> filter(fac == "978") |> count(tier, corpus, dedup_status)), row.names = FALSE)

cat("\nFAC 978 shape after collapse (minutes_dedup_marked.rds):\n")
print(as.data.frame(marked_new |> filter(fac == "978") |> count(tier, dedup_status)), row.names = FALSE)

cat(sprintf("\nExpected per MINUTES_STATE.md's post-Geraldton projection: final 3,510 / marked 3,950.\n"))
cat(sprintf("Actual after this fix                                    : final %d / marked %d.\n",
            nrow(final_new), nrow(marked_new)))

if (nrow(final_new) != 3510 || nrow(marked_new) != 3950) {
  cat("\n⚠ These do NOT match the documented projection exactly. That projection assumed a\n")
  cat("single (non-doubled) pre-existing Kingston merge — if today's actual totals differ,\n")
  cat("something beyond the confirmed 34/22 duplication may also be off. Do not treat the\n")
  cat("match above as a required pass/fail gate, but do look into any difference before\n")
  cat("updating MINUTES_STATE.md's Master Files table.\n")
}

if (DRY_RUN) {
  cat("\n══════ DRY RUN — NOTHING WRITTEN ══════\n")
  cat("Review the summary above. If it looks right, set DRY_RUN <- FALSE at the\n")
  cat("top of this script and re-run to back up and overwrite the two target files.\n")
} else {
  cat("\n══════ WRITING ══════\n")
  
  backup_suffix <- format(Sys.time(), "%Y%m%d_%H%M%S")
  backup_final  <- sub("\\.rds$", sprintf("_backup_%s.rds", backup_suffix), FINAL_PATH)
  backup_marked <- sub("\\.rds$", sprintf("_backup_%s.rds", backup_suffix), MARKED_PATH)
  
  file.copy(FINAL_PATH,  backup_final)
  file.copy(MARKED_PATH, backup_marked)
  log_info(sprintf("Backed up pre-fix files to: %s; %s", backup_final, backup_marked))
  
  saveRDS(final_new,  FINAL_PATH)
  saveRDS(marked_new, MARKED_PATH)
  
  log_info(sprintf("Written: %s (%d rows)", FINAL_PATH,  nrow(final_new)))
  log_info(sprintf("Written: %s (%d rows)", MARKED_PATH, nrow(marked_new)))
  
  cat("\nFAC 978 duplicate rows collapsed.\n")
  cat("Remaining housekeeping (not done by this script):\n")
  cat("  - Add a note to MINUTES_STATE.md documenting this incident and fix (see suggested\n")
  cat("    text provided alongside this script) — do not rewrite other existing content.\n")
  cat("  - Rebuild minutes_analytical_master.rds and minutes_analytical_master_gov_v2.rds —\n")
  cat("    both were built from the doubled 3,386-row era and need to reflect the corrected\n")
  cat("    counts (and now Geraldton) once this and the Geraldton merge are both in.\n")
  cat("  - Commit minutes_dedup_final.rds and minutes_dedup_marked.rds to GitHub.\n")
}