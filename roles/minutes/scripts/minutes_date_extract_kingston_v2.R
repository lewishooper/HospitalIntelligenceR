# minutes_date_extract_kingston_v2.R
# roles/minutes/scripts/minutes_date_extract_kingston_v2.R
#
# PURPOSE: Re-run internal date extraction for FAC 978 (Kingston Health
# Sciences Centre) against minutes_body_text, the boundary-corrected column
# produced by minutes_extract_kingston_boundary.R. The prior date-extraction
# pass (minutes_date_extract_kingston.R) ran against uncorrected full_text
# and produced 2 outright failures plus 5 filename/extracted mismatches
# traced to front-matter contamination — see PROJECT_STATE.md, FAC 978
# section, "the boundary-contamination discovery."
#
# WHY A SEPARATE SCRIPT, NOT A RE-RUN OF minutes_date_finalize.R:
# Kingston is current-corpus only — it has no legacy_date fallback, and its
# input file (minutes_kingston_boundary_trimmed.rds) is not yet folded into
# minutes_merged_corpus.rds. Running it through minutes_date_finalize.R as-is
# would extract from full_text (wrong column) and would need to wait for a
# merge that itself depends on this step. This script applies the identical
# finalize_dates(has_legacy = FALSE) logic from minutes_date_finalize.R,
# scoped to Kingston, against the correct column.
#
# THREE THINGS THIS SCRIPT CHECKS, PER PROJECT_STATE.md "Next Session":
#   1. Extraction runs clean against minutes_body_text (was: full_text).
#   2. 2022-06-21_board_minutes.pdf resolves to meeting_date = 2021-06-21,
#      date_source = "extracted", with filename_date = 2022-06-21 sitting
#      alongside as an audit-only mismatch (the filename year is wrong;
#      content confirms 2021 per manual review). This is expected to
#      self-correct via the standing hierarchy, not via an override — this
#      script CONFIRMS that rather than assuming it.
#   3. Whether the June 21, 2021 three-meeting stack (Regular Board Meeting,
#      AGM, Special Board Meeting) is fully present. Pre-meeting and AGM were
#      confirmed captured during manual review; the post-meeting's presence
#      is checked here by listing every document dated 2021-06-21 for
#      manual confirmation against KHSC's own agenda — this script cannot
#      determine on its own whether a genuinely absent document was ever
#      scraped, only surface what dated to that day.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
source("core/date_extract.R")
init_logger(role = "minutes")

INPUT_FILE  <- "roles/minutes/outputs/minutes_kingston_boundary_trimmed.rds"
OUTPUT_FILE <- "roles/minutes/outputs/minutes_kingston_dated.rds"

WINDOW_TIGHT <- 300
WINDOW_WIDE  <- 600

stopifnot(file.exists(INPUT_FILE))

# ═══════════════════════════════════════════════════════════════════════════
# 1. LOAD AND EXTRACT — against minutes_body_text, not full_text
# ═══════════════════════════════════════════════════════════════════════════

kingston <- readRDS(INPUT_FILE) |> mutate(fac = as.character(fac))

log_info(sprintf("Kingston boundary-trimmed corpus loaded: %d documents", nrow(kingston)))

stopifnot(
  "minutes_body_text column not found — is this the boundary-trimmed file?" =
    "minutes_body_text" %in% names(kingston)
)

# No silent fallback: an empty/NA body text is a real problem to surface, not
# paper over by extracting from full_text instead.
n_empty_body <- sum(is.na(kingston$minutes_body_text) | !nzchar(kingston$minutes_body_text))
if (n_empty_body > 0) {
  cat(sprintf("\n⚠ %d document(s) have empty/NA minutes_body_text. Inspect before proceeding:\n",
              n_empty_body))
  print(as.data.frame(
    kingston |>
      filter(is.na(minutes_body_text) | !nzchar(minutes_body_text)) |>
      select(fac, filename)
  ), row.names = FALSE)
  stop("Halting — empty minutes_body_text must be resolved, not silently skipped.")
}

log_info("Extracting internal meeting dates from minutes_body_text...")
kg_dates <- extract_meeting_dates(kingston$minutes_body_text,
                                   window_tight = WINDOW_TIGHT,
                                   window_wide  = WINDOW_WIDE)

kingston_dated <- bind_cols(kingston, kg_dates) |>
  mutate(
    # Parsed for AUDIT ONLY. Never promoted into meeting_date.
    filename_date = suppressWarnings(as.Date(str_extract(filename, "\\d{4}-\\d{2}-\\d{2}")))
  )

log_info(sprintf("Kingston: dates found %d / %d",
                 sum(!kingston_dated$no_date_detected), nrow(kingston_dated)))

# ═══════════════════════════════════════════════════════════════════════════
# 2. FINALIZE — identical logic to minutes_date_finalize.R's finalize_dates(),
#    has_legacy = FALSE (Kingston's current-corpus documents have no
#    legacy_date to fall back on; a failed extraction goes to "none").
# ═══════════════════════════════════════════════════════════════════════════

