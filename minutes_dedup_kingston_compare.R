# minutes_dedup_kingston_compare.R  (v3)
# roles/minutes/scripts/minutes_dedup_kingston_compare.R
#
# v3 CHANGE: v2's fix (re-wrapping `d` with as.Date() inside the for-loop)
# did not resolve the "invalid 'trim' argument" error — sprintf("%s", d) and
# format(d, "%m") are fragile the moment a Date has been through a for-loop's
# iteration protocol at all, regardless of reassignment inside the loop body.
# FIX: never put a Date into a for-loop iterator. Iterate over row indices of
# a small lookup data frame instead, carrying the date as a pre-formatted
# character column (meeting_date_chr) built with a single vectorized
# format() call outside any loop. This sidesteps the bug structurally rather
# than patching around it a second time.
#
# Everything else is unchanged from v2: FAC 978 legacy vs current, blocked on
# meeting_date, opening_500 text for comparison, current-only multi-doc dates
# surfaced separately for the June-AGM-stack confirmation.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(dplyr)
library(stringr)
library(tidyr)

source("core/logger.R")
init_logger(role = "minutes")

LEGACY_FILE   <- "roles/minutes/outputs/minutes_legacy_final.rds"
KINGSTON_FILE <- "roles/minutes/outputs/minutes_kingston_dated.rds"
REVIEW_OUT    <- "analysis/data/kingston_dedup_candidates.csv"
MULTIDOC_OUT  <- "analysis/data/kingston_current_only_multidoc.csv"

FAC_TARGET  <- "978"
OPENING_LEN <- 500

stopifnot(file.exists(LEGACY_FILE), file.exists(KINGSTON_FILE))

opening <- function(text, n = OPENING_LEN) {
  str_trim(str_replace_all(substr(text, 1, n), "\\s+", " "))
}

# ═══════════════════════════════════════════════════════════════════════════
# 1. LOAD
# ═══════════════════════════════════════════════════════════════════════════

legacy_978 <- readRDS(LEGACY_FILE) |>
  mutate(fac = as.character(fac)) |>
  filter(fac == FAC_TARGET) |>
  mutate(
    corpus      = "legacy",
    doc_id      = legacy_filename,
    opening_500 = opening(full_text)
  )

kingston <- readRDS(KINGSTON_FILE) |>
  mutate(fac = as.character(fac)) |>
  mutate(
    corpus      = "current",
    doc_id      = filename,
    opening_500 = opening(minutes_body_text)
  )

log_info(sprintf("Legacy FAC 978: %d documents", nrow(legacy_978)))
log_info(sprintf("Current (Kingston, newly dated): %d documents", nrow(kingston)))

if (nrow(legacy_978) != 23) {
  cat(sprintf("\nNote: legacy FAC 978 count is %d, not the 23 recorded in PROJECT_STATE.md.\n",
              nrow(legacy_978)))
}

n_missing_id <- sum(is.na(legacy_978$doc_id) | !nzchar(legacy_978$doc_id)) +
  sum(is.na(kingston$doc_id)   | !nzchar(kingston$doc_id))
if (n_missing_id > 0) {
  stop(sprintf("%d document(s) still have no doc_id — inspect before proceeding.", n_missing_id))
}
cat("doc_id populated on both sides.\n")

pick_cols <- function(df) {
  cols <- intersect(c("fac", "hospital_name", "doc_id", "meeting_date",
                      "date_source", "corpus", "opening_500"), names(df))
  df |> select(all_of(cols))
}

# meeting_date_chr built ONCE, vectorized, outside any loop — this is the
# column every loop below iterates keys from, never the raw Date column.
both <- bind_rows(pick_cols(legacy_978), pick_cols(kingston)) |>
  mutate(meeting_date_chr = format(meeting_date, "%Y-%m-%d"))

stopifnot(
  "meeting_date is NA for some FAC 978 documents on one side — resolve before blocking" =
    all(!is.na(both$meeting_date))
)

# ═══════════════════════════════════════════════════════════════════════════
# 2. BLOCK on fac + meeting_date, classify balance
# ═══════════════════════════════════════════════════════════════════════════

clusters <- both |>
  count(fac, meeting_date_chr, corpus, name = "n_docs") |>
  pivot_wider(names_from = corpus, values_from = n_docs, values_fill = 0)

if (!"legacy"  %in% names(clusters)) clusters$legacy  <- 0L
if (!"current" %in% names(clusters)) clusters$current <- 0L

clusters <- clusters |>
  mutate(
    total = legacy + current,
    cluster_type = case_when(
      legacy == 0 & current > 0  ~ "current_only",
      legacy > 0  & current == 0 ~ "legacy_only",
      legacy == 1 & current == 1 ~ "balanced_pair",
      TRUE                       ~ "unbalanced_review"
    )
  ) |>
  arrange(meeting_date_chr)

# ═══════════════════════════════════════════════════════════════════════════
# 3. REPORT — balance summary
# ═══════════════════════════════════════════════════════════════════════════

cat(sprintf("\n══════ FAC 978 — LEGACY vs CURRENT, BLOCKED ON meeting_date ══════\n\n"))
cat(sprintf("Legacy documents  : %d\n", nrow(legacy_978)))
cat(sprintf("Current documents : %d\n", nrow(kingston)))
cat(sprintf("Distinct dates involved (either side): %d\n\n", nrow(clusters)))

