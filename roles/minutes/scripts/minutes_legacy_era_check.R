# minutes_legacy_era_check.R
# Purpose: Answer ONE question before we invest in the date extractor and the
# dedup machinery — do the legacy (Hooper-era) and current (pandemic-era)
# corpora actually OVERLAP, in time and in hospital coverage?
#
# WHY THIS MATTERS (it changes what the legacy piece is FOR):
#   Working assumption going in was "most legacy files will turn out to be
#   duplicates of what we just extracted." That may be wrong. Hospitals
#   typically post only RECENT minutes, so the current scrape skews
#   pandemic-era while legacy skews ~2017. FAC 596 (Alliston Stevenson) is the
#   canary: it is well represented in legacy, but the registry shows its minutes
#   as access_flag: withdrawn / extraction_status: pending — i.e. it is NOT in
#   the current corpus at all.
#
#   If the two corpora barely overlap:
#       -> dedup is a small hygiene step, and legacy is really a BACKFILL that
#          extends the time series earlier and recovers hospitals we can no
#          longer reach. That is a coverage story, not a dedup story.
#   If they overlap heavily:
#       -> dedup is the main event and the fac+date blocking key plus similarity
#          confirmation is the priority build.
#
# This script is READ-ONLY. It writes no .rds and modifies nothing.
#
# IMPORTANT CAVEAT ON THE CURRENT-CORPUS DATES:
#   The current corpus has NO trustworthy internal date yet — that is the whole
#   reason the extractor is being built. Here we parse a YEAR from the filename
#   purely as an ERA PROXY. Filename dates are suspect for exact day-level work
#   (may be date filed or date approved) but are adequate for asking "is this
#   document from 2017 or 2023?". Do NOT reuse this year as an analytical date.
#
# Run from: E:/HospitalIntelligenceR (project root)
# Prerequisite: minutes_legacy_stage.R has been run.

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
init_logger(role = "minutes")

LEGACY_FILE  <- "roles/minutes/outputs/minutes_legacy_staged.rds"
CURRENT_FILE <- "roles/minutes/outputs/minutes_merged_corpus.rds"

stopifnot(file.exists(LEGACY_FILE), file.exists(CURRENT_FILE))

legacy  <- readRDS(LEGACY_FILE)  |> mutate(fac = as.character(fac))
current <- readRDS(CURRENT_FILE) |> mutate(fac = as.character(fac))

log_info(sprintf("Legacy: %d docs across %d FACs", nrow(legacy), n_distinct(legacy$fac)))
log_info(sprintf("Current: %d docs across %d FACs", nrow(current), n_distinct(current$fac)))

# --- ERA PROXY ------------------------------------------------------------
# Legacy: use legacy_date (derived from the opening string) — the better source.
legacy_era <- legacy |>
  mutate(year = as.integer(format(legacy_date, "%Y"))) |>
  filter(!is.na(year))

# Current: parse a plausible 4-digit year (19xx/20xx) from the filename.
# ERA PROXY ONLY — see caveat in the header.
current_era <- current |>
  mutate(
    year_str = str_extract(filename, "(19|20)\\d{2}"),
    year     = suppressWarnings(as.integer(year_str))
  ) |>
  filter(!is.na(year), year >= 1990, year <= as.integer(format(Sys.Date(), "%Y")) + 1)

cat("\n══════ ERA OVERLAP CHECK ══════\n")
cat(sprintf("Legacy docs with a usable year:  %d / %d\n", nrow(legacy_era), nrow(legacy)))
cat(sprintf("Current docs with a usable year: %d / %d\n", nrow(current_era), nrow(current)))
cat("  (Current docs with no parseable filename year are excluded from the year\n")
cat("   histogram below but are NOT lost — they still need the date extractor.)\n")

# --- 1. YEAR DISTRIBUTION -------------------------------------------------
yr <- full_join(
  legacy_era  |> count(year, name = "legacy"),
  current_era |> count(year, name = "current"),
  by = "year"
) |>
  mutate(
    legacy  = coalesce(legacy, 0L),
    current = coalesce(current, 0L),
    overlap = legacy > 0 & current > 0
  ) |>
  arrange(year)

cat("\n--- DOCUMENTS BY YEAR ---\n")
print(as.data.frame(yr))

overlap_years <- yr |> filter(overlap)
cat(sprintf("\nYears where BOTH corpora have documents: %d\n", nrow(overlap_years)))
if (nrow(overlap_years) > 0) {
  cat(sprintf("  Overlapping years: %s\n", paste(overlap_years$year, collapse = ", ")))
  cat(sprintf("  Legacy docs in overlapping years:  %d (%.1f%% of legacy)\n",
              sum(overlap_years$legacy),
              100 * sum(overlap_years$legacy) / nrow(legacy_era)))
  cat(sprintf("  Current docs in overlapping years: %d (%.1f%% of current)\n",
              sum(overlap_years$current),
              100 * sum(overlap_years$current) / nrow(current_era)))
} else {
  cat("  NONE. The corpora are temporally disjoint.\n")
}

