# minutes_merge_corpus.R
# Purpose: Merge the five completed extraction tiers (prescreen, summary,
# remainder, minutesonly, kingston_minutesonly) into one analysis-ready
# dataframe of confirmed board minutes / summary minutes content.
#
# SCOPE NOTE: this is NOT minutes_analytical_master.rds. That name is
# reserved for the full analytical build, which requires two further
# pre-steps beyond this merge (LH prior corpus decision — pending; internal
# date extraction — done for Kingston, still pending for the rest of the
# current corpus) before the master build itself. This merge is the first
# time all five extraction pipelines are combined, but it remains an
# intermediate artifact, not the master.
#
# Tier values:
#   "prescreen"          — minutes_extract_prescreen_results.rds (agenda_prescreen
#                           documents; minutes embedded after an agenda/other content)
#   "summary"             — minutes_extract_summary_results.rds (905, 967, 644, 736,
#                           858; Board Highlights / meeting-summary format, no full
#                           attendee name list, no close-detection gate by design)
#   "remainder"           — minutes_extract_remainder_results.rds (SomethingElse
#                           remainder batch after excluding the above two tiers plus
#                           FAC 941/975; only Quinte/957 confirmed corpus_include)
#   "minutesonly"         — minutes_extract_minutesonly_clean.rds (the Stage 1
#                           MinutesOnly bucket, whole-document OCR, cleaned to 1,864
#                           documents after the manual-review exclusions applied by
#                           minutes_minutesonly_cleanup.R — see that script and the
#                           July 8 session summary for the 17 removals)
#   "kingston_minutesonly" — minutes_kingston_final.rds (FAC 978, Kingston Health
#                           Sciences Centre's 56 current-corpus MinutesOnly documents,
#                           boundary-corrected, internally dated, and deduped against
#                           its own legacy corpus — 34 survivors after 22 were dropped
#                           as cross-corpus duplicates where legacy won). Kept as its
#                           own tier rather than folded into "minutesonly" because it
#                           went through a materially different pipeline (boundary
#                           trimming + internal dating + a hospital-scoped legacy
#                           dedup pass) that the rest of minutesonly has not yet had.
#
# TIER DISJOINTNESS: the first three tiers all draw from Stage 1's
# SomethingElse bucket; the minutesonly tier draws from Stage 1's MinutesOnly
# bucket. Stage 1 assigns each fac+filename exactly one classification, so no
# fac+filename can appear in both a SomethingElse-derived tier and the
# minutesonly tier. Hospitals like 858/736/967 appear in more than one tier
# (different documents from the same hospital, classified differently) — that
# is expected and fine; the sanity check below keys on fac+filename, not fac.
# kingston_minutesonly is disjoint from minutesonly by construction: FAC 978
# is excluded from minutes_extract_minutesonly_clean.rds upstream (see next
# note) and appears only in its own tier here.
#
# INPUT — USE THE CLEAN MINUTESONLY FILE: the minutesonly tier reads
# minutes_extract_minutesonly_clean.rds (1,864 docs), NOT
# minutes_extract_minutesonly_results.rds (1,881, pre-cleanup). The raw file
# would silently reintroduce the 17 confirmed exclusions (FAC 644 duplicate,
# FAC 978 in-camera-only, and 5 non-minutes docs across FAC 661/701/953).
#
# WHY FAC 978's UPSTREAM EXCLUSION IS NOT LIFTED: the original FAC 978
# exclusion from minutes_extract_minutesonly_clean.rds was made on an
# in-camera-only rationale that later review showed was wrong for most of the
# corpus — real, extractable board minutes exist. But un-excluding 978 in the
# general minutesonly pipeline is still not the right fix: that pipeline runs
# against uncorrected full_text (with the front-matter/boundary contamination
# problem Kingston specifically needed fixed) and has never been deduped
# against FAC 978's legacy corpus. Kingston's real documents come in through
# their own tier below instead, sourced from a pipeline that did both of
# those things. The upstream exclusion stays exactly as it is.
#
# word_count COLUMN — DELIBERATELY DROPPED HERE: the minutesonly tier carries
# a word_count column the other tiers do not. It is intentionally NOT
# added to COMMON_COLS. (1) It exists for only one of five tiers, so promoting
# it would leave a mostly-NA column that silently contaminates any downstream
# mean/filter. (2) The stored value is a QA-gate artifact — computed on
# full_text with the injected "--- PAGE BREAK ---" markers still present
# (which it counts as words), and only ever used to flag implausibly short
# (<150-word) OCR failures. It is not a clean analytical measure. full_text is
# retained for every tier, so a properly-defined document length can be
# computed uniformly across the whole corpus at the analytics layer (W1/W2)
# when needed. load_tier()'s select(all_of(COMMON_COLS)) drops word_count
# automatically, so no reconciliation change is required to exclude it.
#
# FAC 644 (Cornwall Hotel Dieu) excluded entirely — confirmed duplicate of
# FAC 967. Dropped from the summary tier at merge (filter below); already
# removed from the minutesonly tier upstream by minutes_minutesonly_cleanup.R.
#
# Only corpus_include == TRUE rows are carried into the merged dataframe.
# (For the minutesonly tier this drops the handful of ocr_failed documents,
# which carry corpus_include == FALSE — so the loaded minutesonly count will
# be slightly below 1,864. The console summary reports the exact number.)
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)

