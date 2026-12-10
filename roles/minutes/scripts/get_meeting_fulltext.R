## get_meeting_fulltext.R
##
## Helper (Aug 31, 2026, per Skip's request): given a meeting_id, return
## the full_text (and other useful metadata) for that meeting from
## minutes_analytical_master.rds.
##
## meeting_id FORMAT: FAC_YYYY-MM-DD, e.g. "952_2021-09-16" -- this is
## exactly step0_batch_run.R's own convention
## (`meeting_id <- paste0(row$fac, "_", meeting_date_val)`), not a new
## format invented for this helper. FAC is zero-padded to 3 digits
## (project convention, see normalize_fac() below, copied from
## step0_batch_run.R's own logic rather than re-derived) -- "905", not
## "5" or "0905".
##
## IMPORTANT, confirmed against the Standing Dedup Design
## (MINUTES_STATE.md): "Same-day AGM stacks are legitimate, not
## duplicates -- keep entirely." That means meeting_id (fac +
## meeting_date) is NOT guaranteed unique -- more than one real, distinct
## document can legitimately share the same fac/date. This helper
## therefore ALWAYS returns every matching row as a data.frame, never
## silently picks one. If more than one match is found, that's printed
## explicitly (not hidden) so it's never mistaken for a bug -- the
## caller must look at all returned rows (distinguish by `filename`/
## `tier`) rather than assume a single result.
##
## Usage:
##   source(file.path(MINUTES_SCRIPTS, "get_meeting_fulltext.R"))
##   docs <- get_meeting_fulltext("952_2021-09-16")
##   cat(docs$full_text[1])

MINUTES_OUTPUTS <- "E:/HospitalIntelligenceR/roles/minutes/outputs"

## Copied verbatim from step0_batch_run.R's normalize_fac() -- not
## re-derived independently, to avoid the exact class of drift bug
## (two files' independent logic for "the same thing" silently
## diverging) that DOMAIN_KEYWORDS/the taxonomy doc hit before.
normalize_fac <- function(x) {
  chr <- trimws(as.character(x))
  is_num <- grepl("^[0-9]+$", chr)
  chr[is_num] <- formatC(as.integer(chr[is_num]), width = 3, flag = "0")
  chr
}

get_meeting_fulltext <- function(meeting_id, master = NULL) {
  parts <- strsplit(meeting_id, "_", fixed = TRUE)[[1]]
  if (length(parts) != 2) {
    stop("\n\nmeeting_id '", meeting_id, "' doesn't match the expected FAC_YYYY-MM-DD format ",
         "(e.g. '952_2021-09-16'). Got ", length(parts), " underscore-separated piece(s), expected 2. ",
         "FAC codes don't contain underscores, so this parser splits on the first underscore only.\n",
         call. = FALSE)
  }
  fac_val <- normalize_fac(parts[1])
  date_val <- parts[2]
  if (!grepl("^\\d{4}-\\d{2}-\\d{2}$", date_val)) {
    stop("\n\nmeeting_id '", meeting_id, "' date portion '", date_val,
         "' isn't YYYY-MM-DD. Check the meeting_id.\n", call. = FALSE)
  }

  if (is.null(master)) {
    master_path <- file.path(MINUTES_OUTPUTS, "minutes_analytical_master.rds")
    if (!file.exists(master_path)) {
      stop("\n\nCannot find expected file:\n  ", master_path, "\n", call. = FALSE)
    }
    master <- readRDS(master_path)
  }

  ## FAC is always character, never numeric (project convention) --
  ## coerce and normalize defensively rather than trust the stored type.
  ## meeting_date is Date-typed in the master (per project convention:
  ## "never iterate a Date-typed column with a base for loop -- it
  ## silently strips the class") -- as.character() on a Date gives ISO
  ## YYYY-MM-DD by default; substr() defensively guards against a
  ## datetime-with-time-component variant slipping through undetected.
  fac_col <- normalize_fac(master$fac)
  date_col <- substr(as.character(master$meeting_date), 1, 10)

  matches <- master[fac_col == fac_val & date_col == date_val, , drop = FALSE]

  if (nrow(matches) == 0) {
    stop("\n\nNo meeting found for meeting_id '", meeting_id, "' (fac='", fac_val,
         "', meeting_date='", date_val, "') in minutes_analytical_master.rds. ",
         "Check the meeting_id, or confirm this FAC/date combination is actually in the corpus.\n",
         call. = FALSE)
  }
  if (nrow(matches) > 1) {
    cat("NOTE: ", nrow(matches), " documents share meeting_id '", meeting_id, "' -- ",
        "this is expected for a same-day AGM stack (Standing Dedup Design: kept, not deduped, ",
        "corpus-wide). Returning all ", nrow(matches), " rows; distinguish by filename/tier.\n", sep = "")
  }
  matches$meeting_id <- meeting_id
  matches
}

if (sys.nframe() == 0) {
  cat("get_meeting_fulltext() loaded. Example:\n",
      "  docs <- get_meeting_fulltext(\"952_2021-09-16\")\n",
      "  cat(docs$full_text[1])\n\n",
      "Returns every matching row (usually 1; more than 1 for a same-day AGM stack).\n")
}
