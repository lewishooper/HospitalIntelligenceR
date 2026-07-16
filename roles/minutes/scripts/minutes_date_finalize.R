# minutes_date_finalize.R
# roles/minutes/scripts/minutes_date_finalize.R
#
# PURPOSE: produce the single authoritative meeting_date column on BOTH corpora.
# This is the column dedup blocks on and the column that places a document in
# history. Everything in the board minutes pipeline downstream of here depends
# on it.
#
# SOURCE HIERARCHY — and why the filename is NOT in it:
#
#   1. extracted_date  — the document's own text. The document knows what
#                        meeting it is. Ask the document.
#   2. legacy_date     — hand-touched by the original project. Not ground truth
#                        (it is wrong for 723, 661, 946, 935, 596, 837 and for 2
#                        of 888's documents), but it agrees with the extractor
#                        95.9% of the time and it is the only fallback the legacy
#                        corpus has. Good enough when nothing can be extracted.
#   3. NOTHING.        — no date, flagged, excluded from dedup blocking.
#
#   THE FILENAME DATE IS DELIBERATELY NOT A FALLBACK. It is date-filed or
#   date-approved depending on the hospital, with 17% coverage in legacy. A date
#   that is wrong by a month does not merely fail to match its duplicate — it
#   blocks against the WRONG MEETING, silently. A WRONG DATE IS WORSE THAN NO
#   DATE: no date is visible, a wrong one is not. filename_date is retained as an
#   AUDIT column and never promoted into meeting_date.
#
# date_source values:
#   "extracted"          — normal extraction (patterns A-D, tight or wide window)
#   "extracted_labelled" — PASS 0, stamped board-portal minutes (FAC 888). The
#                          document labels its own meeting date ("Date: Tuesday,
#                          January 25, 2022") and we take the labelled one.
#   "legacy"             — nothing extractable; legacy_date used. Legacy only.
#   "none"               — no date. NA. Excluded from dedup blocking.
#
# Prerequisites: core/date_extract.R is v6; minutes_date_validate_legacy.R has
# been run (produces minutes_legacy_dated.rds).
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
source("core/date_extract.R")
init_logger(role = "minutes")

LEGACY_IN   <- "roles/minutes/outputs/minutes_legacy_dated.rds"
CURRENT_IN  <- "roles/minutes/outputs/minutes_merged_corpus.rds"

LEGACY_OUT  <- "roles/minutes/outputs/minutes_legacy_final.rds"
CURRENT_OUT <- "roles/minutes/outputs/minutes_current_dated.rds"
NODATE_OUT  <- "roles/minutes/outputs/current_date_not_found.rds"

WINDOW_TIGHT <- 300
WINDOW_WIDE  <- 600

stopifnot(file.exists(LEGACY_IN), file.exists(CURRENT_IN))

# ═══════════════════════════════════════════════════════════════════════════
# 1. CURRENT CORPUS — run the extractor (first time it has seen this corpus)
# ═══════════════════════════════════════════════════════════════════════════

current <- readRDS(CURRENT_IN) |> mutate(fac = as.character(fac))
log_info(sprintf("Current corpus loaded: %d documents", nrow(current)))

log_info("Extracting internal meeting dates from the current corpus...")
cur_dates <- extract_meeting_dates(current$full_text,
                                   window_tight = WINDOW_TIGHT,
                                   window_wide  = WINDOW_WIDE)

current_dated <- bind_cols(current, cur_dates) |>
  mutate(
    # Parsed for AUDIT ONLY. Never promoted into meeting_date. See the header.
    filename_date = suppressWarnings(as.Date(str_extract(filename, "\\d{4}-\\d{2}-\\d{2}")))
  )

log_info(sprintf("Current corpus: dates found %d / %d",
                 sum(!current_dated$no_date_detected), nrow(current_dated)))

# ═══════════════════════════════════════════════════════════════════════════
# 2. FINALIZE — meeting_date + date_source, applied identically to both corpora
# ═══════════════════════════════════════════════════════════════════════════

#' Build the authoritative date column.
#'
#' has_legacy = FALSE for the current corpus, which has no legacy_date to fall
#' back on. Those documents go to "none" rather than to the filename.
finalize_dates <- function(df, has_legacy) {
  fallback <- if (has_legacy) df$legacy_date else as.Date(rep(NA, nrow(df)))

  df |>
    mutate(
      meeting_date = case_when(
        !no_date_detected                        ~ extracted_date,
        has_legacy & !is.na(fallback)            ~ fallback,
        TRUE                                     ~ as.Date(NA)
      ),
      date_source = case_when(
        !no_date_detected & labelled_date        ~ "extracted_labelled",
        !no_date_detected                        ~ "extracted",
        has_legacy & !is.na(fallback)            ~ "legacy",
        TRUE                                     ~ "none"
      ),
      # The dedup gate. Blocking on a date we are not sure of is worse than not
      # blocking at all — it would match the document to the WRONG meeting.
      dedup_eligible = !is.na(meeting_date)
    )
}

