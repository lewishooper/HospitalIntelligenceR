# minutes_geraldton_merge.R
# roles/minutes/scripts/minutes_geraldton_merge.R
#
# PURPOSE: close out FAC 662 (Geraldton District Hospital) by appending the
# 90 fully-prepped, dated, collision-free candidates + 1 dropped-duplicate
# audit row into the three corpus-of-record files. This is the ONLY
# remaining step for FAC 662 (see MINUTES_STATE.md, "FAC 662 — next
# session's exact remaining steps").
#
# INPUTS (already built, prior session — read-only here):
#   roles/minutes/outputs/geraldton_dated_candidates_corrected.rds   (90 rows)
#   roles/minutes/outputs/geraldton_dropped_duplicate_row.rds        (1 row)
#   roles/minutes/outputs/minutes_index_geraldton_addition.csv       (93 rows,
#     fetch-stage metadata; filtered down to the 90 final candidates here)
#
# TARGETS (overwritten in place, backed up first):
#   roles/minutes/outputs/minutes_index.csv
#   roles/minutes/outputs/minutes_dedup_final.rds
#   roles/minutes/outputs/minutes_dedup_marked.rds
#
# DESIGN, per standing project rules:
#   - Append directly. Do NOT re-run the full dedup resolver (would blank
#     dedup_resolver_review.csv's decision column, discarding
#     dedup_resolver_review_filled.csv) — same reasoning as the Kingston merge.
#   - Column schemas for the two target .rds files are read from the ACTUAL
#     live files at run time (names(existing)), not retyped from memory here
#     — "diagnose against real output" applies to schemas too, not just data.
#   - Any column present in the target schema but absent from the Geraldton
#     rows is added with an explicit, documented default and REPORTED, never
#     silently filled. Any column present on the Geraldton rows but absent
#     from the target schema is reported and dropped (should not happen if
#     the July 28 build was clean; this is a safety net, not an expectation).
#   - Mark, don't delete: the dropped duplicate goes into
#     minutes_dedup_marked.rds only, tagged dedup_status = "drop_duplicate",
#     and is NEVER written into minutes_dedup_final.rds.
#   - FAC is character throughout, no exceptions.
#   - Hard-halt (stopifnot) on any unexpected condition rather than guessing.
#   - Existing target files are backed up (timestamped copy) before any
#     overwrite, so this step is trivially reversible if something looks wrong
#     in the summary block before you'd otherwise commit.
#
# TWO-PHASE RUN, per "explicit confirmation before each new step":
#   Phase 1 (DRY_RUN = TRUE, default): builds everything, prints the full
#     summary block, WRITES NOTHING. Read the summary before proceeding.
#   Phase 2: set DRY_RUN <- FALSE and re-run to actually back up + overwrite
#     the three target files. Nothing is written to disk until this is set.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
source("core/registry.R")
init_logger(role = "minutes")

# ═══════════════════════════════════════════════════════════════════════════
# 0. CONFIRMATION GATE — nothing destructive happens while this is TRUE
# ═══════════════════════════════════════════════════════════════════════════

DRY_RUN <- FALSE

# ═══════════════════════════════════════════════════════════════════════════
# 1. PATHS
# ═══════════════════════════════════════════════════════════════════════════

CANDIDATES_IN   <- "roles/minutes/outputs/geraldton_dated_candidates_corrected.rds"
DROPPED_IN      <- "roles/minutes/outputs/geraldton_dropped_duplicate_row.rds"
INDEX_ADD_IN    <- "roles/minutes/outputs/minutes_index_geraldton_addition.csv"

INDEX_PATH      <- "roles/minutes/outputs/minutes_index.csv"
DEDUP_FINAL_PATH  <- "roles/minutes/outputs/minutes_dedup_final.rds"
DEDUP_MARKED_PATH <- "roles/minutes/outputs/minutes_dedup_marked.rds"

stopifnot(
  file.exists(CANDIDATES_IN), file.exists(DROPPED_IN), file.exists(INDEX_ADD_IN),
  file.exists(INDEX_PATH), file.exists(DEDUP_FINAL_PATH), file.exists(DEDUP_MARKED_PATH)
)

# ═══════════════════════════════════════════════════════════════════════════
# 2. LOAD EXISTING CORPUS-OF-RECORD FILES (authoritative schema source)
# ═══════════════════════════════════════════════════════════════════════════

index_existing        <- read.csv(INDEX_PATH, stringsAsFactors = FALSE, colClasses = "character")
dedup_final_existing   <- readRDS(DEDUP_FINAL_PATH)  |> mutate(fac = as.character(fac))
dedup_marked_existing  <- readRDS(DEDUP_MARKED_PATH) |> mutate(fac = as.character(fac))

