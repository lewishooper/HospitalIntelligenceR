# minutes_kingston_finalize_incorporation.R  (v2 — simplified)
# roles/minutes/scripts/minutes_kingston_finalize_incorporation.R
#
# v2 CHANGE: v1 re-ran extract_meeting_dates() on the entire 2,098-document
# merged corpus, which was unnecessary and confusing. Kingston was already
# dated using the identical function and parameters used for the rest of the
# corpus (core/date_extract.R, same tight/wide windows) — there is no new
# dating work to do. The only actual gap is that minutes_current_dated.rds
# (the corpus-wide dated file, 2,064 rows) does not yet contain Kingston's 34
# rows. This version closes that gap directly: append the 34 already-dated
# rows from minutes_kingston_final.rds. No re-extraction, anywhere.
#
# WHAT THIS SCRIPT ADDS, PRECISELY:
#   - minutes_current_dated.rds: 2,064 -> 2,098 (+34, Kingston's kept rows)
#   - minutes_dedup_final.rds:   3,386 -> 3,420 (+34)
#       This file ALREADY contains Kingston's 23 legacy documents (the old
#       in-camera-only exclusion was never applied at the master level, per
#       PROJECT_STATE.md's FAC 978 note — only upstream, to the current-corpus
#       MinutesOnly extraction). The 23 legacy rows are NOT touched here. We
#       are adding Kingston's 34 CURRENT-side documents that legacy did not
#       already have — not replacing legacy, not adding all 56 (22 of the 56
#       were confirmed duplicates of meetings legacy already covers, and were
#       correctly dropped in the FAC 978 dedup pass earlier this session).
#   - minutes_dedup_marked.rds:  3,803 -> 3,859 (+56, 34 kept + 22 dropped,
#       for a complete audit trail — this file keeps drops visible, unlike
#       dedup_final)
#
# minutes_analytical_master.rds IS A DIFFERENT, NOT-YET-BUILT FILE. This
# script does not touch it and does not build it.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)

source("core/logger.R")
init_logger(role = "minutes")

CURRENT_DATED_FILE <- "roles/minutes/outputs/minutes_current_dated.rds"
KINGSTON_FINAL      <- "roles/minutes/outputs/minutes_kingston_final.rds"
KINGSTON_MARKED     <- "roles/minutes/outputs/minutes_kingston_marked.rds"
DEDUP_FINAL_FILE    <- "roles/minutes/outputs/minutes_dedup_final.rds"
DEDUP_MARKED_FILE   <- "roles/minutes/outputs/minutes_dedup_marked.rds"

stopifnot(file.exists(CURRENT_DATED_FILE), file.exists(KINGSTON_FINAL),
          file.exists(KINGSTON_MARKED), file.exists(DEDUP_FINAL_FILE),
          file.exists(DEDUP_MARKED_FILE))

# ── Guard: Kingston's current-side docs should not already be present ───────
# anywhere they're about to be appended. Checked before any file is touched.
check_not_present <- function(df, file_label) {
  existing <- df |> mutate(fac = as.character(fac)) |> filter(fac == "978", tier != "legacy")
  if (nrow(existing) > 0) {
    stop(sprintf("%s already contains %d non-legacy FAC 978 row(s) — halting to avoid duplicating Kingston's append.",
                 file_label, nrow(existing)))
  }
}

current_dated <- readRDS(CURRENT_DATED_FILE)
dedup_final   <- readRDS(DEDUP_FINAL_FILE)
dedup_marked  <- readRDS(DEDUP_MARKED_FILE)

check_not_present(current_dated, "minutes_current_dated.rds")
check_not_present(dedup_final,   "minutes_dedup_final.rds")
check_not_present(dedup_marked,  "minutes_dedup_marked.rds")

cat("Guard check passed: Kingston's current-side documents are not already present in any target file.\n")

# ═══════════════════════════════════════════════════════════════════════════
# 1. APPEND KINGSTON (34, already dated) INTO minutes_current_dated.rds
# ═══════════════════════════════════════════════════════════════════════════

kingston_final <- readRDS(KINGSTON_FINAL) |> mutate(fac = as.character(fac))

n_before_current <- nrow(current_dated)