cat("cluster_type summary:\n")
print(as.data.frame(
  clusters |> count(cluster_type, name = "n_dates") |> arrange(desc(n_dates))
), row.names = FALSE)

n_balanced   <- sum(clusters$cluster_type == "balanced_pair")
n_unbalanced <- sum(clusters$cluster_type == "unbalanced_review")
n_leg_only   <- sum(clusters$cluster_type == "legacy_only")
n_cur_only   <- sum(clusters$cluster_type == "current_only")

cat(sprintf("\n%d balanced pair(s), %d unbalanced, %d legacy-only, %d current-only date(s).\n",
            n_balanced, n_unbalanced, n_leg_only, n_cur_only))

# ── Balanced pairs, with opening text — iterate a lookup data frame, never a
#    bare Date vector ──────────────────────────────────────────────────────
if (n_balanced > 0) {
  cat("\nBalanced pairs — doc_id + first 500 chars, both sides:\n\n")
  
  pairs_view  <- both |>
    semi_join(clusters |> filter(cluster_type == "balanced_pair"),
              by = c("fac", "meeting_date_chr")) |>
    arrange(meeting_date_chr, corpus)
  
  pair_dates <- pairs_view |> distinct(meeting_date_chr) |> arrange(meeting_date_chr)
  
  for (i in seq_len(nrow(pair_dates))) {
    d_chr <- pair_dates$meeting_date_chr[i]
    cat(sprintf("── %s ──\n", d_chr))
    rows <- pairs_view |> filter(meeting_date_chr == d_chr)
    for (j in seq_len(nrow(rows))) {
      cat(sprintf("  [%s] %s\n", rows$corpus[j], rows$doc_id[j]))
      cat(sprintf("    %s\n", rows$opening_500[j]))
    }
    cat("\n")
  }
}

# ── Current-only dates carrying more than one document ──────────────────────
cat("\n══════ CURRENT-ONLY DATES WITH >1 DOCUMENT — confirm these are AGM stacks ══════\n\n")

multidoc_lookup <- clusters |>
  filter(cluster_type == "current_only", current > 1) |>
  select(meeting_date_chr) |>
  arrange(meeting_date_chr) |>
  mutate(is_june = substr(meeting_date_chr, 6, 7) == "06")

if (nrow(multidoc_lookup) == 0) {
  cat("None — every current-only date carries exactly one document. Nothing to confirm here.\n")
} else {
  multidoc_view <- both |>
    filter(corpus == "current", meeting_date_chr %in% multidoc_lookup$meeting_date_chr) |>
    arrange(meeting_date_chr)
  
  n_june <- sum(multidoc_lookup$is_june)
  cat(sprintf("%d date(s) carry more than one document (%d total docs across them). %d of %d fall in June.\n\n",
              nrow(multidoc_lookup), nrow(multidoc_view), n_june, nrow(multidoc_lookup)))
  
  if (n_june < nrow(multidoc_lookup)) {
    cat("⚠ Not all of them are June — the 'all AGM season' assumption does not fully hold as written.\n")
    cat("  Non-June multi-doc dates below need their own look.\n\n")
  }
  
  for (i in seq_len(nrow(multidoc_lookup))) {
    d_chr  <- multidoc_lookup$meeting_date_chr[i]
    is_jun <- multidoc_lookup$is_june[i]
    cat(sprintf("── %s (%s) ──\n", d_chr, if (is_jun) "June" else "NOT June"))
    rows <- multidoc_view |> filter(meeting_date_chr == d_chr)
    for (j in seq_len(nrow(rows))) {
      cat(sprintf("  %s\n", rows$doc_id[j]))
      cat(sprintf("    %s\n", rows$opening_500[j]))
    }
    cat("\n")
  }
  
  dir.create(dirname(MULTIDOC_OUT), recursive = TRUE, showWarnings = FALSE)
  write.csv(multidoc_view |> select(fac, meeting_date_chr, doc_id, opening_500), MULTIDOC_OUT, row.names = FALSE)
  cat(sprintf("Written: %s (%d rows)\n", MULTIDOC_OUT, nrow(multidoc_view)))
}

# ═══════════════════════════════════════════════════════════════════════════
# 4. WRITE REVIEW FILE
# ═══════════════════════════════════════════════════════════════════════════

if (n_unbalanced > 0 || n_balanced > 0) {
  review <- both |>
    semi_join(clusters |> filter(cluster_type %in% c("balanced_pair", "unbalanced_review")),
              by = c("fac", "meeting_date_chr")) |>
    left_join(clusters |> select(fac, meeting_date_chr, cluster_type),
              by = c("fac", "meeting_date_chr")) |>
    arrange(meeting_date_chr, corpus) |>
    mutate(decision = NA_character_, reason = NA_character_)
  
  dir.create(dirname(REVIEW_OUT), recursive = TRUE, showWarnings = FALSE)
  write.csv(review, REVIEW_OUT, row.names = FALSE)
  cat(sprintf("\nWritten: %s (%d rows, with opening_500 for comparison)\n", REVIEW_OUT, nrow(review)))
}

cat("\n══════ NEXT ══════\n")
cat("1. Read the balanced-pair openings above — confirm they're really the same meeting.\n")
cat("2. Confirm the current-only multi-doc dates above are legitimate same-day stacks.\n")
cat("3. Fill `decision` in the review CSV, then we write the apply step.\n\n")