kingston_final <- kingston_dated |>
  mutate(
    meeting_date = if_else(!no_date_detected, extracted_date, as.Date(NA)),
    date_source  = case_when(
      !no_date_detected & labelled_date ~ "extracted_labelled",
      !no_date_detected                 ~ "extracted",
      TRUE                              ~ "none"
    ),
    dedup_eligible = !is.na(meeting_date)
  )

# ═══════════════════════════════════════════════════════════════════════════
# 3. REPORT
# ═══════════════════════════════════════════════════════════════════════════

cat(sprintf("\n══════ KINGSTON (FAC 978) — %d documents ══════\n\n", nrow(kingston_final)))

cat("date_source:\n")
print(as.data.frame(
  kingston_final |> count(date_source, name = "n_docs") |>
    mutate(pct = round(100 * n_docs / nrow(kingston_final), 1)) |>
    arrange(desc(n_docs))
), row.names = FALSE)

cat(sprintf("\ndedup eligible : %d / %d (%.1f%%)\n",
            sum(kingston_final$dedup_eligible), nrow(kingston_final),
            100 * mean(kingston_final$dedup_eligible)))

dated <- kingston_final |> filter(!is.na(meeting_date))
if (nrow(dated) > 0) {
  cat(sprintf("date range     : %s to %s\n", min(dated$meeting_date), max(dated$meeting_date)))
}

# Sanity: no meeting in the future.
future <- kingston_final |> filter(!is.na(meeting_date), meeting_date > Sys.Date())
if (nrow(future) > 0) {
  cat(sprintf("\n⚠ %d document(s) dated in the FUTURE — inspect:\n", nrow(future)))
  print(as.data.frame(future |> select(fac, filename, meeting_date)), row.names = FALSE)
}

# ── Check 2: the 2022-06-21 filename-year mismatch ──────────────────────────
cat("\n══════ CHECK 2 — 2022-06-21_board_minutes.pdf filename-year mismatch ══════\n\n")
target <- kingston_final |> filter(str_detect(filename, fixed("2022-06-21_board_minutes")))
if (nrow(target) == 0) {
  cat("⚠ No document matching '2022-06-21_board_minutes' found by filename — check the filename hasn't changed.\n")
} else {
  print(as.data.frame(
    target |> select(filename, meeting_date, date_source, filename_date,
                      date_confidence, date_matched_string)
  ), row.names = FALSE)
  ok <- all(target$meeting_date == as.Date("2021-06-21"), na.rm = TRUE) &&
        all(target$date_source == "extracted", na.rm = TRUE)
  if (ok) {
    cat("\n✓ Self-corrected as expected: meeting_date = 2021-06-21, date_source = 'extracted',\n")
    cat("  filename_date = 2022-06-21 retained as an audit-only mismatch.\n")
  } else {
    cat("\n⚠ Did NOT self-correct as expected. This needs a manual override in\n")
    cat("  minutes_date_overrides.csv, not a silent pass — inspect date_matched_string above.\n")
  }
}

# ── Check 3: everything dated to 2021-06-21 — is the post-meeting present? ──
cat("\n══════ CHECK 3 — documents dated 2021-06-21 (three-meeting stack) ══════\n\n")
stack <- kingston_final |> filter(meeting_date == as.Date("2021-06-21"))
if (nrow(stack) == 0) {
  cat("⚠ No documents dated 2021-06-21 at all — the whole stack may still be misdated. Inspect Check 2 first.\n")
} else {
  print(as.data.frame(
    stack |> select(filename, meeting_date, date_source, date_confidence)
  ), row.names = FALSE)
  cat(sprintf("\n%d document(s) dated to this day. KHSC's own agenda lists three: Regular Board\n", nrow(stack)))
  cat("Meeting, AGM, Special Board Meeting. Manually confirm each filename above against\n")
  cat("that agenda — this script can only report what dated here, not what's missing entirely\n")
  cat("from the scrape. If only 2 appear, the post-meeting is still absent from the corpus.\n")
}

# ═══════════════════════════════════════════════════════════════════════════
# 4. SAVE
# ═══════════════════════════════════════════════════════════════════════════

saveRDS(kingston_final, OUTPUT_FILE)
log_info(sprintf("Kingston finalized: %d documents -> %s", nrow(kingston_final), OUTPUT_FILE))

cat("\n══════ NEXT ══════\n")
cat("1. Confirm the two ⚠ checks above (if any fired) before proceeding.\n")
cat("2. Review the legacy corpus's 23 existing FAC 978 documents against this dated set —\n")
cat("   the legacy/current overlap window (2011-05-18 to 2022-12-15) means some of Kingston's\n")
cat("   2019-2022 current-corpus documents likely have a legacy-side match.\n")
cat("3. Dedup Kingston: block on fac + meeting_date, apply the same guard-first resolver used\n")
cat("   for the rest of the corpus (keep-all on >=2 distinct meeting kinds/times, collapse on\n")
cat("   positive same-meeting evidence, review otherwise). Legacy wins on balanced cross-corpus\n")
cat("   pairs, per the standing rule.\n")
cat("4. Only then merge into minutes_merged_corpus.rds / minutes_dedup_final.rds — this needs a\n")
cat("   new 'minutesonly' tier branch added to minutes_merge_corpus.R, which currently only\n")
cat("   handles prescreen/summary/remainder.\n\n")
