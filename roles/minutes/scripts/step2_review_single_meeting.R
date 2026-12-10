## step2_review_single_meeting.R
##
## Helper (Aug 31, 2026, per Skip's request): given a meeting_id, run
## Stage 0 extraction and Stage 2 domain-match classification against
## EVERY unit in that one meeting -- not a sample -- so the full set of
## classified decisions can be reviewed in their real sequence/context.
##
## Skip's own framing of the bar for this tool: "as long as I can pass a
## properly formatted meeting_id to the helper function and receive the
## full breakdown of that meeting that passes through
## step2_domain_match_poc.R I am happy."
##
## DESIGN NOTE 1 -- does NOT read outputs/working/stage0_batch_units.csv.
## That file is a 1000-meeting SAMPLE (see step0_batch_run.R); the
## meeting you want to inspect may not be in it. Instead, this extracts
## Stage 0 fresh from the meeting's own full_text (via extract_stage0()
## in step0_extract_structure_REVISED.R, sourced below), so this works
## for ANY real meeting_id in the corpus, sampled or not, without
## depending on or waiting for a full batch re-run.
##
## DESIGN NOTE 2 -- same-day AGM stacks. Per the Standing Dedup Design
## (MINUTES_STATE.md), a meeting_id (fac + meeting_date) can resolve to
## MORE than one real document (get_meeting_fulltext.R surfaces this,
## doesn't hide it). Each matching document is processed SEPARATELY --
## its own Stage 0 extraction, its own unit_id sequence starting at 1 --
## full_text from multiple documents is never concatenated before
## extraction, since that would corrupt Stage 0's heading/structure
## parsing (headings from one document could be mistaken for
## subsections of another). Output rows are tagged with `doc_index` and
## `filename` so a multi-document meeting's rows can be told apart.
##
## DESIGN NOTE 3 -- uses the same shared classification core
## (step2_classify_core.R) as step2_domain_match_poc_REVISED.R, so this
## tool's per-unit classification (prompt, schema, multi-domain-as-rows
## output) can never drift from the sample-based test's. Procedural and
## near-empty units are still extracted and shown (tagged, not sent to
## the LLM) rather than silently dropped, since "see the whole meeting
## in context" is the explicit point of this tool -- a reviewer should
## see the procedural markers in their real place in the sequence too.
##
## Usage:
##   source(file.path(MINUTES_SCRIPTS, "step2_review_single_meeting.R"))
##   result <- review_meeting("952_2021-09-16")
## Writes outputs/step2_meeting_review_<meeting_id>.csv and returns the
## same data.frame invisibly.
##
## REVISION (2026-09-02): fixed an rbind column-count mismatch. Procedural
## and near-empty units build `result_row` BY HAND here (DESIGN NOTE 3's
## "same shared core" guarantee only covers the classify_unit()/
## expand_classification() path taken for real units) -- their hand-built
## data.frame()s didn't get updated when `is_policy_hint` was added to
## expand_classification()'s output in step2_classify_core.R the same
## session, so a meeting with both a classified unit and a procedural/
## near-empty unit produced rows with different column counts and
## do.call(rbind, all_rows) failed. Fixed by adding `is_policy_hint =
## row$is_policy_hint` to both hand-built branches. Flagging the pattern,
## not just the instance: any future column added to expand_classification()
## needs the same manual echo here, since these two branches don't call it.

MINUTES_SCRIPTS <- "E:/HospitalIntelligenceR/roles/minutes/scripts"

source(file.path(MINUTES_SCRIPTS, "step2_classify_core.R"))
source(file.path(MINUTES_SCRIPTS, "get_meeting_fulltext.R"))
source(file.path(MINUTES_SCRIPTS, "step0_extract_structure_REVISED.R"))

