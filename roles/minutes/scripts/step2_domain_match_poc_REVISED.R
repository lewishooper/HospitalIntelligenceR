## step2_domain_match_poc.R
## TestCode pilot -- Stage 2 (domain match), small-N prototype/test.
##
## Written: Aug 24, 2026. Answers one specific question, per Skip's
## direction that thread: does a REAL LLM domain classifier meaningfully
## beat the Stage 0 `domain_hint` keyword dictionary at matching extracted
## units to the taxonomy's domains -- on coverage, and (via the
## rationale/quote fields, for your own manual spot-check) on
## plausibility?
##
## This is deliberately NOT the production Stage 2 build. It's a ~100-unit
## test to get a real read before deciding whether/how to build Stage 2
## properly (batching strategy across ~1000 meetings' worth of units,
## model choice, cost/runtime at full scale, edge-case handling). If this
## looks promising, that's a separate follow-on design conversation.
##
## PREREQUISITE: run step0_batch_run.R first -- this script reads its
## outputs/working/stage0_batch_units.csv output and samples from it.
## Don't run this against a stale units file from an older/smaller run.
##
## Unlike step0's scripts, this one calls a real LLM (via Ollama, same
## host/pattern as step3c_two_pass.R) -- so it needs httr2/jsonlite, not
## base R only. Stage 0's "base R only" convention (project decision #5)
## was specific to the deterministic extractor; Stage 2 was always meant
## to involve real model calls per the funnel design.
##
## Output (both in E:/HospitalIntelligenceR/roles/minutes/outputs):
##   step2_domain_match_test_<model_tag>.csv    -- one row per
##     unit-DOMAIN match (see the Aug 31 multi-domain revision note below
##     -- a unit with 2 domains produces 2 rows, tagged domain_rank 1/2),
##     with domain_hint alongside llm_domain / llm_confidence /
##     llm_rationale and an agrees_with_hint flag.
##   step2_domain_match_summary_<model_tag>.txt -- the same numbers the
##     console SUMMARY block prints, written to a file. Open/paste THIS
##     if console output ever gets cut off.
##
## ---------------------------------------------------------------------
## REVISION (2026-08-31): three changes this session.
##   1. **Multi-domain output built.** Coding Rule 2 (up to 2 domains per
##      unit) was settled Aug 27 but never implemented -- the schema was a
##      single string enum. The actual prompt/schema/classification logic
##      is now in the shared `step2_classify_core.R` (sourced below), NOT
##      duplicated here, specifically so this script and the new
##      `step2_review_single_meeting.R` helper can never drift on how a
##      unit gets classified. A multi-domain result is now represented as
##      MULTIPLE ROWS (`domain_rank` 1/2), not extra columns -- see
##      `step2_classify_core.R`'s own header comment for the full
##      reasoning (Paper 2's domain-level aggregation, the existing
##      `unit_id`-non-uniqueness precedent, house style). Cost, not
##      hidden: `nrow(final)` is no longer the unit count -- see the
##      SUMMARY block below, which computes unit-level stats by
##      filtering to `domain_rank == 1` explicitly rather than assuming
##      one row per unit.
##   2. **Path handling rewritten**, same convention as `step0_batch_run.R`'s
##      Aug 31 revision: `here::here()` dropped for explicit absolute
##      paths (`MINUTES_SCRIPTS`/`MINUTES_OUTPUTS`/`MINUTES_OUTPUTS_WORKING`,
##      defined in `step2_classify_core.R` and reused here) -- no `data/`
##      folder, `working/stage0_batch_units.csv` now
##      `outputs/working/stage0_batch_units.csv`, and this script's own
##      outputs write directly to `outputs/` rather than `here::here("outputs")`.
##   3. **`PROCEDURAL_EXCLUDED_KEYWORDS` re-sync fixed.** This script's
##      local read-only copy (for the procedural-accounting report below)
##      had drifted stale -- still listed "OTHER BUSINESS" (removed from
##      step0's real list this session) and was missing the In-Camera/
##      Closed Session entries (added back to step0's real list this
##      session). Now lives once in `step2_classify_core.R`, sourced here
##      rather than re-typed, so this specific class of drift (the same
##      kind that caused the "Corporate/Constitutional" bug) can't
##      recur silently.
## ---------------------------------------------------------------------
##
## Prior revision history (Aug 24-28) trimmed from this header for length
## -- see git history / earlier delivered copies for the isTRUE()
## vectorization bug fix, the missing-SUMMARY-block fix, the procedural
## accounting/candidate-keyword-preview addition, and the domain-slug
## canonicalization (all still in effect, just not re-narrated here).

