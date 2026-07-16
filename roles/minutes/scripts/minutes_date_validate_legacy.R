# minutes_date_validate_legacy.R  (v2)
# Validate core/date_extract.R (v5) against the legacy corpus, where a provisional
# ground-truth date (legacy_date) already exists.
#
# WHY LEGACY FIRST: this is the whole point of doing the legacy piece before the
# current corpus. Legacy has a date derived from the opening string by an earlier
# script. Running a NEW extractor over the legacy TEXT and comparing to that
# recorded date does double duty:
#
#   AGREE    -> validates the extractor AND confirms the legacy date.
#   DISAGREE -> one of them is wrong. Inspect. This is the AUDIT of the legacy
#               dating we wanted, since the original script was inelegant and its
#               correctness was never certain.
#
# ⚠ legacy_date IS NOT GROUND TRUTH. The FAC 661 (Cambridge) investigation
# CONFIRMED BY FILE REVIEW that the old method was WRONG for that hospital. So a
# FALLING agreement rate can mean the extractor got BETTER, not worse. Read the
# per-FAC breakdown and the disagreement shape — never the headline rate alone.
#
# ⚠ THE TIEBREAK IS THIN. Only 298 of 1,739 legacy docs (17%) have a parseable
# filename date at all, so the tiebreak rests on ~35 documents. Directional
# evidence only. Filename dates are also KNOWN SUSPECT in their own right (date
# filed vs date approved vs date of meeting, varying by hospital).
#
# ⚠ OPEN: FAC 888 (New Liskeard). Its extracted dates run consistently ~63-98 days
# LATER than legacy — the OPPOSITE direction from 661. Hypothesis: an approval
# stamp near the top of the document. NEEDS FILE REVIEW. 59 documents at stake.
#
# ─────────────────────────────────────────────────────────────────────────────
# NEW IN v2
#   - OUTPUTS ARE .rds DATAFRAMES, not CSV. RStudio mis-parses the CSVs (dates
#     and embedded commas in the text snippets), which made review painful. .rds
#     round-trips types exactly and is the project data standard for anything
#     analytical. Use View() on the loaded object.
#   - Escalation reporting: the v5 extractor tries a 300-char window first and
#     escalates to 600 ONLY if nothing is found. Wide-window hits are flagged and
#     reported separately — they are more exposed to the previous-meeting trap and
#     must stay auditable.
#   - Call signature updated: extract_meeting_dates() no longer takes
#     opening_chars. It takes window_tight / window_wide.
# ─────────────────────────────────────────────────────────────────────────────
#
# Writes an updated legacy file (with extracted_date filled) plus two review
# dataframes. READ-ONLY with respect to minutes_merged_corpus.rds.
#
# Run from: E:/HospitalIntelligenceR (project root)
# Prerequisite: minutes_legacy_stage.R has been run; core/date_extract.R is v5.

rm(list = ls())

library(dplyr)
library(stringr)
library(purrr)

source("core/logger.R")
source("core/date_extract.R")
init_logger(role = "minutes")

LEGACY_FILE   <- "roles/minutes/outputs/minutes_legacy_staged.rds"
OUTPUT_FILE   <- "roles/minutes/outputs/minutes_legacy_dated.rds"
REVIEW_RDS    <- "roles/minutes/outputs/legacy_date_disagreements.rds"
NODATE_RDS    <- "roles/minutes/outputs/legacy_date_not_found.rds"

WINDOW_TIGHT  <- 300   # primary, validated
WINDOW_WIDE   <- 600   # escalation cap. Max observed date position was 219 —
# 600 gives ~3x headroom while staying clear of the agenda
# body where "approval of the minutes of [date]" lives.

stopifnot(file.exists(LEGACY_FILE))
legacy <- readRDS(LEGACY_FILE) |> mutate(fac = as.character(fac))
log_info(sprintf("Legacy staged loaded: %d documents", nrow(legacy)))