n_final_before  <- nrow(dedup_final_existing)
n_marked_before <- nrow(dedup_marked_existing)
n_index_before  <- nrow(index_existing)

target_cols_final  <- names(dedup_final_existing)
target_cols_marked <- names(dedup_marked_existing)
target_cols_index  <- names(index_existing)

if (!identical(target_cols_final, target_cols_marked)) {
  log_warning("minutes_dedup_final.rds and minutes_dedup_marked.rds column sets differ — MINUTES_STATE.md documents these as identical. Inspect before proceeding.")
  cat("Only in FINAL, not MARKED: ",  paste(setdiff(target_cols_final, target_cols_marked), collapse = ", "), "\n")
  cat("Only in MARKED, not FINAL: ",  paste(setdiff(target_cols_marked, target_cols_final), collapse = ", "), "\n")
}

log_info(sprintf("Existing minutes_dedup_final.rds: %d rows, %d columns", n_final_before, length(target_cols_final)))
log_info(sprintf("Existing minutes_dedup_marked.rds: %d rows, %d columns", n_marked_before, length(target_cols_marked)))
log_info(sprintf("Existing minutes_index.csv: %d rows, %d columns", n_index_before, length(target_cols_index)))

# Hard-halt: FAC 662 must not already have any of these filenames in the
# corpus (would indicate this script — or an equivalent — has already run).
stopifnot(!"662" %in% dedup_final_existing$fac[dedup_final_existing$fac == "662" &
                                                 dedup_final_existing$tier == "minutes"])

# ═══════════════════════════════════════════════════════════════════════════
# 3. LOAD THE GERALDTON ADDITIONS
# ═══════════════════════════════════════════════════════════════════════════

candidates <- readRDS(CANDIDATES_IN) |> mutate(fac = as.character(fac))
dropped    <- readRDS(DROPPED_IN)    |> mutate(fac = as.character(fac))

stopifnot(
  nrow(candidates) == 90,
  nrow(dropped) == 1,
  all(candidates$fac == "662"),
  dropped$fac == "662"
)

log_info(sprintf("Loaded %d Geraldton candidates + %d dropped-duplicate audit row", nrow(candidates), nrow(dropped)))

# Confirm the collision-free guarantee from the July 28 session still holds
# on THIS run's copy of the file before it goes anywhere near the corpus.
dup_dates <- candidates |> count(fac, meeting_date) |> filter(n > 1)
if (nrow(dup_dates) > 0) {
  stop(sprintf(
    "%d meeting_date collision(s) found in geraldton_dated_candidates_corrected.rds — this file was supposed to be collision-free as of July 28. Do not proceed; re-check minutes_geraldton_apply_date_override.R output.",
    nrow(dup_dates)
  ))
}

# ═══════════════════════════════════════════════════════════════════════════
# 4. ALIGN CANDIDATE COLUMNS TO THE LIVE dedup_final / dedup_marked SCHEMA
# ═══════════════════════════════════════════════════════════════════════════