source(file.path("E:/HospitalIntelligenceR/roles/minutes/scripts", "step2_classify_core.R"))

cat("Paths -- scripts:", MINUTES_SCRIPTS, "| outputs:", MINUTES_OUTPUTS, "\n\n")

## ---- Config ----
# Domain model: this is a coarse, 10-way (11-way counting NONE) task --
# v3 (Aug 31) split Governance & Compliance into standalone Compliance/
# Oversight domains -- much less ambiguous than the old 35-way item-level
# search that caused real trouble (T24-style wrong-item false positives).
# Defaulting to qwen3:32b since it showed the best narrative comprehension
# of the models tried so far (step3c_two_pass.R, Aug 19) and this is only
# ~100 calls -- runtime isn't the constraint here, quality of the first
# real read is. To compare against a faster/cheaper model, change this to
# "llama3.1:8b" and re-run -- the output filename is tagged with the
# model name so a second run won't overwrite this one.
domain_model <- "qwen3:32b"

# How many units to test. RAISED to 1000 (2026-09-02, Skip's direction) --
# moving past the small-N sanity check to a real-scale read on both
# coverage/agreement and the domain frequency distribution itself (the
# latter being the actual shape Paper 2's "quantify board effort via
# domain" analysis will use). Cost, made explicit: this is 1000 real
# Ollama calls at qwen3:32b, not 100 -- the "runtime isn't the
# constraint here" comment above was true for a ~100-call smoke test,
# expect meaningfully longer wall-clock time at this scale. Re-run
# step0_batch_run.R FIRST if you haven't already regenerated
# stage0_batch_units.csv at its own larger SAMPLE_SIZE -- this script
# can't draw more units than exist in that file's eligible pool.
SAMPLE_SIZE <- 1000
SAMPLE_SEED <- 43  # deliberately different from step0's seed=42, so this
# is an independent draw, not a re-derivation of it

## ---- Load taxonomy + Stage 0 units ----
tax_loaded <- load_taxonomy()
taxonomy <- tax_loaded$taxonomy
domains <- tax_loaded$domains
cat("Taxonomy domains (", length(domains), "):\n  ", paste(domains, collapse = "\n  "), "\n\n", sep = "")

units_path <- file.path(MINUTES_OUTPUTS_WORKING, "stage0_batch_units.csv")
if (!file.exists(units_path)) {
  stop("\n\nCannot find expected file:\n  ", units_path,
       "\n\nRun step0_batch_run.R first.\n", call. = FALSE)
}
units <- read.csv(units_path, stringsAsFactors = FALSE, na.strings = "")
cat("Loaded", nrow(units), "units from", units_path, "\n\n")

## ---------------------------------------------------------------------
## Domain-identifier sanity check. DOMAIN_KEYWORDS and the taxonomy are
## two independently-maintained files -- exactly the setup that produced
## the "Corporate/Constitutional" drift bug before the slug convention. A
## shared slug space makes that class of bug far less likely, but "far
## less likely" isn't "impossible," so this checks it explicitly rather
## than trusting it silently. Warns, doesn't hard-stop: a mismatch here
## degrades domain_hint's usefulness as a comparison baseline, but
## doesn't block Stage 2's actual LLM classification.
## ---------------------------------------------------------------------
hint_tokens_all <- unique(unlist(strsplit(na.omit(units$domain_hint), "; ", fixed = TRUE)))
unknown_hints <- setdiff(hint_tokens_all, domains)
if (length(unknown_hints) > 0) {
  cat("WARNING: domain_hint contains value(s) not present in taxonomy$domain -- ",
      "DOMAIN_KEYWORDS and the taxonomy have drifted again:\n  ",
      paste(unknown_hints, collapse = ", "), "\n\n", sep = "")
} else {
  cat("Domain-identifier check OK: every domain_hint value found in taxonomy$domain.\n\n")
}

## ---------------------------------------------------------------------
## Procedural accounting. NA-safe, properly vectorized coercion.
## PROCEDURAL_EXCLUDED_KEYWORDS now comes from step2_classify_core.R --
## see that file's header for the Aug 31 re-sync note.
## ---------------------------------------------------------------------
is_procedural <- units$is_procedural_excluded
if (!is.logical(is_procedural)) {
  is_procedural <- toupper(trimws(as.character(is_procedural))) == "TRUE"
}
is_procedural[is.na(is_procedural)] <- FALSE