# --- RUN THE EXTRACTOR ----------------------------------------------------
log_info(sprintf("Extracting dates (tight = %d, escalate to %d)...",
                 WINDOW_TIGHT, WINDOW_WIDE))
dates <- extract_meeting_dates(legacy$full_text,
                               window_tight = WINDOW_TIGHT,
                               window_wide  = WINDOW_WIDE)

legacy_dated <- legacy |> select(-extracted_date) |> bind_cols(dates)
log_info(sprintf("Extraction complete. Dates found: %d / %d",
                 sum(!legacy_dated$no_date_detected), nrow(legacy_dated)))

# --- 1. DETECTION RATE ----------------------------------------------------
cat("\n══════ DATE EXTRACTOR (v5) — LEGACY VALIDATION ══════\n")
cat("\n--- 1. DETECTION RATE ---\n")
cat(sprintf("Date FOUND:     %d / %d (%.1f%%)\n",
            sum(!legacy_dated$no_date_detected), nrow(legacy_dated),
            100 * sum(!legacy_dated$no_date_detected) / nrow(legacy_dated)))
cat(sprintf("Date NOT found: %d (%.1f%%)\n",
            sum(legacy_dated$no_date_detected),
            100 * sum(legacy_dated$no_date_detected) / nrow(legacy_dated)))
cat("\nBENCHMARKS: v1 (window 1200) found 1,723. v3 (window 300, no escalation)\n")
cat("found 1,700 — a 23-doc regression. v5 should MEET OR BEAT 1,723 while\n")
cat("keeping the ambiguity surface low.\n")

cat("\nBy confidence:\n")
print(as.data.frame(legacy_dated |> count(date_confidence, name = "n_docs") |> arrange(desc(n_docs))))

cat("\nBy pattern:\n")
print(as.data.frame(legacy_dated |> count(date_pattern, name = "n_docs") |> arrange(desc(n_docs))))

# --- 2. ESCALATION REPORT — the v5 question --------------------------------
cat("\n--- 2. ESCALATION (300 -> 600) ---\n")
found <- legacy_dated |> filter(!no_date_detected)
cat(sprintf("Resolved at TIGHT window (300): %d (%.1f%%)\n",
            sum(!found$wide_window), 100 * sum(!found$wide_window) / nrow(found)))
cat(sprintf("Needed the WIDE window (600):   %d (%.1f%%)\n",
            sum(found$wide_window), 100 * sum(found$wide_window) / nrow(found)))
cat(sprintf("Recovered by the FUZZY pass:    %d\n", sum(found$fuzzy_matched)))

if (sum(found$wide_window) > 0) {
  cat("\nWide-window hits by hospital (these are LONG-LETTERHEAD formats):\n")
  print(as.data.frame(
    found |> filter(wide_window) |>
      count(fac, hospital_name, name = "n_docs") |> arrange(desc(n_docs))
  ))
  cat("\nThese are the docs most exposed to the previous-meeting trap. Their\n")
  cat("agreement rate is reported separately below — watch it.\n")
  
  cat("\nPosition of the date in wide-window hits (should sit 300-600):\n")
  ww <- found |> filter(wide_window)
  cat(sprintf("  min: %d | median: %d | max: %d\n",
              min(ww$date_position, na.rm = TRUE),
              as.integer(median(ww$date_position, na.rm = TRUE)),
              max(ww$date_position, na.rm = TRUE)))
}

# --- 3. WHERE DATES LIVE ---------------------------------------------------
cat("\n--- 3. DATE POSITION ---\n")
pos <- found |>
  mutate(bucket = cut(date_position,
                      breaks = c(0, 100, 200, 300, 400, 500, 600),
                      labels = c("1-100", "101-200", "201-300", "301-400",
                                 "401-500", "501-600"),
                      include.lowest = TRUE))
print(as.data.frame(pos |> count(bucket, name = "n_docs")))
cat(sprintf("\nMedian: %d | 95th pct: %d | Max: %d\n",
            as.integer(median(pos$date_position, na.rm = TRUE)),
            as.integer(quantile(pos$date_position, 0.95, na.rm = TRUE)),
            as.integer(max(pos$date_position, na.rm = TRUE))))

