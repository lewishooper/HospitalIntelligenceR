# ==============================================================================
# minutes_dedup_apply.R
# roles/minutes/scripts/minutes_dedup_apply.R
#
# PURPOSE
#   Close deduplication. Overlays the hand-filled review decisions onto the
#   automark produced by minutes_dedup_resolver.R, validates the combined
#   marking, then writes the deduplicated corpus.
#
#   This is the ONLY script in the dedup chain that produces a corpus intended
#   for analysis. Everything upstream marks; this filters.
#
# INPUTS
#   minutes_dedup_automark.rds   doc-level marking from the resolver (3,803 rows)
#   dedup_resolver_review.csv    the 16 review clusters, hand-filled
#   minutes_legacy_final.rds     source corpora — the automark carries only keys
#   minutes_current_dated.rds      and marking, so full_text is rejoined here
#
# OUTPUTS
#   minutes_dedup_final.rds      deduplicated corpus (dedup_status != "drop")
#   minutes_dedup_marked.rds     ALL documents with final marking, including
#                                drops — the audit trail. Nothing is deleted;
#                                every drop remains inspectable and reversible.
#
# CLUSTER DECISIONS ACCEPTED IN THE REVIEW CSV
#   keep      all documents in the cluster are distinct meetings — all retained
#   collapse  one meeting captured more than once — the winner rule selects one
#             canonical document, the rest are marked drop
#   split     MIXED cluster: some documents are duplicates of each other AND at
#             least one is a distinct meeting. Cannot be expressed at cluster
#             level, so each row carries its own doc_action (keep / drop).
#             Example: FAC 976 2017-06-20 — a legacy/current duplicate pair plus
#             a separate meeting filed the same day.
#   date_error  NOT accepted here. These belong in minutes_date_overrides.csv;
#             the script halts if any remain. A wrong date is a dating problem
#             masquerading as a duplicate, and collapsing it would destroy a
#             real meeting while leaving the date wrong.
#
# WINNER RULE (collapse clusters) — identical to the resolver, deliberately.
#   readable head > non-placeholder filename > non-_vN filename > tier > name.
#   Every test is a proxy for which capture of the meeting is the better text.
#   Since a collapse asserts the documents ARE the same meeting, content is
#   equivalent by assumption and only capture quality differs.
#
# HALT CONDITIONS (all checked BEFORE anything is written)
#   - any blank or unrecognised decision
#   - any date_error decision still present
#   - any split cluster with a missing or unrecognised doc_action
#   - any split cluster where every document is marked drop (would erase the
#     meeting entirely)
#   - any review document not found in the automark (stale CSV)
#   - any surviving fac + meeting_date collision not explicitly authorised
#   - final row count not reconciling against the input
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
AUTOMARK_RDS <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_dedup_automark.rds")
REVIEW_CSV   <- file.path(PROJECT_ROOT, "roles/minutes/outputs/dedup_resolver_review.csv")
LEGACY_PATH  <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_legacy_final.rds")
CURRENT_PATH <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_current_dated.rds")

MARKED_RDS   <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_dedup_marked.rds")
FINAL_RDS    <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_dedup_final.rds")

stopifnot(file.exists(AUTOMARK_RDS), file.exists(REVIEW_CSV),
          file.exists(LEGACY_PATH),  file.exists(CURRENT_PATH))

# Collected for the run summary printed at the very end, so the last thing on
# screen is the whole story rather than the tail of the last operation.
S <- list()

halt <- function(msg, detail = NULL) {
  log_error(msg)
  cat("\n\n══════ HALTED ══════\n")
  cat(msg, "\n")
  if (!is.null(detail) && nrow(detail) > 0) {
    cat("\nOffending rows:\n")
    print(as.data.frame(detail), row.names = FALSE)
  }
  cat("\nNOTHING WAS WRITTEN. Fix the above and re-run.\n")
  stop(msg, call. = FALSE)
}


# ---- SECTION 1 — LOAD --------------------------------------------------------

