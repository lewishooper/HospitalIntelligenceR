# minutes_dedup_resolver.R
# roles/minutes/scripts/minutes_dedup_resolver.R
#
# PURPOSE
#   Close deduplication. Reads the two dated corpora, reproduces the cross-corpus
#   legacy-wins marking (Sections 1-3, unchanged from the collapse script), then
#   resolves the within-corpus + guarded-cross-corpus RESIDUAL with a three-way
#   classifier (Section 4). Marks documents; writes NO deduplicated corpus.
#
#   Marking, never deletion. Every document carries dedup_status / dedup_reason.
#   The deduplicated corpus is produced by minutes_dedup_apply.R AFTER the 17
#   review clusters come back confirmed.
#
# THE THREE-WAY RESIDUAL RULE (why a two-way rule is unsafe)
#   Keep-all wins on ANY positive distinctness; collapse needs positive
#   same-meeting evidence; everything else is guarded to review rather than
#   silently dropped. This mirrors the cross-corpus count guard.
#
#   keep     : >= 2 positively-identified meeting kinds (Board / AGM / Special /
#              Regular / Pre-/Post-Annual), OR >= 2 distinct start times.
#              -> distinct meetings, e.g. FAC 624 2024-06-24 (both "Board", but
#                 5:30 PM vs 2:30 PM), FAC 951 2023-06-21 (Pre/Annual/Post).
#   collapse : one readable kind, times agree or absent, and the twin is either a
#              near-identical head or pure OCR-garble of the same head (the same
#              meeting scraped twice, e.g. the FAC 933 Windsor run).
#   review   : anything a rule should not decide -> dedup_resolver_review.csv.
#
#   OCR-garble ("unreadable") is NEVER treated as a distinct meeting kind — an
#   unreadable head is not evidence of a different meeting.
#
# OUTPUTS
#   dedup_crosscorpus_guard.csv   unbalanced cross-corpus clusters (as before)
#   dedup_resolver_review.csv     the 17 guarded residual clusters, doc-level,
#                                 with a suggested call + blank decision column
#   minutes_dedup_automark.rds    regenerable intermediate: doc-level marking that
#                                 minutes_dedup_apply.R overlays the review on
#
# Run from: E:/HospitalIntelligenceR (project root)
# ==============================================================================

# ---- SECTION 0 — SETUP -------------------------------------------------------

rm(list = ls())

library(dplyr)
library(stringr)

source("core/logger.R")
init_logger(role = "minutes")

PROJECT_ROOT <- "E:/HospitalIntelligenceR"
LEGACY_PATH  <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_legacy_final.rds")
CURRENT_PATH <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_current_dated.rds")
GUARD_CSV    <- file.path(PROJECT_ROOT, "roles/minutes/outputs/dedup_crosscorpus_guard.csv")
REVIEW_CSV   <- file.path(PROJECT_ROOT, "roles/minutes/outputs/dedup_resolver_review.csv")
AUTOMARK_RDS <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_dedup_automark.rds")

stopifnot(file.exists(LEGACY_PATH), file.exists(CURRENT_PATH))


# ---- HELPERS -----------------------------------------------------------------

# Positive meeting-type identification. Order matters: pre/post before annual,
# annual before special (an "Annual & Special members" meeting is one AGM event).
# "unreadable" means OCR could not read the type — NOT a distinct meeting.
meeting_kind <- function(op) {
  o <- str_to_lower(op)
  case_when(
    str_detect(o, "post[ -]*(annual|agm)")                                          ~ "post_annual",
    str_detect(o, "pre[ -]*(annual|agm)")                                           ~ "pre_annual",
    str_detect(o, "annual general|annual (and|&) special|annual meeting|\\bagm\\b") ~ "agm",
    str_detect(o, "special")                                                        ~ "special",
    str_detect(o, "inaugural|organizational")                                       ~ "inaugural",
    str_detect(o, "regular")                                                        ~ "regular",
    str_detect(o, "board of directors|boards of directors|board meeting|meeting of the board") ~ "board",
    TRUE                                                                            ~ "unreadable"
  )
}