source("core/logger.R")
init_logger(role = "minutes")

PRESCREEN_FILE   <- "roles/minutes/outputs/minutes_extract_prescreen_results.rds"
SUMMARY_FILE     <- "roles/minutes/outputs/minutes_extract_summary_results.rds"
REMAINDER_FILE   <- "roles/minutes/outputs/minutes_extract_remainder_results.rds"
MINUTESONLY_FILE <- "roles/minutes/outputs/minutes_extract_minutesonly_clean.rds"
KINGSTON_FILE    <- "roles/minutes/outputs/minutes_kingston_final.rds"
OUTPUT_FILE      <- "roles/minutes/outputs/minutes_merged_corpus.rds"

# Common columns across all source files. Source-specific diagnostic
# columns (attendance_nearby, any_header/any_names/any_call_to_order/
# any_close, is_duplicate_of, is_annual_meeting, word_count, meeting_date,
# date_source, dedup_status, dedup_reason) are intentionally dropped here —
# they're extraction- or dedup-diagnostic, not merged-corpus analytical
# content. See the word_count note above for why that column in particular is
# not promoted despite being present in the minutesonly tier. Kingston's
# meeting_date/dedup columns live in minutes_kingston_final.rds for audit but
# do not need to survive into the merged corpus, which has no equivalent
# column for any other tier yet (internal dating is still pending corpus-wide).
COMMON_COLS <- c("fac", "hospital_name", "filename", "local_path",
                 "minutes_page_start", "minutes_page_end", "n_pages_extracted",
                 "full_text", "doc_class", "corpus_include", "qa_flag")

#' Load one extraction tier into the common schema.
#'
#' @param path Path to the tier's source .rds file. Ignored when .preloaded
#'   is supplied.
#' @param tier_name Value written into the tier column.
#' @param .preloaded An already-loaded, already fac-as-character data frame,
#'   for tiers (Kingston) that need a transformation applied before the
#'   common column selection runs. When supplied, `path` is not read.
load_tier <- function(path, tier_name, .preloaded = NULL) {
  if (!is.null(.preloaded)) {
    df <- .preloaded |> filter(corpus_include == TRUE)
  } else {
    if (!file.exists(path)) {
      log_warning(sprintf("Source file not found for tier '%s': %s — this tier will be EMPTY in the merge",
                          tier_name, path))
      return(data.frame())
    }
    df <- readRDS(path) |>
      mutate(fac = as.character(fac)) |>
      filter(corpus_include == TRUE)
  }
  
  missing_cols <- setdiff(COMMON_COLS, names(df))
  if (length(missing_cols) > 0) {
    log_warning(sprintf("Tier '%s' missing expected column(s): %s — filling with NA",
                        tier_name, paste(missing_cols, collapse = ", ")))
    for (col in missing_cols) df[[col]] <- NA
  }
  
  df <- df |>
    select(all_of(COMMON_COLS)) |>
    mutate(tier = tier_name)
  
  log_info(sprintf("Tier '%s': %d corpus_include documents loaded", tier_name, nrow(df)))
  df
}

