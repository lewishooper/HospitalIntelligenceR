# ==============================================================================
# minutes_verify_state.R
# ------------------------------------------------------------------------------
# MORNING STATE CHECK. Confirms the current corpus is in the expected state
# after the manual-date ingest and ALL date-override corrections, regardless of
# the order they were run (the operations touch disjoint document sets, so order
# does not affect the end state).
#
# READ-ONLY. Writes nothing. Runs every check, then prints a PASS/FAIL summary.
# A FAIL tells you which step did not land, so you know what to run.
#
# Expected end state of minutes_current_dated.rds:
#   rows            : 2064 (unchanged)
#   date_source     : manual = 81, none = 0 (every document now dated),
#                     manual_corrected = however many rows are in the override
#                     table (NOT a hardcoded number — see below)
#   dedup_eligible  : equal to the number of dated documents (currently all 2064)
#   FAC 940 / 2020-02-06_board_minutes.pdf : meeting_date 2020-02-06,
#                     date_source manual_corrected, dedup_eligible TRUE
#   FAC 940 @ 2019-12-05 : exactly 1 doc (the false collision resolved)
#   FAC 889 & 928 : formerly undated, now manual_corrected and dedup-eligible
#
# WHY SEVERAL CHECKS ARE RELATIONAL RATHER THAN HARDCODED
#   A verifier that hardcodes a count fails every time a legitimate correction
#   is made, which trains the reader to ignore a red line — the worst possible
#   outcome for a check. Where a real invariant exists, state the invariant:
#     - checks 3 / 4 : the corpus reflects EXACTLY the overrides on file, and
#                      each override landed on the document named in the table
#                      carrying the date recorded there. Count agreement alone
#                      would pass even if an override hit the wrong row, which
#                      is precisely the silent-wrong-date failure the override
#                      mechanism exists to prevent.
#     - check 5      : no document is left undated at all.
#     - check 6      : a document is dedup-eligible IF AND ONLY IF it has a
#                      meeting_date. This catches both dangerous asymmetries —
#                      an eligible document with no date (blocks on NA) and a
#                      dated document held out of the key (invisible to the
#                      resolver).
#   Checks 1, 2, 7, 8, 9 and 10 stay concrete because they pin named facts that
#   should not move without a deliberate decision.
# ==============================================================================

rm(list = ls())

library(dplyr)

PROJECT_ROOT  <- "E:/HospitalIntelligenceR"
CURRENT_PATH  <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_current_dated.rds")
OVERRIDE_PATH <- file.path(PROJECT_ROOT, "analysis/data/minutes_date_overrides.csv")

stopifnot(file.exists(CURRENT_PATH))
stopifnot(file.exists(OVERRIDE_PATH))

cur <- readRDS(CURRENT_PATH) |> mutate(fac = as.character(fac))
ov  <- read.csv(OVERRIDE_PATH, colClasses = "character", stringsAsFactors = FALSE)

# The override table is a curated human-labour asset. If its schema is not what
# we expect, every downstream check is meaningless — halt rather than guess.
stopifnot(all(c("fac", "filename", "corrected_date") %in% names(ov)))

results <- list()
check <- function(name, ok, detail = "") {
  results[[length(results) + 1]] <<- tibble(check = name, result = if (ok) "PASS" else "FAIL",
                                            detail = detail)
}

# --- report the full picture first ---
cat("\n══════ CURRENT CORPUS — date_source ══════\n")
ds <- cur |> count(date_source, name = "n") |> arrange(desc(n))
print(as.data.frame(ds))
cat(sprintf("\nrows: %d | dated: %d | dedup_eligible: %d\n",
            nrow(cur), sum(!is.na(cur$meeting_date)), sum(cur$dedup_eligible)))

cat("\n══════ OVERRIDE TABLE ON FILE ══════\n")
print(as.data.frame(ov |> select(fac, filename, corrected_date)))

get_n <- function(src) { v <- ds$n[ds$date_source == src]; if (length(v) == 0) 0L else v }


# --- CHECK 1 — row count unchanged ---
check("rows == 2064", nrow(cur) == 2064, sprintf("actual %d", nrow(cur)))


# --- CHECK 2 — ingest landed: 81 manual ---
check("manual == 81 (ingest landed)", get_n("manual") == 81,
      sprintf("actual %d — if 0, run minutes_ingest_manual_dates.R", get_n("manual")))


# --- CHECK 3 — every override on file has landed in the corpus ---
mc   <- cur |> filter(date_source == "manual_corrected")
n_ov <- nrow(ov)
n_mc <- nrow(mc)
check("manual_corrected == override rows", n_mc == n_ov,
      sprintf("csv rows %d, corpus %d — if fewer, run minutes_apply_date_overrides.R",
              n_ov, n_mc))


# --- CHECK 4 — the overridden documents are the RIGHT documents ---
# Match on fac + filename, then confirm the date applied is the date on file,
# and that the corrected document actually reaches the blocking key.
joined <- ov |>
  select(fac, filename, corrected_date) |>
  left_join(mc |> select(fac, filename, meeting_date, dedup_eligible),
            by = c("fac", "filename"))