#' Add any target columns missing from df with an explicit, documented
#' default. Reports every column touched — nothing filled silently.
#'
#' target_df is the LIVE existing corpus dataframe (not just its column
#' names) — every generic NA fill is typed from target_df[[col]][NA_integer_],
#' which preserves the column's real class (integer, Date, character,
#' logical...) rather than assuming. Hardcoding NA_character_ etc. broke on
#' legacy_id, which is integer in the live file — this is exactly the kind
#' of thing "diagnose against real output, don't guess" is meant to catch.
#' (Note: x[NA] with a bare logical NA recycles across the WHOLE vector —
#' that bug surfaced next: use the integer-indexed NA_integer_ for a true
#' length-1 template.)
#'
#' A few defaults are computed from the source object's OWN columns (which
#' are then dropped as "extra") rather than hardcoded — local_path is built
#' from folder_name + filename, and hospital_type is looked up from the
#' registry rather than typed in literally.
align_to_schema <- function(df, target_df, label) {
  
  target_cols <- names(target_df)
  missing_cols <- setdiff(target_cols, names(df))
  extra_cols   <- setdiff(names(df), target_cols)
  
  if (length(missing_cols) > 0) {
    log_warning(sprintf("[%s] missing target column(s), filling with documented defaults: %s",
                        label, paste(missing_cols, collapse = ", ")))
  }
  if (length(extra_cols) > 0) {
    log_warning(sprintf("[%s] unexpected extra column(s) present on the source object, DROPPING (after use where relevant, e.g. folder_name -> local_path): %s",
                        label, paste(extra_cols, collapse = ", ")))
  }
  
  # --- Computed defaults (depend on the source object's own data) ---
  
  if ("local_path" %in% missing_cols) {
    if (!"folder_name" %in% names(df)) {
      stop(sprintf("[%s] local_path missing from target schema fill AND folder_name not present on source object — cannot construct local_path, do not guess.", label))
    }
    df$local_path <- file.path("roles/minutes/outputs/extracted", df$folder_name, df$filename)
  }
  
  if ("tier" %in% missing_cols) {
    # Skip's confirmed call, July 28: "minutes" (not "minutesonly", which
    # specifically refers to the original Stage 1/2 PDF pipeline these
    # .docx-derived documents never went through).
    df$tier <- "minutes"
  }
  
  if ("hospital_type" %in% missing_cols) {
    fac_vals <- unique(df$fac)
    stopifnot(length(fac_vals) == 1)
    hosp <- get_hospital(fac_vals)
    if (is.null(hosp$hospital_type)) {
      stop(sprintf("[%s] registry entry for FAC %s has no hospital_type field — fix the registry rather than guessing here.", label, fac_vals))
    }
    df$hospital_type <- hosp$hospital_type
  }
  
  # --- Everything else still missing: type-matched fill ---
  
  # Meaningful (non-NA) defaults, coerced to the LIVE column's actual class
  # rather than assumed character/logical/etc.
  meaningful_defaults <- list(
    fac_original   = df$fac,
    fac_corrected  = df$fac,
    corpus_source  = "geraldton_docx_fetch",
    corpus         = "current",
    corpus_include = TRUE,
    dedup_status   = "keep"
  )
  
  coerce_like <- function(value, template_class) {
    switch(template_class,
           Date      = as.Date(value),
           character = as.character(value),
           logical   = as.logical(value),
           integer   = as.integer(value),
           numeric   = as.numeric(value),
           value
    )
  }
  
  still_missing <- setdiff(missing_cols, c("local_path", "tier", "hospital_type"))
  
  for (col in still_missing) {
    template <- target_df[[col]][NA_integer_]  # length-1 NA, real class preserved
    template_class <- class(template)[1]
    
    if (col %in% names(meaningful_defaults)) {
      val <- coerce_like(meaningful_defaults[[col]], template_class)
      df[[col]] <- if (length(val) == 1) rep(val, nrow(df)) else val
    } else {
      df[[col]] <- rep(template, nrow(df))     # NA of the correct type
    }
  }
  
  if (length(extra_cols) > 0) df <- df |> select(-all_of(extra_cols))
  
  # Final column order MUST match the live target exactly.
  df <- df[, target_cols]
  df
}

candidates_aligned <- align_to_schema(candidates, dedup_final_existing, "candidates (90)")
dropped_aligned    <- align_to_schema(dropped,    dedup_final_existing, "dropped duplicate (1)")

# The one row that carries the manual date override should show it in
# date_note — flag if that provenance has gone missing somewhere upstream.
override_rows <- candidates_aligned |> filter(date_source == "manual_corrected")
if (nrow(override_rows) != 1) {
  log_warning(sprintf("Expected exactly 1 manual_corrected row (the June 2018/2019 AGM filename fix), found %d — inspect before proceeding.", nrow(override_rows)))
} else if (is.na(override_rows$date_note[1]) || nchar(override_rows$date_note[1]) == 0) {
  log_warning("The manual_corrected row has no date_note — override evidence should be documented here per the standing date-override design. Inspect minutes_date_overrides.csv linkage before proceeding.")
}

# dedup_status must distinguish the two groups correctly before they're merged.
stopifnot(
  all(candidates_aligned$dedup_status == "keep"),
  dropped_aligned$dedup_status == "drop_duplicate" ||
    { log_warning("Dropped-duplicate row's dedup_status was not already 'drop_duplicate' on load — forcing it explicitly."); TRUE }
)
dropped_aligned$dedup_status <- "drop_duplicate"
if (is.na(dropped_aligned$dedup_reason) || nchar(dropped_aligned$dedup_reason) == 0) {
  dropped_aligned$dedup_reason <- "Duplicate of existing FAC 662 record 2020-09-15_board_minutes.pdf (same meeting, same date, equivalent OCR quality) — see geraldton_dedup_resolution.csv. Established record retained; this freshly-scraped copy dropped, not deleted from disk."
}

# ═══════════════════════════════════════════════════════════════════════════
# 5. BUILD minutes_index.csv ADDITION — doc_date via the standard filename
#    regex convention (mostly NA expected; consistent with existing ~17%
#    legacy filename-date coverage, not a new gap)
# ═══════════════════════════════════════════════════════════════════════════

