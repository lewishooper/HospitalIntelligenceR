# minutes_geraldton_manual_corrections.R
# Purpose: Apply Skip's manual review corrections to the Geraldton (FAC 662)
#          classify review pass, WITHOUT touching the original audit file or
#          deleting any source documents (mark-don't-delete).
#
# Context: minutes_classify.R (review mode) classified all 93 Geraldton
# documents. Skip's manual review (July 28, 2026) confirmed:
#   - medical-staff-bylaws.docx  -> doc_class "other", correctly excluded.
#     No action needed.
#   - by-laws-no.-4.pdf          -> doc_class "minutes" (INCORRECT). This is
#     a bylaws document, not board minutes. The classifier likely matched on
#     motion-to-amend language ("moved / seconded / carried" appears in
#     bylaws amendment sections too) plus incidental header-like phrasing.
#     Manually corrected to corpus_include = FALSE here.
#   - The 4 "mixed" docs         -> confirmed genuine AGM minutes bundled
#     with other material; already corpus_include = TRUE. No action needed.
#   - september-15-2020-bod-minutes.pdf (doc_class "needs_ocr") -> confirmed
#     genuine minutes, just needs OCR. Handled separately by
#     minutes_geraldton_ocr_fix.R — NOT corrected here, since this script
#     only relabels documents already classified; a needs_ocr row has no
#     usable text yet to reclassify.
#
# This script does not delete, move, or modify medical-staff-bylaws.docx or
# by-laws-no.-4.pdf on disk. Both stay in the extracted folder — excluding a
# document from the corpus is a metadata decision, not a file-removal one,
# per project convention (see FAC 644 duplicate handling in
# minutes_merge_corpus.R for the same pattern: filtered at the data level,
# never deleted from source).
#
# Run from: E:/HospitalIntelligenceR (project root)
# Input:    roles/minutes/outputs/minutes_corpus_audit_geraldton_review.csv
# Output:   roles/minutes/outputs/minutes_corpus_audit_geraldton_review_corrected.csv
#           roles/minutes/outputs/geraldton_manual_overrides.csv  (audit trail)

rm(list = ls())

library(dplyr)

source("core/logger.R")
init_logger(role = "minutes")

REVIEW_FILE    <- "roles/minutes/outputs/minutes_corpus_audit_geraldton_review.csv"
CORRECTED_FILE <- "roles/minutes/outputs/minutes_corpus_audit_geraldton_review_corrected.csv"
OVERRIDE_FILE  <- "roles/minutes/outputs/geraldton_manual_overrides.csv"

# ── 1. Manual override table ────────────────────────────────────────────────
# One row per human correction. Adding a future one-off correction means
# adding a row here — never editing the classifier's output directly.
overrides <- data.frame(
  fac               = "662",
  filename          = "by-laws-no.-4.pdf",
  original_doc_class = "minutes",
  corrected_doc_class = "bylaws_not_minutes",
  corrected_corpus_include = FALSE,
  override_reason   = paste(
    "Manual review by Skip, July 28, 2026: document is hospital bylaws,",
    "not board minutes. Classifier false-positive, likely triggered by",
    "motion-to-amend language (moved/seconded/carried) appearing in a",
    "bylaws amendment context."
  ),
  reviewed_by       = "Skip",
  review_date       = as.character(Sys.Date()),
  stringsAsFactors  = FALSE
)

write.csv(overrides, OVERRIDE_FILE, row.names = FALSE)
log_info(sprintf("Manual override audit trail written: %s", OVERRIDE_FILE))

# ── 2. Load review audit and apply corrections ──────────────────────────────
if (!file.exists(REVIEW_FILE)) {
  stop(sprintf(
    "Review file not found: %s — run minutes_classify.R in review mode first.",
    REVIEW_FILE
  ))
}

review <- read.csv(REVIEW_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

corrected <- review |>
  left_join(
    overrides |> select(fac, filename, corrected_doc_class,
                        corrected_corpus_include, override_reason),
    by = c("fac", "filename")
  ) |>
  mutate(
    manual_override = !is.na(corrected_doc_class),
    doc_class       = ifelse(manual_override, corrected_doc_class, doc_class),
    corpus_include  = ifelse(manual_override, corrected_corpus_include, corpus_include),
    override_reason = ifelse(manual_override, override_reason, "")
  ) |>
  select(-corrected_doc_class, -corrected_corpus_include)

n_overridden <- sum(corrected$manual_override)
log_info(sprintf("Applied %d manual override(s) to review audit", n_overridden))

# ── 3. Write corrected file — original review file is untouched ────────────
write.csv(corrected, CORRECTED_FILE, row.names = FALSE)

# ── 4. Summary ────────────────────────────────────────────────────────────
cat(strrep("=", 72), "\n")
cat("  GERALDTON MANUAL CORRECTIONS — SUMMARY\n")
cat(strrep("=", 72), "\n")
cat(sprintf("  Rows reviewed        : %d\n", nrow(review)))
cat(sprintf("  Manual overrides     : %d\n", n_overridden))
cat("\n  Overridden row(s):\n")
print(corrected |> filter(manual_override) |>
        select(fac, filename, doc_class, corpus_include, override_reason))
cat(sprintf("\n  corpus_include TRUE (post-correction): %d of %d\n",
            sum(corrected$corpus_include), nrow(corrected)))
cat(sprintf("  Corrected file written to: %s\n", CORRECTED_FILE))
cat(sprintf("  Override audit trail    : %s\n", OVERRIDE_FILE))
cat(strrep("=", 72), "\n")

log_run_summary()