n_missing    <- sum(is.na(joined$meeting_date))
n_mismatch   <- sum(!is.na(joined$meeting_date) &
                      as.character(joined$meeting_date) != joined$corrected_date)
n_ineligible <- sum(!is.na(joined$meeting_date) &
                      (is.na(joined$dedup_eligible) | !joined$dedup_eligible))

check("override fac+filename+date all match",
      n_missing == 0 && n_mismatch == 0 && n_ineligible == 0,
      sprintf("%d unmatched, %d date mismatch(es), %d not dedup_eligible",
              n_missing, n_mismatch, n_ineligible))

# If check 4 fails, name the offending rows — a count alone does not tell you
# what to fix.
if (n_missing > 0 || n_mismatch > 0 || n_ineligible > 0) {
  cat("\n--- OVERRIDE ROWS NEEDING ATTENTION ---\n")
  print(as.data.frame(
    joined |>
      filter(is.na(meeting_date) |
               as.character(meeting_date) != corrected_date |
               is.na(dedup_eligible) | !dedup_eligible)
  ))
}


# --- CHECK 5 — no document is left undated ---
# Was "none == 2" while FAC 889/928 were unresolved. Both now carry manual
# overrides, so the corpus should hold no undated documents at all.
check("none == 0 (all docs dated)", get_n("none") == 0,
      sprintf("actual %d — any remaining need rows in minutes_date_overrides.csv",
              get_n("none")))


# --- CHECK 6 — eligibility is exactly the dated set ---
n_dated        <- sum(!is.na(cur$meeting_date))
n_elig         <- sum(cur$dedup_eligible)
n_elig_nodate  <- sum(cur$dedup_eligible & is.na(cur$meeting_date))
n_dated_inelig <- sum(!is.na(cur$meeting_date) & !cur$dedup_eligible)

check("dedup_eligible == dated docs",
      n_elig == n_dated && n_elig_nodate == 0 && n_dated_inelig == 0,
      sprintf("eligible %d, dated %d, eligible-but-undated %d, dated-but-ineligible %d",
              n_elig, n_dated, n_elig_nodate, n_dated_inelig))


# --- CHECK 7 — the 940 correction is present and correct ---
row940 <- cur |> filter(fac == "940", filename == "2020-02-06_board_minutes.pdf")
ok940 <- nrow(row940) == 1 &&
  !is.na(row940$meeting_date) && row940$meeting_date == as.Date("2020-02-06") &&
  row940$date_source == "manual_corrected" && isTRUE(row940$dedup_eligible)
check("FAC 940 / 2020-02-06 corrected", ok940,
      if (nrow(row940) == 1)
        sprintf("date=%s source=%s eligible=%s",
                as.character(row940$meeting_date), row940$date_source, row940$dedup_eligible)
      else sprintf("matched %d rows (expected 1)", nrow(row940)))


# --- CHECK 8 — the false 940 collision is resolved ---
n940_dec <- cur |> filter(fac == "940", meeting_date == as.Date("2019-12-05"), dedup_eligible) |> nrow()
check("FAC 940 @ 2019-12-05 == 1 doc", n940_dec == 1,
      sprintf("actual %d (was 2 before the correction)", n940_dec))


# --- CHECK 9 — the two formerly-undated docs were resolved, not lost ---
# Replaces the old "none docs are FAC 889 & 928". Those two were the reason that
# check existed; it now confirms they were dated and reached the blocking key.
resolved <- cur |> filter(fac %in% c("889", "928"), date_source == "manual_corrected")
ok_resolved <- nrow(resolved) == 2 &&
  all(!is.na(resolved$meeting_date)) &&
  all(resolved$dedup_eligible)
check("FAC 889 & 928 dated and eligible", ok_resolved,
      if (nrow(resolved) == 2)
        sprintf("dates %s; eligible %s",
                paste(as.character(resolved$meeting_date), collapse = ", "),
                paste(resolved$dedup_eligible, collapse = ", "))
      else sprintf("matched %d rows (expected 2)", nrow(resolved)))


# --- CHECK 10 — a backup exists (evidence a write ran) ---
backups <- list.files(dirname(CURRENT_PATH), pattern = "minutes_current_dated_backup_.*\\.rds$")
check("corpus backup(s) present", length(backups) >= 1,
      sprintf("%d backup file(s)", length(backups)))


# --- SUMMARY ---
summary <- bind_rows(results)
cat("\n══════ VERIFICATION SUMMARY ══════\n")
print(as.data.frame(summary), right = FALSE)

n_fail <- sum(summary$result == "FAIL")
if (n_fail == 0) {
  cat("\nALL CHECKS PASS. Corpus is in the expected state. Safe to proceed to the dedup resolver.\n")
} else {
  cat(sprintf("\n%d CHECK(S) FAILED. See detail above — the detail names the script to run.\n", n_fail))
  cat("Backups exist for rollback if needed: restore a *_backup_*.rds over minutes_current_dated.rds.\n")
}