# Start-time signature: canonical sorted minutes-of-day, comma-joined, or NA.
# Handles "5:30 PM", "@ 3:30 pm", "19h00", "1900 Hours", "7:01 p.m.".
meeting_times <- function(op) {
  o <- str_to_lower(op)
  mins <- integer(0)

  # h:mm / h.mm / hHmm  with optional am/pm
  m <- str_match_all(o, "(\\d{1,2})\\s*[:h]\\s*(\\d{2})\\s*(a\\.?m|p\\.?m)?")[[1]]
  if (nrow(m) > 0) {
    for (i in seq_len(nrow(m))) {
      h  <- suppressWarnings(as.integer(m[i, 2]))
      mm <- suppressWarnings(as.integer(m[i, 3]))
      ap <- m[i, 4]
      if (is.na(h) || is.na(mm)) next
      if (!is.na(ap) && str_detect(ap, "p") && h < 12) h <- h + 12
      if (!is.na(ap) && str_detect(ap, "a") && h == 12) h <- 0
      if (h >= 0 && h <= 23 && mm >= 0 && mm <= 59) mins <- c(mins, h * 60 + mm)
    }
  }

  # 24h "hours" form: 1900 hours / 1800 hrs
  m2 <- str_match_all(o, "\\b([0-2][0-9])([0-5][0-9])\\s*hours?\\b")[[1]]
  if (nrow(m2) > 0) {
    for (i in seq_len(nrow(m2))) {
      h  <- as.integer(m2[i, 2]); mm <- as.integer(m2[i, 3])
      if (h <= 23 && mm <= 59) mins <- c(mins, h * 60 + mm)
    }
  }

  if (length(mins) == 0) return(NA_character_)
  paste(sort(unique(mins)), collapse = ",")
}


# ---- SECTION 1 — HARMONIZE (same minimal key set as the collapse script) ------

legacy  <- readRDS(LEGACY_PATH)  |> mutate(fac = as.character(fac))
current <- readRDS(CURRENT_PATH) |> mutate(fac = as.character(fac))

mk_snip <- function(x) str_trim(str_replace_all(substr(x, 1, 150), "\\s+", " "))

legacy_min <- legacy |>
  transmute(corpus = "legacy", fac, meeting_date, dedup_eligible,
            doc = legacy_filename,
            tier     = if ("tier" %in% names(legacy)) tier else "legacy",
            hospital = if ("hospital_name" %in% names(legacy)) hospital_name else NA_character_,
            opening_150 = mk_snip(full_text))

current_min <- current |>
  transmute(corpus = "current", fac, meeting_date, dedup_eligible,
            doc = filename,
            tier     = if ("tier" %in% names(current)) tier else NA_character_,
            hospital = if ("hospital_name" %in% names(current)) hospital_name else NA_character_,
            opening_150 = mk_snip(full_text))

both <- bind_rows(legacy_min, current_min) |>
  mutate(row_key = row_number())

eligible <- both |> filter(dedup_eligible)

cat("\n══════ INPUT ══════\n")
cat(sprintf("Total documents      : %d  (legacy %d + current %d)\n",
            nrow(both), nrow(legacy_min), nrow(current_min)))
cat(sprintf("Dedup-eligible       : %d\n", nrow(eligible)))


# ---- SECTION 2 — CLASSIFY CLUSTERS, APPLY THE CROSS-CORPUS GUARD --------------

cluster_type <- eligible |>
  group_by(fac, meeting_date) |>
  summarise(n = n(),
            n_legacy  = sum(corpus == "legacy"),
            n_current = sum(corpus == "current"),
            type = case_when(all(corpus == "legacy")  ~ "within_legacy",
                             all(corpus == "current") ~ "within_current",
                             TRUE                     ~ "cross_corpus"),
            .groups = "drop") |>
  filter(n > 1)

# GUARD: cross-corpus clusters where the two sides disagree on count are NOT
# auto-collapsed — dropping the current side could throw away a real same-day
# meeting the legacy copy is missing. They flow into the residual instead.
guarded <- cluster_type |>
  filter(type == "cross_corpus", n_legacy != n_current)

collapsible <- cluster_type |>
  filter(type == "cross_corpus", n_legacy == n_current)

cat("\n══════ CROSS-CORPUS GUARD ══════\n")
cat(sprintf("Cross-corpus clusters total    : %d\n", sum(cluster_type$type == "cross_corpus")))
cat(sprintf("  balanced (auto-collapse)     : %d\n", nrow(collapsible)))
cat(sprintf("  UNBALANCED (held for review) : %d\n", nrow(guarded)))

if (nrow(guarded) > 0) {
  log_warning(sprintf("%d unbalanced cross-corpus clusters — held, not collapsed.", nrow(guarded)))
  guard_detail <- eligible |>
    semi_join(guarded, by = c("fac", "meeting_date")) |>
    left_join(guarded |> select(fac, meeting_date, n_legacy, n_current),
              by = c("fac", "meeting_date")) |>
    arrange(fac, meeting_date, corpus, doc) |>
    select(fac, hospital, meeting_date, n_legacy, n_current, corpus, tier, doc, opening_150)
  write.csv(guard_detail, GUARD_CSV, row.names = FALSE)
  cat(sprintf("Guard detail written: %s\n", GUARD_CSV))
}


# ---- SECTION 3 — MARK: LEGACY WINS THE BALANCED CROSS-CORPUS CLUSTERS ---------