n_procedural <- sum(is_procedural)
cat("=====================================================\n")
cat("PROCEDURAL ACCOUNTING (full Stage 0 batch, not just the sample)\n")
cat("=====================================================\n")
cat(sprintf("Procedural units (is_procedural_excluded == TRUE): %d of %d (%.1f%%)\n",
            n_procedural, nrow(units), 100 * n_procedural / nrow(units)))

which_keyword <- function(section_title, item_title) {
  hay <- toupper(paste(section_title, item_title))
  hits <- PROCEDURAL_EXCLUDED_KEYWORDS[vapply(PROCEDURAL_EXCLUDED_KEYWORDS,
                                              function(k) grepl(k, hay, fixed = TRUE), logical(1))]
  if (length(hits) == 0) return("(no keyword matched -- check for a section_title/item_title mismatch)")
  paste(hits, collapse = "; ")
}
if (n_procedural > 0) {
  proc_units <- units[is_procedural, , drop = FALSE]
  matched_kw <- mapply(which_keyword, proc_units$section_title, proc_units$item_title)
  cat("  Breakdown by matched keyword (a unit can match more than one):\n")
  print(sort(table(matched_kw), decreasing = TRUE))
}

## Candidate expansion preview -- diagnostic only, does NOT change what
## gets excluded. Whether to actually add these to
## step0_extract_structure_REVISED.R is a scope decision, not made here.
CANDIDATE_PROCEDURAL_KEYWORDS <- c(
  "ROLL CALL", "CONFIRMATION OF QUORUM", "CONSENT AGENDA",
  "NEXT MEETING", "DATE OF NEXT MEETING", "ROUND TABLE",
  "TERMINATION OF MEETING", "APPROVAL OF MINUTES", "CONFIRMATION OF AGENDA"
)
not_excluded <- units[!is_procedural, , drop = FALSE]
candidate_hit <- function(section_title, item_title) {
  hay <- toupper(paste(section_title, item_title))
  any(vapply(CANDIDATE_PROCEDURAL_KEYWORDS, function(k) grepl(k, hay, fixed = TRUE), logical(1)))
}
is_candidate <- if (nrow(not_excluded) > 0) {
  mapply(candidate_hit, not_excluded$section_title, not_excluded$item_title)
} else logical(0)
n_candidate <- sum(is_candidate)
cat(sprintf("\nCandidate additional procedural-like units NOT currently excluded: %d of %d eligible (%.1f%%)\n",
            n_candidate, nrow(not_excluded), 100 * n_candidate / max(1, nrow(not_excluded))))
cat("  (checked against:", paste(CANDIDATE_PROCEDURAL_KEYWORDS, collapse = ", "), ")\n")
cat("  This is a preview for your review -- nothing above changes what's actually excluded.\n\n")

## ---------------------------------------------------------------------
## Sampling pool: exclude procedural items and near-empty units. Draw
## from the full pool exactly as Stage 0 produced it -- no filtering
## toward "easy" cases.
## ---------------------------------------------------------------------
pool <- units[!is_procedural & !is.na(units$word_count) & units$word_count >= 5, , drop = FALSE]
cat("Eligible pool after excluding procedural/near-empty units:", nrow(pool), "of", nrow(units), "\n\n")

## Stratified draw: roughly half from units domain_hint already caught,
## half from units it missed entirely.
pick_domain_sample <- function(df, n, seed) {
  set.seed(seed)
  has_hint <- !is.na(df$domain_hint)
  pool_hint <- df[has_hint, , drop = FALSE]
  pool_nohint <- df[!has_hint, , drop = FALSE]
  
  target_each <- ceiling(n / 2)
  take_hint <- min(target_each, nrow(pool_hint))
  take_nohint <- min(n - take_hint, nrow(pool_nohint))
  shortfall <- n - take_hint - take_nohint
  if (shortfall > 0 && nrow(pool_hint) > take_hint) {
    add <- min(shortfall, nrow(pool_hint) - take_hint)
    take_hint <- take_hint + add
    shortfall <- shortfall - add
  }
  if (shortfall > 0 && nrow(pool_nohint) > take_nohint) {
    add <- min(shortfall, nrow(pool_nohint) - take_nohint)
    take_nohint <- take_nohint + add
  }
  
  sampled_hint <- if (take_hint > 0) pool_hint[sample(nrow(pool_hint), take_hint), , drop = FALSE] else pool_hint[0, , drop = FALSE]
  sampled_nohint <- if (take_nohint > 0) pool_nohint[sample(nrow(pool_nohint), take_nohint), , drop = FALSE] else pool_nohint[0, , drop = FALSE]
  out <- rbind(sampled_hint, sampled_nohint)
  out[sample(nrow(out)), , drop = FALSE]  # shuffle so hint/no-hint aren't grouped in the output
}