index_addition_raw <- read.csv(INDEX_ADD_IN, stringsAsFactors = FALSE, colClasses = "character")

# Restrict to exactly the 90 final merge candidates (the addition file is the
# 93-document fetch-stage list; 2 were excluded at classification/manual
# review — bylaws false-positive and the genuinely-not-minutes doc — and the
# 1 duplicate is handled separately, destined for dedup_marked only).
index_addition <- index_addition_raw |>
  filter(filename %in% candidates_aligned$filename)

stopifnot(nrow(index_addition) == 90)

missing_from_index_add <- setdiff(candidates_aligned$filename, index_addition$filename)
if (length(missing_from_index_add) > 0) {
  stop(sprintf("%d candidate filename(s) not found in minutes_index_geraldton_addition.csv — cannot build the index addition without every row accounted for: %s",
               length(missing_from_index_add), paste(missing_from_index_add, collapse = ", ")))
}

index_addition <- index_addition |>
  mutate(
    doc_date = str_extract(filename, "\\d{4}-\\d{2}-\\d{2}"),
    fac      = as.character(fac)
  )

n_doc_date_found <- sum(!is.na(index_addition$doc_date))
log_info(sprintf("minutes_index.csv addition: doc_date populated for %d / 90 rows via filename regex (rest NA, as expected for Geraldton's .docx naming convention)",
                 n_doc_date_found))

index_missing_cols <- setdiff(target_cols_index, names(index_addition))
index_extra_cols   <- setdiff(names(index_addition), target_cols_index)
if (length(index_missing_cols) > 0) {
  stop(sprintf("minutes_index.csv addition is missing required column(s): %s — these should already exist from the fetch stage; do not fabricate them here.",
               paste(index_missing_cols, collapse = ", ")))
}
if (length(index_extra_cols) > 0) {
  log_warning(sprintf("minutes_index.csv addition has extra column(s) beyond the live schema, dropping: %s",
                      paste(index_extra_cols, collapse = ", ")))
  index_addition <- index_addition |> select(-all_of(index_extra_cols))
}
index_addition <- index_addition[, target_cols_index]

# ═══════════════════════════════════════════════════════════════════════════
# 6. ASSEMBLE THE THREE MERGED OBJECTS
# ═══════════════════════════════════════════════════════════════════════════

dedup_final_new   <- bind_rows(dedup_final_existing, candidates_aligned)
dedup_marked_new  <- bind_rows(dedup_marked_existing, candidates_aligned, dropped_aligned)
index_new         <- bind_rows(index_existing, index_addition)

# Hard-halt sanity checks before anything is written.
stopifnot(
  nrow(dedup_final_new)  == n_final_before  + 90,
  nrow(dedup_marked_new) == n_marked_before + 91,
  nrow(index_new)        == n_index_before  + 90,
  identical(names(dedup_final_new),  target_cols_final),
  identical(names(dedup_marked_new), target_cols_marked),
  identical(names(index_new),        target_cols_index)
)

# No fac+filename should now appear more than once WITHIN FAC 662 — the only
# slice of the corpus this merge actually touches. (Checking corpus-wide
# would also catch legacy rows across unrelated FACs whose filename is
# legitimately NA — legacy uses legacy_filename instead — which
# dplyr::count() groups together as a false-positive "duplicate." That's a
# pre-existing legacy-corpus characteristic, not something this merge
# introduced or is responsible for validating.)
dupe_check <- dedup_final_new |>
  filter(fac == "662") |>
  count(fac, filename) |>
  filter(n > 1)

if (nrow(dupe_check) > 0) {
  
  cat(sprintf("\n══════ %d fac+filename PAIR(S) APPEAR MORE THAN ONCE WITHIN FAC 662 — DETAIL ══════\n\n",
              nrow(dupe_check)))
  
  # Tag which "side" each row of the assembled object came from before the
  # detail print, so it's visible whether the collision is:
  #   (a) existing corpus vs. new Geraldton rows,
  #   (b) duplicated within the 90 new rows themselves, or
  #   (c) already present more than once in the pre-existing corpus.
  n_existing <- nrow(dedup_final_existing)
  dedup_final_tagged <- dedup_final_new |>
    mutate(.source_side = c(rep("existing", n_existing), rep("new_geraldton", nrow(candidates_aligned))))
  
  detail <- dedup_final_tagged |>
    filter(fac == "662") |>
    semi_join(dupe_check, by = c("fac", "filename")) |>
    select(fac, filename, .source_side, tier, corpus, meeting_date, dedup_status) |>
    arrange(fac, filename, .source_side)
  
  print(as.data.frame(detail), row.names = FALSE)
  
  stop(sprintf("%d fac+filename pair(s) appear more than once within FAC 662 in the assembled minutes_dedup_final.rds — do not write this file. See the detail printed above before proceeding.",
               nrow(dupe_check)))
}