# --- 4. AMBIGUITY ----------------------------------------------------------
multi <- legacy_dated |> filter(n_dates_in_opening > 1)
cat(sprintf("\n--- 4. AMBIGUITY ---\nDocs with >1 candidate date: %d (%.1f%%)\n",
            nrow(multi), 100 * nrow(multi) / nrow(legacy_dated)))
cat("BENCHMARK: 30.3% at window 1200; 11.4% at window 300. Lower is safer.\n")

# --- 5. CORE VALIDATION ----------------------------------------------------
cat("\n--- 5. EXTRACTED vs LEGACY_DATE ---\n")
comp <- legacy_dated |>
  filter(!no_date_detected, !is.na(legacy_date)) |>
  mutate(agrees = extracted_date == legacy_date,
         diff_days = as.integer(extracted_date - legacy_date))

n_agree <- sum(comp$agrees, na.rm = TRUE)
cat(sprintf("Comparable docs: %d\n", nrow(comp)))
cat(sprintf("  AGREE:    %d (%.1f%%)\n", n_agree, 100 * n_agree / nrow(comp)))
cat(sprintf("  DISAGREE: %d (%.1f%%)\n", nrow(comp) - n_agree,
            100 * (nrow(comp) - n_agree) / nrow(comp)))
cat("\n⚠ REMINDER: legacy_date is WRONG for FAC 661 (confirmed by file review).\n")
cat("A lower agreement rate may mean a BETTER extractor. Read the shape, not the rate.\n")

cat("\nAgreement by confidence:\n")
print(as.data.frame(
  comp |> group_by(date_confidence) |>
    summarise(n_docs = n(), n_agree = sum(agrees, na.rm = TRUE),
              pct_agree = round(100 * sum(agrees, na.rm = TRUE) / n(), 1),
              .groups = "drop") |> arrange(desc(n_docs))
))

cat("\nAgreement by window used (does escalation cost accuracy?):\n")
print(as.data.frame(
  comp |> group_by(wide_window) |>
    summarise(n_docs = n(), n_agree = sum(agrees, na.rm = TRUE),
              pct_agree = round(100 * sum(agrees, na.rm = TRUE) / n(), 1),
              .groups = "drop")
))
cat("If wide_window = TRUE has a MUCH lower agreement rate, escalation is picking\n")
cat("up the wrong dates and the 600 cap should come down.\n")

# --- 6. DISAGREEMENT SHAPE -------------------------------------------------
dis <- comp |> filter(!agrees)
if (nrow(dis) > 0) {
  cat("\n--- 6. DISAGREEMENT SHAPE ---\n")
  print(as.data.frame(
    dis |>
      mutate(shape = case_when(
        abs(diff_days) <= 2                         ~ "within 2 days (OCR/day misread)",
        diff_days >= 20 & diff_days <= 40           ~ "~1 month LATER",
        diff_days <= -20 & diff_days >= -40         ~ "~1 month EARLIER (previous-meeting trap)",
        abs(diff_days) > 300 & abs(diff_days) < 400 ~ "~1 year off (year misread)",
        TRUE                                        ~ "other"
      )) |> count(shape, name = "n_docs") |> arrange(desc(n_docs))
  ))
  
  cat("\n--- 6b. DISAGREEMENTS BY HOSPITAL (the actionable view) ---\n")
  cat("661 = legacy CONFIRMED WRONG. 888 = OPEN, needs file review.\n\n")
  print(as.data.frame(
    dis |> count(fac, hospital_name, name = "n_disagree") |> arrange(desc(n_disagree))
  ))
  
  dis_out <- dis |>
    mutate(opening_300 = str_trim(str_replace_all(substr(full_text, 1, 300), "\\s+", " "))) |>
    select(legacy_id, fac, hospital_name, legacy_filename,
           legacy_date, filename_date, extracted_date, diff_days,
           date_confidence, date_pattern, date_matched_string, date_position,
           n_dates_in_opening, wide_window, fuzzy_matched, opening_300) |>
    arrange(fac, legacy_date)
  
  saveRDS(dis_out, REVIEW_RDS)
  log_info(sprintf("%d disagreements written: %s", nrow(dis_out), REVIEW_RDS))
  cat(sprintf("\nDisagreements (with opening text) -> %s\n", REVIEW_RDS))
  cat("Load with: dis <- readRDS(\"roles/minutes/outputs/legacy_date_disagreements.rds\"); View(dis)\n")
}

