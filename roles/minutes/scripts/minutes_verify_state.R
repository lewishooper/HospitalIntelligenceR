# ==============================================================================
# minutes_verify_state.R
# ------------------------------------------------------------------------------
# MORNING STATE CHECK. Confirms the current corpus is in the expected state
# after BOTH the manual-date ingest and the date-override correction, regardless
# of the order they were run (the two operations touch disjoint document sets,
# so order does not affect the end state).
#
# READ-ONLY. Writes nothing. Runs every check, then prints a PASS/FAIL summary.
# A FAIL tells you which step did not land, so you know what to run.
#
# Expected end state of minutes_current_dated.rds:
#   rows            : 2064 (unchanged)
#   date_source     : manual = 81, manual_corrected = 1, none = 2
#   dedup_eligible  : 2062 (all but the 2 none)
#   FAC 940 / 2020-02-06_board_minutes.pdf : meeting_date 2020-02-06,
#                     date_source manual_corrected, dedup_eligible TRUE
#   FAC 940 @ 2019-12-05 : exactly 1 doc (the false collision resolved)
#   the 2 none docs : FAC 889 and 928
# ==============================================================================

rm(list = ls())

library(dplyr)

PROJECT_ROOT <- "E:/HospitalIntelligenceR"
CURRENT_PATH <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_current_dated.rds")

stopifnot(file.exists(CURRENT_PATH))
cur <- readRDS(CURRENT_PATH) |> mutate(fac = as.character(fac))

results <- list()
check <- function(name, ok, detail = "") {
  results[[length(results) + 1]] <<- tibble(check = name, result = if (ok) "PASS" else "FAIL",
                                             detail = detail)
}

# --- report the full picture first ---
cat("\n══════ CURRENT CORPUS — date_source ══════\n")
ds <- cur |> count(date_source, name = "n") |> arrange(desc(n))
print(as.data.frame(ds))
cat(sprintf("\nrows: %d | dedup_eligible: %d\n", nrow(cur), sum(cur$dedup_eligible)))

get_n <- function(src) { v <- ds$n[ds$date_source == src]; if (length(v) == 0) 0L else v }

# --- CHECK 1 — row count unchanged ---
check("rows == 2064", nrow(cur) == 2064, sprintf("actual %d", nrow(cur)))

# --- CHECK 2 — ingest landed: 81 manual ---
check("manual == 81 (ingest landed)", get_n("manual") == 81,
      sprintf("actual %d — if 0, run minutes_ingest_manual_dates.R", get_n("manual")))

# --- CHECK 3 — override landed: 1 manual_corrected ---
check("manual_corrected == 1 (override landed)", get_n("manual_corrected") == 1,
      sprintf("actual %d — if 0, run minutes_apply_date_overrides.R", get_n("manual_corrected")))

# --- CHECK 4 — only 2 remain undated ---
check("none == 2", get_n("none") == 2, sprintf("actual %d", get_n("none")))

# --- CHECK 5 — dedup_eligible == 2062 ---
check("dedup_eligible == 2062", sum(cur$dedup_eligible) == 2062,
      sprintf("actual %d", sum(cur$dedup_eligible)))

# --- CHECK 6 — the 940 correction is present and correct ---
row940 <- cur |> filter(fac == "940", filename == "2020-02-06_board_minutes.pdf")
ok940 <- nrow(row940) == 1 &&
         !is.na(row940$meeting_date) && row940$meeting_date == as.Date("2020-02-06") &&
         row940$date_source == "manual_corrected" && isTRUE(row940$dedup_eligible)
check("FAC 940 / 2020-02-06 corrected", ok940,
      if (nrow(row940) == 1)
        sprintf("date=%s source=%s eligible=%s",
                as.character(row940$meeting_date), row940$date_source, row940$dedup_eligible)
      else sprintf("matched %d rows (expected 1)", nrow(row940)))

# --- CHECK 7 — the false 940 collision is resolved ---
n940_dec <- cur |> filter(fac == "940", meeting_date == as.Date("2019-12-05"), dedup_eligible) |> nrow()
check("FAC 940 @ 2019-12-05 == 1 doc", n940_dec == 1,
      sprintf("actual %d (was 2 before the correction)", n940_dec))

# --- CHECK 8 — the 2 undated are the known blanks (889, 928) ---
none_facs <- cur |> filter(date_source == "none") |> pull(fac) |> sort()
check("none docs are FAC 889 & 928", identical(none_facs, c("889", "928")),
      sprintf("actual: %s", paste(none_facs, collapse = ", ")))

# --- CHECK 9 — a backup exists (evidence a write ran) ---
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