legacy_final  <- readRDS(LEGACY_IN) |>
  mutate(fac = as.character(fac)) |>
  finalize_dates(has_legacy = TRUE)

current_final <- current_dated |>
  finalize_dates(has_legacy = FALSE)

# ═══════════════════════════════════════════════════════════════════════════
# 3. REPORT
# ═══════════════════════════════════════════════════════════════════════════

report <- function(df, label) {
  cat(sprintf("\n══════ %s — %s documents ══════\n\n", label,
              format(nrow(df), big.mark = ",")))

  cat("date_source:\n")
  print(as.data.frame(
    df |> count(date_source, name = "n_docs") |>
      mutate(pct = round(100 * n_docs / nrow(df), 1)) |>
      arrange(desc(n_docs))
  ), row.names = FALSE)

  cat(sprintf("\ndedup eligible : %s / %s (%.1f%%)\n",
              format(sum(df$dedup_eligible), big.mark = ","),
              format(nrow(df), big.mark = ","),
              100 * mean(df$dedup_eligible)))

  dated <- df |> filter(!is.na(meeting_date))
  cat(sprintf("date range     : %s to %s\n",
              min(dated$meeting_date), max(dated$meeting_date)))

  # Sanity: a meeting cannot be in the future. If this fires, a year was misread.
  future <- df |> filter(!is.na(meeting_date), meeting_date > Sys.Date())
  if (nrow(future) > 0) {
    cat(sprintf("\n⚠ %d document(s) dated in the FUTURE — year misread. Inspect:\n",
                nrow(future)))
    print(as.data.frame(future |> count(fac, name = "n_docs")), row.names = FALSE)
  }

  # Sanity: the stamped rule should fire on 888 and nowhere else.
  st <- df |> filter(stamped_doc)
  if (nrow(st) > 0) {
    cat(sprintf("\nstamped documents (PASS 0 signature): %d\n", nrow(st)))
    print(as.data.frame(
      st |> count(fac, labelled_date, name = "n_docs")
    ), row.names = FALSE)
    if (any(!st$labelled_date)) {
      cat("⚠ Stamped documents where PASS 0 found NO labelled date — inspect these.\n")
    }
  }

  cat("\nmeeting_date by year:\n")
  print(as.data.frame(
    dated |> mutate(yr = format(meeting_date, "%Y")) |>
      count(yr, name = "n_docs")
  ), row.names = FALSE)
}

report(legacy_final,  "LEGACY")
report(current_final, "CURRENT")

# ── The undated documents in the current corpus. These are the cost of refusing
#    the filename fallback, and they should be visible, not buried.
nodate <- current_final |> filter(date_source == "none")

if (nrow(nodate) > 0) {
  cat(sprintf("\n══════ CURRENT — NO DATE (%d documents) ══════\n\n", nrow(nodate)))
  cat("These carry NO meeting_date and are EXCLUDED from dedup blocking.\n")
  cat("They are not guessed at from the filename. See the header.\n\n")
  print(as.data.frame(
    nodate |> count(fac, hospital_name, name = "n_docs") |> arrange(desc(n_docs))
  ), row.names = FALSE)

  # How many COULD have had a filename date? Quantifies exactly what we gave up.
  n_fn <- sum(!is.na(nodate$filename_date))
  cat(sprintf("\n%d of these %d have a parseable filename date that we are declining to use.\n",
              n_fn, nrow(nodate)))
  cat("If any turn out to matter, they are recoverable — filename_date is retained.\n")

  nodate_out <- nodate |>
    mutate(opening_600 = str_trim(str_replace_all(substr(full_text, 1, 600), "\\s+", " "))) |>
    select(fac, hospital_name, filename, local_path, tier,
           filename_date, opening_600)
  saveRDS(nodate_out, NODATE_OUT)
  cat(sprintf("\nWritten: %s\n", NODATE_OUT))
}

# ═══════════════════════════════════════════════════════════════════════════
# 4. SAVE
# ═══════════════════════════════════════════════════════════════════════════

saveRDS(legacy_final,  LEGACY_OUT)
saveRDS(current_final, CURRENT_OUT)

log_info(sprintf("Legacy finalized:  %d documents -> %s", nrow(legacy_final),  LEGACY_OUT))
log_info(sprintf("Current finalized: %d documents -> %s", nrow(current_final), CURRENT_OUT))

cat("\n══════ NEXT ══════\n")
cat("Both corpora now carry meeting_date + date_source + dedup_eligible.\n")
cat("1. Re-check the 995 -> 981 collision test. The first check keyed on\n")
cat("   legacy_date, which we now know is unreliable. Re-run it on meeting_date.\n")
cat("2. Dedup: block on fac + meeting_date, confirm by fuzzy similarity on the\n")
cat("   normalized opening region. dedup_eligible == FALSE documents sit it out.\n\n")