sample_df <- pick_domain_sample(pool, SAMPLE_SIZE, SAMPLE_SEED)
cat("Sampled", nrow(sample_df), "units (", sum(!is.na(sample_df$domain_hint)),
    "had a domain_hint,", sum(is.na(sample_df$domain_hint)), "did not )\n",
    "across", length(unique(sample_df$meeting_id)), "meetings\n\n")

## ---- Build the shared prompt/schema once ----
domain_block <- build_domain_block(taxonomy)
domain_system <- build_domain_system(domain_block)
domain_schema <- build_domain_schema(domains)

cat("=====================================================\n")
cat("STAGE 2 DOMAIN MATCH TEST -- model:", domain_model, "| n =", nrow(sample_df), "units\n")
cat("=====================================================\n")

## ---------------------------------------------------------------------
## Main loop -- one classify_unit() call per unit, expanded into 1-2
## output ROWS per unit (see step2_classify_core.R's header for the
## multi-domain-as-rows reasoning). `result_rows` accumulates ROWS, not
## one-per-unit -- do not assume length(result_rows) == nrow(sample_df).
## ---------------------------------------------------------------------
result_rows <- vector("list", nrow(sample_df))
for (i in seq_len(nrow(sample_df))) {
  row <- sample_df[i, ]
  cat(sprintf("[%d/%d] %s | %s ... ", i, nrow(sample_df), row$meeting_id,
              substr(ifelse(is.na(row$item_title), row$section_title, row$item_title), 1, 40)))
  res <- classify_unit(row$section_title, row$subsection_title, row$item_title, row$unit_text,
                       domain_system, domain_schema, domain_model)
  if (is.null(res$domains)) {
    cat("FAILED (", res$error, ")\n")
  } else {
    cat(paste(res$domains$domain, collapse = " + "),
        if (!is.na(res$schema_violation)) paste0("  [", res$schema_violation, "]") else "", "\n")
  }
  result_rows[[i]] <- expand_classification(row, res)
}
final <- do.call(rbind, result_rows)

model_tag <- gsub("[^A-Za-z0-9]+", "_", domain_model)
dir.create(MINUTES_OUTPUTS, showWarnings = FALSE, recursive = TRUE)
out_csv <- file.path(MINUTES_OUTPUTS, paste0("step2_domain_match_test_", model_tag, ".csv"))
write.csv(final, out_csv, row.names = FALSE, na = "")

## ---------------------------------------------------------------------
## Summary -- the actual numbers this test exists to produce. Built as a
## character vector and both printed AND written to its own file.
## Wrapped in tryCatch so a real error surfaces as a visible line instead
## of silently stopping output.
##
## REVISION (2026-08-31): every stat below that means "per unit" (call
## failures, NONE rate, coverage, agreement) is computed against
## `primary`, the domain_rank == 1 subset -- one row per unit, regardless
## of whether that unit got a second domain. Stats about the
## multi-domain behaviour itself (how many units got 2 domains, how many
## schema violations) are separate and explicit, not folded into the
## per-unit numbers.
## ---------------------------------------------------------------------
summary_lines <- character(0)
add <- function(...) summary_lines <<- c(summary_lines, sprintf(...))