#' Load the Kingston tier specifically.
#'
#' Kingston needs one thing the generic load_tier() path does not do: swap
#' the boundary-corrected minutes_body_text into full_text before the common-
#' column selection runs. The raw full_text on these rows is still the
#' uncorrected "Open Meeting Package" text — using it here would silently
#' reintroduce the front-matter contamination the boundary detection was
#' built to fix in the first place.
#'
#' Also asserts every row is dedup_status == "kept" before proceeding.
#' minutes_kingston_final.rds should already be filtered to the 34 survivors
#' of the FAC 978 cross-corpus dedup, but this is the merge's last chance to
#' catch a dropped duplicate slipping back in before it becomes
#' indistinguishable from a legitimate document inside the merged corpus.
load_kingston_tier <- function(path, tier_name) {
  if (!file.exists(path)) {
    log_warning(sprintf("Source file not found for tier '%s': %s — this tier will be EMPTY in the merge",
                        tier_name, path))
    return(data.frame())
  }
  
  df <- readRDS(path) |> mutate(fac = as.character(fac))
  
  if ("dedup_status" %in% names(df)) {
    n_not_kept <- sum(df$dedup_status != "kept")
    if (n_not_kept > 0) {
      stop(sprintf("minutes_kingston_final.rds contains %d row(s) not marked 'kept' — halting rather than merging a dropped cross-corpus duplicate.",
                   n_not_kept))
    }
    log_info(sprintf("Kingston dedup_status check: all %d rows confirmed 'kept'.", nrow(df)))
  } else {
    log_warning("Kingston source has no dedup_status column to verify against — proceeding, but this check is blind.")
  }
  
  stopifnot(
    "minutes_kingston_final.rds is missing minutes_body_text — cannot perform the boundary-corrected text swap" =
      "minutes_body_text" %in% names(df)
  )
  
  df <- df |> mutate(full_text = minutes_body_text)  # deliberate swap — see function header
  
  load_tier(NULL, tier_name, .preloaded = df)
}

prescreen   <- load_tier(PRESCREEN_FILE, "prescreen")
summary_t   <- load_tier(SUMMARY_FILE, "summary") |>
  filter(fac != "644")   # confirmed full duplicate of 967 — dropped, not flagged
remainder   <- load_tier(REMAINDER_FILE, "remainder")
minutesonly <- load_tier(MINUTESONLY_FILE, "minutesonly")
# NOTE: FAC 644 and 978 are already excluded from the minutesonly clean file
# upstream (minutes_minutesonly_cleanup.R). 978's real documents come in
# separately below, from their own dated/deduped pipeline — not by lifting
# the upstream exclusion, which would skip both the boundary correction and
# the legacy dedup this hospital specifically needed. See the header note
# "WHY FAC 978's UPSTREAM EXCLUSION IS NOT LIFTED" for the full reasoning.
kingston    <- load_kingston_tier(KINGSTON_FILE, "kingston_minutesonly")

log_info(sprintf("Summary tier after dropping FAC 644 duplicate rows: %d documents", nrow(summary_t)))

merged <- bind_rows(prescreen, summary_t, remainder, minutesonly, kingston)

# Sanity check — no fac+filename should appear under more than one tier.
# Covers Kingston automatically: also serves as an independent check that the
# FAC 978 dedup didn't leave an accidental double against another tier.
dupes <- merged |> count(fac, filename) |> filter(n > 1)
if (nrow(dupes) > 0) {
  log_warning(sprintf("%d fac+filename pairs appear in more than one tier — check for overlap between source files before trusting this merge",
                      nrow(dupes)))
  print(merged |> semi_join(dupes, by = c("fac", "filename")) |> select(fac, filename, tier))
} else {
  log_info("No fac+filename overlap across tiers — merge is clean.")
}

saveRDS(merged, OUTPUT_FILE)
log_info(sprintf("Merged corpus written: %d documents to %s", nrow(merged), OUTPUT_FILE))

cat("\n══════ MERGED CORPUS — SUMMARY ══════\n")
cat(sprintf("Total documents: %d\n\n", nrow(merged)))
print(as.data.frame(merged |> count(tier, hospital_name) |> arrange(tier, hospital_name)), row.names = FALSE)
#print(merged |> count(tier, hospital_name) |> arrange(tier, hospital_name), n = Inf)
cat(sprintf("\nTotal hospitals represented: %d\n", n_distinct(merged$fac)))
cat("Documents by tier:\n")
print(merged |> count(tier))