drop_keys <- eligible |>
  semi_join(collapsible, by = c("fac", "meeting_date")) |>
  filter(corpus == "current") |>
  pull(row_key)

marked <- both |>
  mutate(
    dedup_status = if_else(row_key %in% drop_keys, "drop", "keep"),
    dedup_reason = if_else(row_key %in% drop_keys, "cross_corpus_legacy_wins", NA_character_)
  )

cat("\n══════ CROSS-CORPUS MARKING ══════\n")
cat(sprintf("Balanced cross-corpus drops (current twins): %d\n", length(drop_keys)))


# ---- SECTION 4 — RESIDUAL CLASSIFIER (three-way) -----------------------------
#
# Operates on the 'keep' residual: within-corpus multiples + guarded cross-corpus.

residual_elig <- marked |> filter(dedup_status == "keep", dedup_eligible)

feat <- residual_elig |>
  mutate(mk     = meeting_kind(opening_150),
         mt     = vapply(opening_150, meeting_times, character(1)),
         head60 = str_replace_all(str_to_lower(substr(opening_150, 1, 60)), "[^a-z0-9 ]", ""))

cl <- feat |>
  group_by(fac, meeting_date) |>
  summarise(n = n(),
            n_legacy  = sum(corpus == "legacy"),
            n_current = sum(corpus == "current"),
            type = case_when(all(corpus == "legacy")  ~ "within_legacy",
                             all(corpus == "current") ~ "within_current",
                             TRUE                     ~ "cross_corpus"),
            real_kinds       = n_distinct(mk[mk != "unreadable"]),
            has_unreadable   = any(mk == "unreadable"),
            n_readable_times = sum(!is.na(mt)),
            distinct_times   = n_distinct(mt[!is.na(mt)]),
            near_ident       = n_distinct(head60) == 1,
            kinds_str        = paste(sort(unique(mk)), collapse = ","),
            .groups = "drop") |>
  filter(n > 1) |>
  mutate(
    multi_time = n_readable_times >= 2 & distinct_times > 1,
    decision = case_when(
      real_kinds >= 2                                                  ~ "keep",
      multi_time & real_kinds >= 1                                     ~ "keep",
      real_kinds <= 1 & !multi_time & (near_ident | has_unreadable)    ~ "collapse",
      TRUE                                                             ~ "review"),
    cl_reason = case_when(
      decision == "keep" & real_kinds >= 2 ~ "distinct_meeting_types",
      decision == "keep" & multi_time      ~ "distinct_meeting_times",
      decision == "collapse"               ~ "within_corpus_double",
      TRUE                                 ~ "pending_manual")
  )

cat("\n══════ RESIDUAL — THREE-WAY CLASSIFICATION ══════\n")
cat(sprintf("Residual clusters : %d  (docs %d)\n",
            nrow(cl), residual_elig |> semi_join(cl, by = c("fac","meeting_date")) |> nrow()))
print(as.data.frame(cl |> count(decision, name = "clusters")), row.names = FALSE)
cat("\nBy decision x type:\n")
print(as.data.frame(cl |> count(decision, type, name = "clusters")), row.names = FALSE)

# --- Winner rule for auto-collapse clusters: keep one, drop the rest.
#     Readable head > non-placeholder filename > non-_vN filename > tier > name.
tier_rank <- c(minutesonly = 1L, summary = 2L, prescreen = 3L, remainder = 4L, legacy = 5L)

collapse_docs <- feat |>
  semi_join(cl |> filter(decision == "collapse"), by = c("fac", "meeting_date")) |>
  mutate(is_placeholder = str_detect(str_to_lower(doc), "unknown_date"),
         is_vN          = str_detect(doc, "_v\\d+\\."),
         readable       = mk != "unreadable",
         trank          = coalesce(unname(tier_rank[tier]), 9L)) |>
  group_by(fac, meeting_date) |>
  arrange(desc(readable), is_placeholder, is_vN, trank, doc, .by_group = TRUE) |>
  mutate(is_keeper = row_number() == 1L) |>
  ungroup()

# --- Build the doc-level decision overlay for every residual document.
resid_decisions <- bind_rows(
  # keep clusters — status stays keep, reason recorded for audit
  feat |> semi_join(cl |> filter(decision == "keep"), by = c("fac","meeting_date")) |>
    left_join(cl |> select(fac, meeting_date, cl_reason), by = c("fac","meeting_date")) |>
    transmute(corpus, fac, doc, dedup_status = "keep", dedup_reason = cl_reason),
  # collapse keepers
  collapse_docs |> filter(is_keeper) |>
    transmute(corpus, fac, doc, dedup_status = "keep", dedup_reason = "within_corpus_canonical"),
  # collapse drops
  collapse_docs |> filter(!is_keeper) |>
    transmute(corpus, fac, doc, dedup_status = "drop", dedup_reason = "within_corpus_double"),
  # review clusters — held, decided by hand
  feat |> semi_join(cl |> filter(decision == "review"), by = c("fac","meeting_date")) |>
    transmute(corpus, fac, doc, dedup_status = "review", dedup_reason = "pending_manual")
)