review_meeting <- function(meeting_id, domain_model = "qwen3:32b", write_output = TRUE) {
  docs <- get_meeting_fulltext(meeting_id)
  
  tax_loaded <- load_taxonomy()
  taxonomy <- tax_loaded$taxonomy
  domains <- tax_loaded$domains
  domain_block <- build_domain_block(taxonomy)
  domain_system <- build_domain_system(domain_block)
  domain_schema <- build_domain_schema(domains)
  
  all_rows <- vector("list", 0)
  
  for (d in seq_len(nrow(docs))) {
    doc <- docs[d, ]
    cat("=====================================================\n")
    cat("Document ", d, " of ", nrow(docs), " for meeting_id '", meeting_id, "'",
        if (nrow(docs) > 1) paste0(" (filename: ", doc$filename, ")") else "", "\n", sep = "")
    cat("=====================================================\n")
    
    units <- extract_stage0(doc$full_text, fac = doc$fac, doc_date = doc$meeting_date)
    if (nrow(units) == 0) {
      cat("No units extracted from this document -- skipping.\n\n")
      next
    }
    units$meeting_id <- meeting_id
    
    cat("Extracted ", nrow(units), " units (", sum(units$is_procedural_excluded), " procedural, ",
        sum(!units$is_procedural_excluded), " eligible for domain match )\n\n", sep = "")
    
    for (i in seq_len(nrow(units))) {
      row <- units[i, ]
      label <- ifelse(is.na(row$item_title), row$section_title, row$item_title)
      
      if (isTRUE(row$is_procedural_excluded)) {
        cat(sprintf("[unit %d] PROCEDURAL -- %s (not sent to Stage 2)\n", row$unit_id, label))
        result_row <- data.frame(
          unit_id = row$unit_id, meeting_id = meeting_id, fac = row$fac,
          section_title = row$section_title, subsection_title = row$subsection_title,
          item_title = row$item_title, word_count = row$word_count, domain_hint = row$domain_hint,
          is_policy_hint = row$is_policy_hint,
          domain_rank = 1L, llm_domain = NA_character_, llm_confidence = NA_real_,
          llm_rationale = "procedural -- not sent to Stage 2 (Coding Rule 3)", agrees_with_hint = NA,
          schema_violation = NA_character_, unit_text = row$unit_text,
          stringsAsFactors = FALSE
        )
      } else if (is.na(row$word_count) || row$word_count < 5) {
        cat(sprintf("[unit %d] NEAR-EMPTY (word_count=%s) -- not sent to Stage 2\n",
                    row$unit_id, row$word_count))
        result_row <- data.frame(
          unit_id = row$unit_id, meeting_id = meeting_id, fac = row$fac,
          section_title = row$section_title, subsection_title = row$subsection_title,
          item_title = row$item_title, word_count = row$word_count, domain_hint = row$domain_hint,
          is_policy_hint = row$is_policy_hint,
          domain_rank = 1L, llm_domain = NA_character_, llm_confidence = NA_real_,
          llm_rationale = "near-empty -- not sent to Stage 2", agrees_with_hint = NA,
          schema_violation = NA_character_, unit_text = row$unit_text,
          stringsAsFactors = FALSE
        )
      } else {
        cat(sprintf("[unit %d] %s ... ", row$unit_id, substr(label, 1, 50)))
        res <- classify_unit(row$section_title, row$subsection_title, row$item_title, row$unit_text,
                             domain_system, domain_schema, domain_model)
        if (is.null(res$domains)) {
          cat("FAILED (", res$error, ")\n")
        } else {
          cat(paste(res$domains$domain, collapse = " + "),
              if (!is.na(res$schema_violation)) paste0("  [", res$schema_violation, "]") else "", "\n")
        }
        result_row <- expand_classification(row, res)
      }
      result_row$doc_index <- d
      result_row$filename <- doc$filename
      all_rows[[length(all_rows) + 1]] <- result_row
    }
    cat("\n")
  }
  
  if (length(all_rows) == 0) {
    stop("\n\nNo units extracted from any document matching meeting_id '", meeting_id, "'.\n",
         call. = FALSE)
  }
  final <- do.call(rbind, all_rows)
  
  if (isTRUE(write_output)) {
    dir.create(MINUTES_OUTPUTS, showWarnings = FALSE, recursive = TRUE)
    safe_id <- gsub("[^A-Za-z0-9_-]", "_", meeting_id)
    out_csv <- file.path(MINUTES_OUTPUTS, paste0("step2_meeting_review_", safe_id, ".csv"))
    write.csv(final, out_csv, row.names = FALSE, na = "")
    cat("Saved full meeting review:\n  ", out_csv, "\n", sep = "")
  }
  
  n_units <- nrow(final[!duplicated(final[, c("doc_index", "unit_id")]), , drop = FALSE])
  n_two_domain <- sum(final$domain_rank == 2)
  cat("\n=====================================================\n")
  cat("MEETING REVIEW COMPLETE -- ", meeting_id, "\n", sep = "")
  cat("=====================================================\n")
  cat(nrow(docs), " document(s), ", n_units, " total units, ", nrow(final), " output rows ",
      "(", n_two_domain, " unit(s) got a second domain per Coding Rule 2 -- ",
      "deduplicate on doc_index + unit_id, or filter domain_rank == 1, for a unit-level count).\n",
      sep = "")
  
  invisible(final)
}

if (sys.nframe() == 0) {
  cat("step2_review_single_meeting.R loaded. Example:\n",
      "  result <- review_meeting(\"952_2021-09-16\")\n")
}