automark <- readRDS(AUTOMARK_RDS) |> mutate(fac = as.character(fac))
review   <- read.csv(REVIEW_CSV, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

S$n_automark <- nrow(automark)
S$n_review_rows <- nrow(review)

# The review CSV is hand-edited, so its schema is not guaranteed. Check before
# relying on it rather than letting a missing column fail obscurely later.
need_review <- c("fac", "meeting_date", "corpus", "doc", "decision")
missing_cols <- setdiff(need_review, names(review))
if (length(missing_cols) > 0)
  halt(sprintf("Review CSV is missing required column(s): %s",
               paste(missing_cols, collapse = ", ")))

# doc_action is only required if a split decision is present, but normalise it
# now so downstream code can assume the column exists.
if (!"doc_action" %in% names(review)) review$doc_action <- ""

review <- review |>
  mutate(
    decision   = str_trim(str_to_lower(as.character(decision))),
    doc_action = str_trim(str_to_lower(as.character(doc_action))),
    doc_action = if_else(is.na(doc_action), "", doc_action)
  )

# Dates in a hand-edited CSV may come back in whatever format the editor used.
# Excel silently rewrites ISO dates to locale format; parse both rather than
# assume, and halt if any row cannot be read at all.
parse_flex <- function(x) {
  d <- suppressWarnings(as.Date(x, format = "%Y-%m-%d"))
  d2 <- suppressWarnings(as.Date(x, format = "%m/%d/%Y"))
  coalesce(d, d2)
}
review <- review |> mutate(meeting_date = parse_flex(meeting_date))

if (any(is.na(review$meeting_date)))
  halt("Review CSV has unparseable meeting_date values.",
       review |> filter(is.na(meeting_date)) |> select(fac, doc, decision))

review_cl <- review |> distinct(fac, meeting_date, decision)
S$n_review_clusters <- nrow(review_cl)


# ---- SECTION 2 — VALIDATE THE REVIEW -----------------------------------------

# --- 2a: one decision per cluster.
multi <- review_cl |> count(fac, meeting_date, name = "n_dec") |> filter(n_dec > 1)
if (nrow(multi) > 0)
  halt("Cluster(s) carry more than one decision value. The decision column is per-cluster: every row of a cluster must hold the same value.",
       multi)

# --- 2b: no blanks.
blanks <- review_cl |> filter(decision == "" | is.na(decision))
if (nrow(blanks) > 0)
  halt(sprintf("%d cluster(s) have no decision.", nrow(blanks)), blanks)

# --- 2c: no date_error survivors.
VALID_DECISIONS <- c("keep", "collapse", "split")
de <- review_cl |> filter(decision == "date_error")
if (nrow(de) > 0)
  halt(sprintf("%d cluster(s) are still marked date_error. Add rows to analysis/data/minutes_date_overrides.csv, run minutes_apply_date_overrides.R, then re-run the candidates and resolver scripts before applying.",
               nrow(de)), de)

# --- 2d: nothing unrecognised.
bad <- review_cl |> filter(!decision %in% VALID_DECISIONS)
if (nrow(bad) > 0)
  halt(sprintf("Unrecognised decision value(s). Valid: %s",
               paste(VALID_DECISIONS, collapse = ", ")), bad)

# --- 2e: split clusters need a valid doc_action on EVERY row.
split_rows <- review |> filter(decision == "split")
if (nrow(split_rows) > 0) {
  bad_da <- split_rows |> filter(!doc_action %in% c("keep", "drop"))
  if (nrow(bad_da) > 0)
    halt("Split cluster row(s) have a missing or unrecognised doc_action. Every row of a split cluster needs keep or drop.",
         bad_da |> select(fac, meeting_date, corpus, doc, doc_action))
  
  # A split that drops everything would erase the meeting. Guard it.
  wiped <- split_rows |>
    group_by(fac, meeting_date) |>
    summarise(n = n(), n_keep = sum(doc_action == "keep"), .groups = "drop") |>
    filter(n_keep == 0)
  if (nrow(wiped) > 0)
    halt("Split cluster(s) mark every document drop, which would erase the meeting.",
         wiped)
}

# --- 2f: doc_action on a NON-split cluster is almost certainly a mistake.
stray_da <- review |> filter(decision != "split", doc_action != "")
if (nrow(stray_da) > 0)
  halt("doc_action is set on rows whose cluster decision is not split. doc_action is only read for split clusters — either change the decision to split or clear doc_action.",
       stray_da |> select(fac, meeting_date, doc, decision, doc_action))

# --- 2g: every review document must exist in the automark.
orphans <- review |>
  anti_join(automark, by = c("corpus", "fac", "doc"))
if (nrow(orphans) > 0)
  halt("Review CSV references document(s) absent from the automark. The CSV is stale relative to the resolver — re-run minutes_dedup_resolver.R and re-merge your decisions.",
       orphans |> select(fac, meeting_date, corpus, doc))

# --- 2h: the automark should be holding exactly these documents for review.
held <- automark |> filter(dedup_status == "review")
if (nrow(held) != nrow(review)) {
  log_warning(sprintf("Automark holds %d documents for review; CSV has %d rows.",
                      nrow(held), nrow(review)))
  unresolved <- held |> anti_join(review, by = c("corpus", "fac", "doc"))
  if (nrow(unresolved) > 0)
    halt("Document(s) held for review in the automark have no row in the review CSV. They would be left with dedup_status = review and silently excluded.",
         unresolved |> select(fac, meeting_date, corpus, doc))
}

S$n_dec_keep     <- sum(review_cl$decision == "keep")
S$n_dec_collapse <- sum(review_cl$decision == "collapse")
S$n_dec_split    <- sum(review_cl$decision == "split")

cat("\n══════ REVIEW VALIDATED ══════\n")
cat(sprintf("%d clusters / %d documents — keep %d, collapse %d, split %d\n",
            nrow(review_cl), nrow(review),
            S$n_dec_keep, S$n_dec_collapse, S$n_dec_split))


# ---- SECTION 3 — RESOLVE THE REVIEW DECISIONS --------------------------------

# The winner rule needs the opening text and tier, which the automark does not
# carry. Rebuild the snippet from the source corpora for the review documents
# only — a targeted read, not a full rejoin.

legacy  <- readRDS(LEGACY_PATH)  |> mutate(fac = as.character(fac))
current <- readRDS(CURRENT_PATH) |> mutate(fac = as.character(fac))

mk_snip <- function(x) str_trim(str_replace_all(substr(x, 1, 150), "\\s+", " "))

text_min <- bind_rows(
  legacy  |> transmute(corpus = "legacy",  fac, doc = legacy_filename,
                       opening_150 = mk_snip(full_text)),
  current |> transmute(corpus = "current", fac, doc = filename,
                       opening_150 = mk_snip(full_text))
)

# Same meeting_kind logic as the resolver — an unreadable head loses the winner
# comparison but is never treated as evidence of a distinct meeting.
readable_head <- function(op) {
  o <- str_to_lower(op)
  str_detect(o, "annual|special|inaugural|organizational|regular|board of directors|board meeting|meeting of the board")
}

tier_rank <- c(minutesonly = 1L, summary = 2L, prescreen = 3L, remainder = 4L, legacy = 5L)

rev_docs <- review |>
  select(fac, meeting_date, corpus, doc, decision, doc_action) |>
  left_join(automark |> select(corpus, fac, doc, tier), by = c("corpus", "fac", "doc")) |>
  left_join(text_min, by = c("corpus", "fac", "doc"))

if (any(is.na(rev_docs$opening_150)))
  halt("Could not recover opening text for review document(s) from the source corpora.",
       rev_docs |> filter(is.na(opening_150)) |> select(fac, meeting_date, corpus, doc))

# --- keep clusters: everything survives.
res_keep <- rev_docs |>
  filter(decision == "keep") |>
  transmute(corpus, fac, doc,
            dedup_status = "keep", dedup_reason = "review_keep_distinct")

# --- collapse clusters: winner rule picks one canonical document.
res_collapse <- rev_docs |>
  filter(decision == "collapse") |>
  mutate(is_placeholder = str_detect(str_to_lower(doc), "unknown_date"),
         is_vN          = str_detect(doc, "_v\\d+\\."),
         readable       = readable_head(opening_150),
         trank          = coalesce(unname(tier_rank[tier]), 9L)) |>
  group_by(fac, meeting_date) |>
  arrange(desc(readable), is_placeholder, is_vN, trank, doc, .by_group = TRUE) |>
  mutate(is_keeper = row_number() == 1L) |>
  ungroup() |>
  transmute(corpus, fac, doc,
            dedup_status = if_else(is_keeper, "keep", "drop"),
            dedup_reason = if_else(is_keeper, "review_collapse_canonical",
                                   "review_collapse_double"))

# --- split clusters: the human decided document by document.
res_split <- rev_docs |>
  filter(decision == "split") |>
  transmute(corpus, fac, doc,
            dedup_status = doc_action,
            dedup_reason = if_else(doc_action == "keep",
                                   "review_split_distinct",
                                   "review_split_double"))

resolved <- bind_rows(res_keep, res_collapse, res_split)

if (nrow(resolved) != nrow(review))
  halt(sprintf("Resolution produced %d rows from %d review rows — the two must match.",
               nrow(resolved), nrow(review)))
if (any(duplicated(resolved |> select(corpus, fac, doc))))
  halt("Resolution produced duplicate document keys.",
       resolved |> filter(duplicated(resolved |> select(corpus, fac, doc))))

S$n_review_keep  <- sum(resolved$dedup_status == "keep")
S$n_review_drop  <- sum(resolved$dedup_status == "drop")


# ---- SECTION 4 — OVERLAY ONTO THE AUTOMARK -----------------------------------

marked <- automark |>
  rows_update(resolved, by = c("corpus", "fac", "doc"), unmatched = "ignore")

# Nothing should be left in the review state.
still_review <- marked |> filter(dedup_status == "review")
if (nrow(still_review) > 0)
  halt(sprintf("%d document(s) remain marked review after the overlay.", nrow(still_review)),
       still_review |> select(fac, meeting_date, corpus, doc))

if (!all(marked$dedup_status %in% c("keep", "drop")))
  halt("Marking contains a status other than keep/drop after the overlay.",
       marked |> filter(!dedup_status %in% c("keep", "drop")) |>
         select(fac, meeting_date, corpus, doc, dedup_status))

if (nrow(marked) != nrow(automark))
  halt(sprintf("Overlay changed the row count: %d in, %d out.",
               nrow(automark), nrow(marked)))


# ---- SECTION 5 — THE COLLISION ASSERTION -------------------------------------
#
# The point of the whole exercise: after dedup, a surviving fac + meeting_date
# collision must be one somebody explicitly authorised. Multiple documents on
# one date are legitimate — AGM stacks, same-day special-plus-regular meetings —
# but ONLY where a rule or a human said so. An unexplained collision means a
# duplicate slipped through.

AUTHORISED_KEEP_REASONS <- c(
  "distinct_meeting_types",     # resolver: >= 2 positively-identified kinds
  "distinct_meeting_times",     # resolver: >= 2 distinct start times
  "review_keep_distinct",       # human: cluster is distinct meetings
  "review_split_distinct"       # human: this document within a mixed cluster
)

kept <- marked |> filter(dedup_status == "keep", dedup_eligible)

collisions <- kept |>
  group_by(fac, meeting_date) |>
  filter(n() > 1) |>
  ungroup()

unauthorised <- collisions |>
  filter(is.na(dedup_reason) | !dedup_reason %in% AUTHORISED_KEEP_REASONS)

if (nrow(unauthorised) > 0)
  halt(sprintf("%d surviving document(s) collide on fac + meeting_date without an authorising reason. Each is a duplicate that was not resolved.",
               nrow(unauthorised)),
       unauthorised |> select(fac, meeting_date, corpus, doc, dedup_reason) |>
         arrange(fac, meeting_date))

S$n_authorised_collisions <- collisions |> distinct(fac, meeting_date) |> nrow()
S$n_collision_docs <- nrow(collisions)


# ---- SECTION 6 — REBUILD THE CORPUS ------------------------------------------
#
# The automark carries keys and marking only. Rejoin the full source rows so the
# final corpus holds full_text and every extraction column, then filter.

legacy_full <- legacy |>
  mutate(corpus = "legacy", doc = legacy_filename)
current_full <- current |>
  mutate(corpus = "current", doc = filename)

full_stack <- bind_rows(legacy_full, current_full)

if (nrow(full_stack) != nrow(marked))
  halt(sprintf("Source corpora hold %d documents; the marking holds %d.",
               nrow(full_stack), nrow(marked)))

final_marked <- full_stack |>
  left_join(marked |> select(corpus, fac, doc, dedup_status, dedup_reason),
            by = c("corpus", "fac", "doc"))

if (any(is.na(final_marked$dedup_status)))
  halt("Document(s) in the source corpora carry no marking after the join.",
       final_marked |> filter(is.na(dedup_status)) |>
         select(corpus, fac, doc))

final <- final_marked |> filter(dedup_status != "drop")

S$n_total  <- nrow(final_marked)
S$n_keep   <- sum(final_marked$dedup_status == "keep")
S$n_drop   <- sum(final_marked$dedup_status == "drop")
S$n_final  <- nrow(final)

if (S$n_keep + S$n_drop != S$n_total)
  halt("Keep and drop counts do not sum to the total.")
if (S$n_final != S$n_keep)
  halt("Final corpus row count does not match the keep count.")


# ---- SECTION 7 — WRITE -------------------------------------------------------

saveRDS(final_marked, MARKED_RDS)
log_info(sprintf("Marked corpus written: %s (%d rows)", MARKED_RDS, nrow(final_marked)))

saveRDS(final, FINAL_RDS)
log_info(sprintf("Deduplicated corpus written: %s (%d rows)", FINAL_RDS, nrow(final)))


# ---- SECTION 8 — RUN SUMMARY -------------------------------------------------
#
# Everything worth reading, in one block, at the end.

fmt <- function(n) formatC(n, big.mark = ",", format = "d")

cat("\n\n")
cat("══════════════════════════════════════════════════════════════\n")
cat("  MINUTES DEDUPLICATION — APPLIED\n")
cat("══════════════════════════════════════════════════════════════\n\n")

cat(sprintf("  INPUT           %s documents (legacy %s + current %s)\n",
            fmt(S$n_total), fmt(nrow(legacy_full)), fmt(nrow(current_full))))

cat(sprintf("\n  REVIEW          %s clusters / %s documents\n",
            fmt(S$n_review_clusters), fmt(S$n_review_rows)))
cat(sprintf("                  keep %d · collapse %d · split %d\n",
            S$n_dec_keep, S$n_dec_collapse, S$n_dec_split))
cat(sprintf("                  resolved to %s keep / %s drop\n",
            fmt(S$n_review_keep), fmt(S$n_review_drop)))

cat("\n  FINAL MARKING\n")
print(as.data.frame(
  final_marked |> count(dedup_status, dedup_reason, name = "docs") |>
    arrange(dedup_status, desc(docs))
), row.names = FALSE)

cat(sprintf("\n  AUTHORISED COLLISIONS\n"))
cat(sprintf("                  %s dates retain %s documents\n",
            fmt(S$n_authorised_collisions), fmt(S$n_collision_docs)))
cat("                  (AGM stacks and same-day distinct meetings)\n")

cat(sprintf("\n  RESULT          %s kept · %s dropped\n", fmt(S$n_keep), fmt(S$n_drop)))
cat(sprintf("                  %s documents in the deduplicated corpus\n", fmt(S$n_final)))
cat(sprintf("                  %.1f%% of input retained\n", 100 * S$n_final / S$n_total))

cat("\n  OUTPUTS\n")
cat(sprintf("                  %s\n", basename(FINAL_RDS)))
cat(sprintf("                  %s  (audit trail — includes drops)\n", basename(MARKED_RDS)))

cat("\n  NEXT            Build minutes_analytical_master.rds\n")
cat("                  (gated on the LH prior corpus decision)\n")
cat("\n══════════════════════════════════════════════════════════════\n\n")