# --- 2. HOSPITAL (FAC) COVERAGE -------------------------------------------
legacy_facs  <- unique(legacy$fac)
current_facs <- unique(current$fac)

both_facs    <- intersect(legacy_facs, current_facs)
legacy_only  <- setdiff(legacy_facs, current_facs)   # BACKFILL VALUE
current_only <- setdiff(current_facs, legacy_facs)

cat("\n--- HOSPITAL COVERAGE (by FAC — names are never used to key) ---\n")
cat(sprintf("FACs in BOTH corpora:      %d\n", length(both_facs)))
cat(sprintf("FACs in LEGACY ONLY:       %d  <- pure backfill; cannot be duplicates\n", length(legacy_only)))
cat(sprintf("FACs in CURRENT ONLY:      %d\n", length(current_only)))

if (length(legacy_only) > 0) {
  cat("\nLEGACY-ONLY hospitals (recovered coverage — not reachable in the current scrape):\n")
  print(as.data.frame(
    legacy |> filter(fac %in% legacy_only) |>
      count(fac, hospital_name, name = "n_docs") |> arrange(desc(n_docs))
  ))
}

# --- 3. THE REAL DEDUP EXPOSURE -------------------------------------------
# A legacy doc can only be a duplicate of a current doc if the SAME FAC appears
# in both corpora AND in the same year. Anything else is backfill by definition.
# This is the number that decides how much dedup machinery is actually warranted.
legacy_keys  <- legacy_era  |> distinct(fac, year)
current_keys <- current_era |> distinct(fac, year)
collision_keys <- inner_join(legacy_keys, current_keys, by = c("fac", "year"))

legacy_at_risk <- legacy_era |> semi_join(collision_keys, by = c("fac", "year"))

cat("\n--- DEDUP EXPOSURE (the number that decides the build) ---\n")
cat(sprintf("fac+year blocks present in BOTH corpora: %d\n", nrow(collision_keys)))
cat(sprintf("Legacy docs sitting in a colliding fac+year block: %d (%.1f%% of legacy)\n",
            nrow(legacy_at_risk),
            100 * nrow(legacy_at_risk) / nrow(legacy_era)))
cat("\nINTERPRETATION:\n")
cat("  This is the UPPER BOUND on possible legacy/current duplicates. Every other\n")
cat("  legacy document is backfill and cannot be a duplicate of a current doc.\n")
cat("  It is an upper bound, not an estimate — same fac+year does NOT mean same\n")
cat("  meeting. Confirming an actual duplicate still needs a true meeting date\n")
cat("  plus content similarity.\n")

if (nrow(collision_keys) > 0) {
  cat("\nColliding fac+year blocks (where dedup work will actually be needed):\n")
  print(as.data.frame(
    collision_keys |>
      left_join(legacy_era  |> count(fac, year, name = "n_legacy"),  by = c("fac", "year")) |>
      left_join(current_era |> count(fac, year, name = "n_current"), by = c("fac", "year")) |>
      left_join(legacy |> distinct(fac, hospital_name), by = "fac") |>
      arrange(fac, year)
  ))
}

# --- 4. VERDICT -----------------------------------------------------------
pct_at_risk <- if (nrow(legacy_era) > 0) 100 * nrow(legacy_at_risk) / nrow(legacy_era) else 0

cat("\n══════ VERDICT ══════\n")
if (pct_at_risk < 10) {
  cat("LOW OVERLAP. The legacy corpus is primarily a BACKFILL, not a duplicate pile.\n")
  cat("-> Dedup is a small hygiene step scoped to the few colliding fac+year blocks.\n")
  cat("-> The main value of legacy is extended time coverage and recovered hospitals.\n")
  cat("-> Still build the date extractor (it is needed for the current corpus\n")
  cat("   regardless, and legacy remains the best validation set for it).\n")
} else if (pct_at_risk < 50) {
  cat("MODERATE OVERLAP. Legacy is part backfill, part duplicate exposure.\n")
  cat("-> Build dedup, but scope it to the colliding blocks listed above.\n")
} else {
  cat("HIGH OVERLAP. The original assumption holds — dedup is the main event.\n")
  cat("-> Full fac+date blocking plus similarity confirmation is warranted.\n")
}
cat("\nNOTE: the cross-FAC duplicate case (e.g. FAC 644 = FAC 967) is INVISIBLE to\n")
cat("this check by construction, since it blocks on fac. It must be handled\n")
cat("separately by unblocked content similarity, whatever this verdict says.\n")