summary_ok <- tryCatch({
  add("=====================================================")
  add("SUMMARY")
  add("=====================================================")
  
  primary <- final[final$domain_rank == 1, , drop = FALSE]
  n_failed <- sum(is.na(primary$llm_domain))
  n_ok <- nrow(primary) - n_failed
  add("LLM call failures/parse errors: %d of %d units", n_failed, nrow(primary))
  
  if (n_ok > 0) {
    ok <- primary[!is.na(primary$llm_domain), ]
    n_none <- sum(ok$llm_domain == "NONE")
    n_classified <- n_ok - n_none
    add("LLM classified %d of %d (%.0f%%) units into a real domain; %d called NONE",
        n_classified, n_ok, 100 * n_classified / n_ok, n_none)
    
    n_two_domain <- sum(final$domain_rank == 2)
    add("Of the %d classified units, %d (%.0f%%) got a SECOND domain (Coding Rule 2)",
        n_classified, n_two_domain, 100 * n_two_domain / max(1, n_classified))
    
    n_violations <- sum(!is.na(final$schema_violation))
    if (n_violations > 0) {
      add("Schema violations caught and corrected (see schema_violation column): %d", n_violations)
    }
    
    had_hint <- sum(!is.na(ok$domain_hint))
    add("Of these, %d (%.0f%%) already had a domain_hint from Stage 0",
        had_hint, 100 * had_hint / n_ok)
    
    llm_only <- ok[is.na(ok$domain_hint) & ok$llm_domain != "NONE", ]
    n_hintless <- sum(is.na(ok$domain_hint))
    add("LLM classified %d unit(s) into a real domain that domain_hint MISSED entirely (%.0f%% of the %d hint-less units sampled)",
        nrow(llm_only), 100 * nrow(llm_only) / max(1, n_hintless), n_hintless)
    
    ## Agreement check uses ALL rows (both domain_rank 1 and 2) against
    ## domain_hint, since a hint match on EITHER of a unit's two LLM
    ## domains is a real agreement, not just a primary-row-only one.
    comparable <- final[!is.na(final$agrees_with_hint), ]
    if (nrow(comparable) > 0) {
      n_agree <- sum(comparable$agrees_with_hint)
      add("Among %d unit-domain row(s) where both domain_hint AND the LLM gave a real domain: agree on %d (%.0f%%)",
          nrow(comparable), n_agree, 100 * n_agree / nrow(comparable))
      if (n_agree < nrow(comparable)) {
        add("")
        add("Disagreements (domain_hint vs. LLM landed on different domains for the same unit-domain row):")
        dis <- comparable[!comparable$agrees_with_hint,
                          c("unit_id", "meeting_id", "domain_rank", "item_title", "domain_hint", "llm_domain", "llm_rationale")]
        dis_txt <- capture.output(print(dis, row.names = FALSE))
        summary_lines <<- c(summary_lines, dis_txt)
      }
    }
    
    mean_conf <- mean(final$llm_confidence[final$llm_domain != "NONE"], na.rm = TRUE)
    add("")
    add("Mean LLM confidence across all classified (non-NONE) unit-domain rows: %.2f", mean_conf)
    
    ## ADDED (2026-09-02, Skip's request): explicit domain frequency
    ## counts, two versions since they answer different questions --
    ## same distinction the NOTE at the bottom of this block already
    ## makes for row-count-vs-unit-count generally, made concrete here
    ## for domain counts specifically.
    add("")
    add("LLM domain frequency -- PRIMARY domain only (domain_rank == 1, one row per unit -- the true unit-level count):")
    primary_freq <- sort(table(ok$llm_domain[ok$llm_domain != "NONE"]), decreasing = TRUE)
    summary_lines <<- c(summary_lines, capture.output(print(primary_freq)))
    
    add("")
    add("LLM domain frequency -- ALL unit-domain rows (domain_rank 1 AND 2; a unit with 2 domains counts once per domain here -- this is the shape Paper 2's group_by(domain) aggregation will actually use, not the unit-level count above):")
    all_freq <- sort(table(final$llm_domain[!is.na(final$llm_domain) & final$llm_domain != "NONE"]), decreasing = TRUE)
    summary_lines <<- c(summary_lines, capture.output(print(all_freq)))
  }
  
  add("")
  add("Full-corpus procedural accounting (for context, computed before sampling):")
  add("  %d of %d units (%.1f%%) are procedural and were excluded from the sampling pool entirely.",
      n_procedural, nrow(units), 100 * n_procedural / nrow(units))
  add("  %d additional unit(s) matched a broader CANDIDATE procedural keyword list not currently applied -- see the PROCEDURAL ACCOUNTING section printed earlier for the breakdown.", n_candidate)
  
  add("")
  add("NOTE: %d total rows written to the output CSV for %d sampled units (%d units got 2 domains). Deduplicate on unit_id + meeting_id, or filter domain_rank == 1, for any unit-level count -- do not use nrow() on the CSV directly as a unit count.",
      nrow(final), nrow(sample_df), if (n_ok > 0) n_two_domain else 0)
  
  TRUE
}, error = function(e) {
  summary_lines <<- c(summary_lines, "", "SUMMARY BLOCK ERROR -- summary computation failed partway through:", conditionMessage(e))
  FALSE
})

cat(paste(summary_lines, collapse = "\n"), "\n")

summary_txt <- file.path(MINUTES_OUTPUTS, paste0("step2_domain_match_summary_", model_tag, ".txt"))
writeLines(summary_lines, summary_txt)

cat("\nSaved:\n  ", out_csv, "\n  ", summary_txt,
    "\n  (if console output ever gets cut off again, just send back this .txt file)\n", sep = "")
cat("\nSuggested next step for manual review: read through a handful of rows directly",
    "(especially any disagreements above, any 2-domain units, and a few of the llm_only",
    "rows) against the real unit_text in the CSV, and judge whether the LLM's domain",
    "call(s) actually look right -- that's the accuracy read this coverage number alone",
    "can't give you.\n")