# --- 7. TIEBREAK (thin — 17% coverage) -------------------------------------
if (nrow(dis) > 0) {
  tb <- dis |> filter(!is.na(filename_date))
  if (nrow(tb) > 0) {
    cat(sprintf("\n--- 7. TIEBREAK (only %d of %d disagreements have a filename date) ---\n",
                nrow(tb), nrow(dis)))
    cat(sprintf("  backs the EXTRACTOR: %d (%.1f%%)  -> legacy was wrong\n",
                sum(tb$filename_date == tb$extracted_date),
                100 * sum(tb$filename_date == tb$extracted_date) / nrow(tb)))
    cat(sprintf("  backs LEGACY_DATE:   %d (%.1f%%)  -> extractor was wrong\n",
                sum(tb$filename_date == tb$legacy_date),
                100 * sum(tb$filename_date == tb$legacy_date) / nrow(tb)))
    cat(sprintf("  backs NEITHER:       %d (%.1f%%)\n",
                sum(tb$filename_date != tb$extracted_date & tb$filename_date != tb$legacy_date),
                100 * sum(tb$filename_date != tb$extracted_date & tb$filename_date != tb$legacy_date) / nrow(tb)))
    cat("\nTHIN EVIDENCE: only 17% of legacy has a filename date, and those dates are\n")
    cat("themselves suspect. Directional only — never decisive.\n")
  }
}

# --- 8. NO DATE FOUND ------------------------------------------------------
nodate <- legacy_dated |> filter(no_date_detected)
if (nrow(nodate) > 0) {
  cat("\n--- 8. NO DATE DETECTED ---\n")
  cat(sprintf("%d documents. NOT defaulted to anything — flagged, per project principle.\n",
              nrow(nodate)))
  cat("These survived BOTH windows AND the fuzzy pass. Their format is genuinely\n")
  cat("unusual — inspect them rather than widening the net further.\n\n")
  print(as.data.frame(nodate |> count(fac, hospital_name, name = "n_docs") |> arrange(desc(n_docs))))
  
  nodate_out <- nodate |>
    mutate(opening_600 = str_trim(str_replace_all(substr(full_text, 1, 600), "\\s+", " "))) |>
    select(legacy_id, fac, hospital_name, legacy_filename,
           legacy_date, filename_date, opening_600)
  saveRDS(nodate_out, NODATE_RDS)
  log_info(sprintf("%d no-date docs written: %s", nrow(nodate_out), NODATE_RDS))
  cat(sprintf("\nNo-date docs (with 600-char opening) -> %s\n", NODATE_RDS))
  cat("Load with: nd <- readRDS(\"roles/minutes/outputs/legacy_date_not_found.rds\"); View(nd)\n")
}

# --- SAVE ------------------------------------------------------------------
saveRDS(legacy_dated, OUTPUT_FILE)
log_info(sprintf("Legacy dated corpus written: %d documents to %s",
                 nrow(legacy_dated), OUTPUT_FILE))

cat("\n══════ WHAT TO CHECK ══════\n")
cat("1. Detection >= 1,723 (v1 benchmark). If lower, escalation is not enough.\n")
cat("2. Wide-window agreement rate vs tight. A big gap means 600 is too generous.\n")
cat("3. FAC 888 — still open. Read one 888 doc's opening_300 in the disagreements\n")
cat("   dataframe and decide: approval stamp, or genuine meeting date?\n")
cat("4. Remaining no-date docs — inspect, do not widen.\n")