kingston_for_current <- kingston_final |> select(all_of(intersect(names(current_dated), names(kingston_final))))
missing1 <- setdiff(names(current_dated), names(kingston_for_current))
for (col in missing1) kingston_for_current[[col]] <- NA
kingston_for_current <- kingston_for_current |> select(all_of(names(current_dated)))

current_dated_updated <- bind_rows(current_dated, kingston_for_current)

if (nrow(current_dated_updated) != n_before_current + 34) {
  stop(sprintf("minutes_current_dated.rds grew by %d rows, expected 34 — halting before writing.",
               nrow(current_dated_updated) - n_before_current))
}

saveRDS(current_dated_updated, CURRENT_DATED_FILE)
log_info(sprintf("minutes_current_dated.rds: %d -> %d (+34, Kingston)",
                 n_before_current, nrow(current_dated_updated)))

# ═══════════════════════════════════════════════════════════════════════════
# 2. APPEND KINGSTON INTO THE MASTER DEDUP FILES (resolver NOT re-run)
# ═══════════════════════════════════════════════════════════════════════════

n_final_before  <- nrow(dedup_final)
n_marked_before <- nrow(dedup_marked)

kingston_for_final <- kingston_final |> select(all_of(intersect(names(dedup_final), names(kingston_final))))
missing2 <- setdiff(names(dedup_final), names(kingston_for_final))
for (col in missing2) kingston_for_final[[col]] <- NA
kingston_for_final <- kingston_for_final |> select(all_of(names(dedup_final)))

dedup_final_updated <- bind_rows(dedup_final, kingston_for_final)

kingston_marked <- readRDS(KINGSTON_MARKED) |> mutate(fac = as.character(fac))
kingston_for_marked <- kingston_marked |> select(all_of(intersect(names(dedup_marked), names(kingston_marked))))
missing3 <- setdiff(names(dedup_marked), names(kingston_for_marked))
for (col in missing3) kingston_for_marked[[col]] <- NA
kingston_for_marked <- kingston_for_marked |> select(all_of(names(dedup_marked)))

dedup_marked_updated <- bind_rows(dedup_marked, kingston_for_marked)

if (nrow(dedup_final_updated) != n_final_before + 34) {
  stop(sprintf("minutes_dedup_final.rds grew by %d rows, expected 34 — halting before writing.",
               nrow(dedup_final_updated) - n_final_before))
}
if (nrow(dedup_marked_updated) != n_marked_before + 56) {
  stop(sprintf("minutes_dedup_marked.rds grew by %d rows, expected 56 — halting before writing.",
               nrow(dedup_marked_updated) - n_marked_before))
}

saveRDS(dedup_final_updated,  DEDUP_FINAL_FILE)
saveRDS(dedup_marked_updated, DEDUP_MARKED_FILE)

log_info(sprintf("minutes_dedup_final.rds: %d -> %d (+34)", n_final_before, nrow(dedup_final_updated)))
log_info(sprintf("minutes_dedup_marked.rds: %d -> %d (+56)", n_marked_before, nrow(dedup_marked_updated)))

# ═══════════════════════════════════════════════════════════════════════════
# 3. REPORT
# ═══════════════════════════════════════════════════════════════════════════

cat("\n══════ KINGSTON INCORPORATION — COMPLETE ══════\n\n")
cat(sprintf("minutes_current_dated.rds : %d -> %d\n", n_before_current, nrow(current_dated_updated)))
cat(sprintf("minutes_dedup_final.rds   : %d -> %d\n", n_final_before, nrow(dedup_final_updated)))
cat(sprintf("minutes_dedup_marked.rds  : %d -> %d\n", n_marked_before, nrow(dedup_marked_updated)))
cat(sprintf("\nFAC 978 in minutes_dedup_final.rds: %d documents (23 legacy, untouched + 34 current, new)\n",
            sum(dedup_final_updated$fac == "978")))
cat(sprintf("Total FACs in master: %d\n", n_distinct(dedup_final_updated$fac)))

cat("\n══════ NEXT ══════\n")
cat("Kingston's incorporation is complete: dated (done earlier this session, not repeated here),\n")
cat("deduped against legacy, and appended to the corpus-wide master files.\n")
cat("minutes_analytical_master.rds remains a separate, not-yet-built file — this script does not\n")
cat("touch it.\n\n")