# ═══════════════════════════════════════════════════════════════════════════
# 7. SUMMARY — read this before setting DRY_RUN <- FALSE
# ═══════════════════════════════════════════════════════════════════════════

cat("\n══════ FAC 662 (GERALDTON) MERGE — SUMMARY ══════\n\n")

cat(sprintf("minutes_dedup_final.rds   : %d -> %d  (+%d)\n",
            n_final_before,  nrow(dedup_final_new),  nrow(dedup_final_new)  - n_final_before))
cat(sprintf("minutes_dedup_marked.rds  : %d -> %d  (+%d)\n",
            n_marked_before, nrow(dedup_marked_new), nrow(dedup_marked_new) - n_marked_before))
cat(sprintf("minutes_index.csv         : %d -> %d  (+%d)\n\n",
            n_index_before,  nrow(index_new),        nrow(index_new)       - n_index_before))

cat("New tier introduced: 'minutes' (90 rows, dedup_final + dedup_marked) — see tier breakdown:\n")
print(as.data.frame(dedup_final_new |> filter(fac == "662") |> count(tier)), row.names = FALSE)

cat(sprintf("\nFAC 662 date range in the merged corpus: %s to %s\n",
            min(dedup_final_new$meeting_date[dedup_final_new$fac == "662"], na.rm = TRUE),
            max(dedup_final_new$meeting_date[dedup_final_new$fac == "662"], na.rm = TRUE)))

cat(sprintf("\ndedup_status breakdown for FAC 662 in minutes_dedup_marked.rds (expect 91 keep [90 new + 1 pre-existing] + 1 drop_duplicate = 92 total):\n"))
print(as.data.frame(dedup_marked_new |> filter(fac == "662") |> count(dedup_status)), row.names = FALSE)

cat(sprintf("\ndoc_date populated in minutes_index.csv addition: %d / 90 (rest NA — expected)\n", n_doc_date_found))

if (DRY_RUN) {
  cat("\n══════ DRY RUN — NOTHING WRITTEN ══════\n")
  cat("Review the summary above. If it looks right, set DRY_RUN <- FALSE at the\n")
  cat("top of this script and re-run to back up and overwrite the three target files.\n")
} else {
  cat("\n══════ WRITING ══════\n")
  
  backup_suffix <- format(Sys.time(), "%Y%m%d_%H%M%S")
  backup_paths <- c(
    sub("\\.rds$", sprintf("_backup_%s.rds", backup_suffix), DEDUP_FINAL_PATH),
    sub("\\.rds$", sprintf("_backup_%s.rds", backup_suffix), DEDUP_MARKED_PATH),
    sub("\\.csv$", sprintf("_backup_%s.csv", backup_suffix), INDEX_PATH)
  )
  file.copy(DEDUP_FINAL_PATH,  backup_paths[1])
  file.copy(DEDUP_MARKED_PATH, backup_paths[2])
  file.copy(INDEX_PATH,        backup_paths[3])
  log_info(sprintf("Backed up pre-merge files to: %s", paste(backup_paths, collapse = "; ")))
  
  saveRDS(dedup_final_new,  DEDUP_FINAL_PATH)
  saveRDS(dedup_marked_new, DEDUP_MARKED_PATH)
  write.csv(index_new, INDEX_PATH, row.names = FALSE)
  
  log_info(sprintf("Written: %s (%d rows)", DEDUP_FINAL_PATH,  nrow(dedup_final_new)))
  log_info(sprintf("Written: %s (%d rows)", DEDUP_MARKED_PATH, nrow(dedup_marked_new)))
  log_info(sprintf("Written: %s (%d rows)", INDEX_PATH,        nrow(index_new)))
  
  cat("\nFAC 662 (Geraldton) is now merged into the corpus.\n")
  cat("Remaining housekeeping (not done by this script):\n")
  cat("  - Update the Master Files table in MINUTES_STATE.md with these confirmed counts.\n")
  cat("  - Mark FAC 662 CLOSED in MINUTES_STATE.md / PROJECT_STATE.md.\n")
  cat("  - Rebuild minutes_analytical_master.rds and minutes_analytical_master_gov_v2.rds\n")
  cat("    to incorporate Geraldton (both are still on the pre-Geraldton row count).\n")
  cat("  - Commit minutes_index.csv, minutes_dedup_final.rds, minutes_dedup_marked.rds to GitHub.\n")
}