stopifnot(!any(duplicated(resid_decisions |> select(corpus, fac, doc))))

marked <- marked |>
  rows_update(resid_decisions, by = c("corpus", "fac", "doc"))

cat("\n══════ FINAL MARKING (pre-review) ══════\n")
print(as.data.frame(marked |> count(dedup_status, dedup_reason, name = "docs") |>
                      arrange(dedup_status, desc(docs))), row.names = FALSE)


# ---- SECTION 5 — REVIEW CSV, AUTOMARK, SPOT-CHECKS ---------------------------

# Transparent suggestions for the review set. Skip decides; this only pre-fills.
review_cl <- cl |> filter(decision == "review")

review_docs <- feat |>
  semi_join(review_cl, by = c("fac", "meeting_date")) |>
  left_join(review_cl |> select(fac, meeting_date, type, n, kinds_str),
            by = c("fac", "meeting_date"))

sugg <- review_docs |>
  group_by(fac, meeting_date) |>
  summarise(
    n_docs         = n(),
    is_format_pair = any(str_detect(doc, "\\.txt\\.csv$")) & any(str_detect(doc, "\\.pdf\\.pdf$")),
    has_approved   = any(str_detect(str_to_lower(opening_150), "^approved|approved [a-z]+ \\d")),
    n_agenda       = sum(str_detect(str_to_lower(opening_150), "agenda item|^agenda")),
    .groups = "drop") |>
  mutate(suggested = case_when(
    has_approved                      ~ "date_error",    # e.g. FAC 732: approval date extracted
    is_format_pair                    ~ "collapse",      # e.g. FAC 935: .txt.csv + .pdf.pdf
    n_agenda >= 1 & n_agenda < n_docs ~ "collapse",      # minutes embedded in a later agenda
    TRUE                              ~ ""))             # genuinely undecided — Skip calls it

review_out <- review_docs |>
  left_join(sugg |> select(fac, meeting_date, suggested), by = c("fac", "meeting_date")) |>
  arrange(fac, meeting_date, corpus, doc) |>
  transmute(fac, hospital, meeting_date, type, n,
            cluster_kinds = kinds_str, corpus, tier, doc, opening_150,
            suggested, decision = "", note = "")

write.csv(review_out, REVIEW_CSV, row.names = FALSE)
log_info(sprintf("Review CSV written: %s (%d rows / %d clusters)",
                 REVIEW_CSV, nrow(review_out), nrow(review_cl)))
cat(sprintf("\nReview CSV: %s  (%d clusters, %d docs)\n",
            REVIEW_CSV, nrow(review_cl), nrow(review_out)))

# Automark: regenerable intermediate the apply script overlays the review onto.
automark <- marked |>
  select(corpus, fac, meeting_date, doc, tier, hospital, dedup_eligible,
         dedup_status, dedup_reason)
saveRDS(automark, AUTOMARK_RDS)
log_info(sprintf("Automark written: %s (%d rows)", AUTOMARK_RDS, nrow(automark)))

# Named spot-checks — confirm the rule did the right thing on the known cases.
cat("\n══════ SPOT-CHECKS ══════\n")
spot <- tribble(
  ~fac,  ~meeting_date,  ~expect,
  "624", "2024-06-24",   "KEEP (both Board, 5:30 vs 2:30 PM)",
  "719", "2025-06-24",   "COLLAPSE (UNKNOWN_DATE twin)",
  "951", "2023-06-21",   "KEEP (Pre/Annual/Post)",
  "732", "2023-03-30",   "single doc, no cluster (date corrections resolved it)",
)
for (i in seq_len(nrow(spot))) {
  s <- marked |> filter(fac == spot$fac[i], meeting_date == as.Date(spot$meeting_date[i]))
  cat(sprintf("\nFAC %s / %s — expect %s\n", spot$fac[i], spot$meeting_date[i], spot$expect[i]))
  print(as.data.frame(s |> select(corpus, doc, dedup_status, dedup_reason)), row.names = FALSE)
}

cat("\n══════ NEXT ══════\n")
cat("Nothing written to a corpus. Review the 17 clusters in dedup_resolver_review.csv,\n")
cat("fill the 'decision' column (collapse / keep / date_error), route any date_error\n")
cat("rows to minutes_date_overrides.csv, then run minutes_dedup_apply.R.\n")
