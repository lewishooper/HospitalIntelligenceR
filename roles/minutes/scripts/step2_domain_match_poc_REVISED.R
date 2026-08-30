## step2_domain_match_poc.R
## TestCode pilot -- Stage 2 (domain match), small-N prototype/test.
##
## Written: Aug 24, 2026. Answers one specific question, per Skip's
## direction this thread: does a REAL LLM domain classifier meaningfully
## beat the Stage 0 `domain_hint` keyword dictionary (see DOMAIN_KEYWORDS
## in step0_extract_structure.R) at matching extracted units to the
## taxonomy's 8 domains -- on coverage, and (via the rationale/quote
## fields, for your own manual spot-check) on plausibility?
##
## This is deliberately NOT the production Stage 2 build. It's a ~100-unit
## test to get a real read before deciding whether/how to build Stage 2
## properly (batching strategy across ~1000 meetings' worth of units,
## model choice, cost/runtime at full scale, edge-case handling). If this
## looks promising, that's a separate follow-on design conversation.
##
## PREREQUISITE: run the updated step0_batch_run.R first (SAMPLE_SIZE
## now 1000) -- this script reads its working/stage0_batch_units.csv
## output and samples from it. Don't run this against a stale units file
## from an older/smaller run.
##
## Unlike step0's scripts, this one calls a real LLM (via Ollama, same
## host/pattern as step3c_two_pass.R) -- so it needs httr2/jsonlite/here,
## not base R only. Stage 0's "base R only" convention (project decision
## #5) was specific to the deterministic extractor; Stage 2 was always
## meant to involve real model calls per the funnel design.
##
## Output:
##   outputs/step2_domain_match_test_<model_tag>.csv     -- one row per
##     sampled unit, with domain_hint alongside llm_domain / llm_confidence
##     / llm_rationale and an agrees_with_hint flag.
##   outputs/step2_domain_match_summary_<model_tag>.txt   -- the same
##     numbers the console SUMMARY block prints, written to a file. See
##     the Aug 24 (later, #2) revision note below for why this exists --
##     open/paste THIS if console output ever gets cut off again.
##
## ---------------------------------------------------------------------
## RESOLVED 2026-08-28: the wrinkle documented below (DOMAIN_KEYWORDS' key
## "Corporate/Constitutional" vs the taxonomy's "Corporate / Constitutional")
## is fixed at the source, not papered over here anymore. Both files now
## use a locked-down ASCII snake_case slug ("Corporate_Constitutional",
## generated once in taxonomy_parse_v2.R and copied into DOMAIN_KEYWORDS)
## as the shared identifier space for ALL nine domains, not just this one
## -- Skip's direction, since the same slash/space fragility that bit this
## one domain was latent (via "&") in three others too. See
## taxonomy_parse_v2.R's slugify_domain() and this script's own
## domain-identifier sanity check (right after loading Stage 0's units)
## for the mechanism. Original note, kept for history:
##
## Known small data-hygiene wrinkle, worth knowing about before reading
## the agreement numbers: DOMAIN_KEYWORDS in step0_extract_structure.R
## uses the key "Corporate/Constitutional" (no spaces), but
## BoardDecisionTaxonomy.md's own section header -- and therefore
## data/board_taxonomy_reference.rds's `domain` column, which this script
## reads directly -- is "Corporate / Constitutional" (spaces around the
## slash). Comparing the two literally would call every single
## Corporate/Constitutional unit a "disagreement" even when both sides
## actually mean the same domain. The agreement check below normalizes
## both sides (strip whitespace/punctuation, lowercase) before comparing,
## specifically to avoid that false signal -- but the underlying label
## drift is real and worth fixing at the source (either file) once this
## test is done, so it doesn't quietly resurface somewhere else later.
## ---------------------------------------------------------------------
##
## REVISION (Aug 24, 2026, later #1, this session): real bug found from
## Skip's first 100-unit run and fixed here -- the pool filter below used
## `!isTRUE(units$is_procedural_excluded)`. isTRUE() does NOT vectorize --
## applied to a whole column (length > 1) it always returns a single
## scalar FALSE, so `!isTRUE(...)` was always TRUE regardless of any
## individual row's real exclusion status. The procedural-exclusion step
## silently did nothing. Confirmed from the first run's output: literal
## "CALL TO ORDER", "Adjournment", "Confirmation of Quorum", and
## "In-Camera" headings -- all real hits against
## PROCEDURAL_EXCLUDED_KEYWORDS in step0_extract_structure.R -- showed up
## in the 100-unit sample anyway (~9 of the 39 NONE calls in that run).
## The LLM itself called all of them NONE correctly, so this didn't
## produce wrong classifications -- it just wasted ~9 of 100 calls on
## units that should never have been sampled, and inflated the NONE rate
## in the summary stats. Fixed below with an explicit, NA-safe logical
## coercion instead of isTRUE() on a vector.
##
## REVISION (Aug 24, 2026, later #2, this session): two changes from
## Skip's direction after reviewing the first run:
##   1. Skip didn't see the SUMMARY block in the console output they
##      pasted back. Root cause isn't fully confirmed (most likely a
##      console-copy/scrollback issue, not a script error -- the pasted
##      log reached the final "> " prompt cleanly, which shouldn't happen
##      if the summary block itself had thrown). Rather than guess
##      further, the summary is now ALSO written to its own file
##      (outputs/step2_domain_match_summary_<model_tag>.txt) with the
##      exact same content as the console printout, and the whole summary
##      section is wrapped in tryCatch so a real error becomes a visible
##      "SUMMARY BLOCK ERROR" line instead of silently stopping output.
##   2. Skip's request: don't just silently filter procedural units out
##      of the sampling pool -- recognize and COUNT them explicitly. Added
##      a full-corpus procedural accounting section (right after loading
##      the units file, before any sampling): how many of the full
##      19,941-unit Stage 0 batch are is_procedural_excluded == TRUE, a
##      breakdown by which PROCEDURAL_EXCLUDED_KEYWORDS entry actually
##      matched (useful for seeing which rule is doing the work), and --
##      since several real gaps turned up from manually reading the first
##      100-unit run (bare "Roll Call", "Consent Agenda", "Round Table",
##      "Approval of Minutes", "Confirmation of Agenda"/"Next Meeting"
##      variants that AREN'T in the current keyword list) -- a candidate-
##      expansion preview: how many currently-NOT-excluded units would
##      match a broader candidate list. This is diagnostic only, printed
##      for review -- it does NOT change what actually gets excluded.
##      Whether to expand PROCEDURAL_EXCLUDED_KEYWORDS in
##      step0_extract_structure.R itself is a separate decision, since it
##      changes taxonomy scope, not just this test script.
## ---------------------------------------------------------------------

library(httr2)
if (!requireNamespace("jsonlite", quietly = TRUE)) install.packages("jsonlite")
library(jsonlite)
if (!requireNamespace("here", quietly = TRUE)) install.packages("here")
library(here)

cat("Project root detected by `here`:", here::here(), "\n\n")

ollama_host <- "192.168.3.112"
ollama_port <- 11434
base_url <- sprintf("http://%s:%d", ollama_host, ollama_port)

require_file <- function(...) {
  path <- here::here(...)
  if (!file.exists(path)) {
    stop("\n\nCannot find expected file:\n  ", path,
         "\n\nIf this is working/stage0_batch_units.csv, run the updated ",
         "step0_batch_run.R (SAMPLE_SIZE = 1000) first.\n", call. = FALSE)
  }
  path
}

## ---- Config ----
# Domain model: this is a coarse, 9-way (well, 10-way counting NONE) task
# -- v2 added Community_Relations_Partnerships as a 9th domain (2026-08-27) --
# -- much less ambiguous than the old 35-way item-level search that
# caused real trouble (T24-style wrong-item false positives). Defaulting
# to qwen3:32b since it showed the best narrative comprehension of the
# models tried so far (step3c_two_pass.R, Aug 19) and this is only ~100
# calls -- runtime isn't the constraint here, quality of the first real
# read is. To compare against a faster/cheaper model, change this to
# "llama3.1:8b" and re-run -- the output filename is tagged with the
# model name so a second run won't overwrite this one.
domain_model <- "qwen3:32b"

# How many units to test. ~100 per Skip's direction -- small enough to
# manually spot-check, big enough to see a real coverage/agreement
# number rather than noise from a handful of documents.
SAMPLE_SIZE <- 100
SAMPLE_SEED <- 43  # deliberately different from step0's seed=42, so this
# is an independent draw, not a re-derivation of it

## ---- Load taxonomy + Stage 0 units ----
taxonomy <- readRDS(require_file("data", "board_taxonomy_reference.rds"))
domains <- unique(taxonomy$domain)
cat("Taxonomy domains (", length(domains), "):\n  ", paste(domains, collapse = "\n  "), "\n\n", sep = "")

## REVISION (2026-08-28): `taxonomy$domain` is now the locked-down ASCII
## snake_case slug (e.g. "Corporate_Constitutional"), not the display
## heading -- see taxonomy_parse_v2.R's slugify_domain(). `domain_display`
## carries the original human-readable heading if needed for output later.
## DOMAIN_KEYWORDS in step0_extract_structure.R was updated the same day
## to use these same nine slugs as its keys, so domain_hint values and
## taxonomy$domain values are now the SAME identifier space -- no more
## punctuation drift between the two. Sanity-check that below rather than
## assuming it silently held.

units <- read.csv(require_file("working", "stage0_batch_units.csv"), stringsAsFactors = FALSE, na.strings = "")
cat("Loaded", nrow(units), "units from working/stage0_batch_units.csv\n\n")

## ---------------------------------------------------------------------
## Domain-identifier sanity check (ADDED 2026-08-28). DOMAIN_KEYWORDS and
## the taxonomy are two independently-maintained files -- exactly the
## setup that produced the "Corporate/Constitutional" drift bug before
## the slug convention. A shared slug space makes that class of bug far
## less likely, but "far less likely" isn't "impossible" (a future typo
## in either file could still reintroduce a mismatch), so this checks it
## explicitly rather than trusting it silently. Warns, doesn't hard-stop:
## a mismatch here degrades domain_hint's usefulness as a comparison
## baseline, but doesn't block Stage 2's actual LLM classification.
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
## Procedural accounting (ADDED Aug 24, 2026, later #2 -- see revision
## note above). NA-safe, properly vectorized coercion -- isTRUE() does
## NOT vectorize over a column, which was the bug in the previous version
## of this script (see revision note #1 above). Computed once here and
## reused below for the sampling-pool filter, so there's exactly one
## source of truth for "is this unit procedural" in this script.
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

PROCEDURAL_EXCLUDED_KEYWORDS <- c(
  "APPROVAL OF AGENDA", "CALL TO ORDER", "QUORUM", "ADJOURN", "OTHER BUSINESS"
)  # must match step0_extract_structure.R's list exactly -- this is a
# read-only re-derivation for reporting, not a second source of truth.
# REVISION (2026-08-28): "IN-CAMERA" / "IN CAMERA" removed, matching the
# same change in step0_extract_structure.R -- see that file's revision
# note. In-camera mentions in the open minutes now flow into the Stage 2
# sampling pool instead of being excluded pre-sample.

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
## gets excluded. Built from real gaps spotted by hand in the first
## 100-unit run (e.g. bare "Roll Call", "Consent Agenda" with no other
## content, "Round Table", "Approval of Minutes", "Confirmation of
## Agenda"/"Next Meeting" variants) that PROCEDURAL_EXCLUDED_KEYWORDS
## doesn't currently catch. Whether to actually add these to
## step0_extract_structure.R is a scope decision, not made here.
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
## Sampling pool: exclude procedural items (out of scope for the
## taxonomy entirely, per the Aug 16 scope decision) and near-empty units
## (nothing real to classify). Otherwise draw from the full pool exactly
## as Stage 0 produced it -- no filtering toward "easy" cases.
## ---------------------------------------------------------------------
pool <- units[!is_procedural & !is.na(units$word_count) & units$word_count >= 5, , drop = FALSE]
cat("Eligible pool after excluding procedural/near-empty units:", nrow(pool), "of", nrow(units), "\n\n")

## Stratified draw: roughly half from units domain_hint already caught,
## half from units it missed entirely -- so the test can actually answer
## "does the LLM recover real domain matches the keyword hint missed?"
## rather than just re-confirming what the hint already found. Backfills
## from the other pool if either side comes up short.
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

## ---------------------------------------------------------------------
## Domain block: each domain plus its taxonomy items as illustrative
## scope, grounding the model in what actually belongs where without
## asking it to pick a specific item (that's Stage 3, not this test).
## REVISION (2026-08-28): tax$domain is now the ASCII slug (the value the
## LLM must actually return, matching the JSON schema enum below), but a
## bare slug like "Medical_Staff_Clinical_Governance" reads awkwardly as
## prompt prose. Each heading now shows the slug the model must echo back
## alongside its human-readable display name in parentheses, so the model
## still gets natural-language framing without weakening the exact-match
## constraint on its output.
## ---------------------------------------------------------------------
build_domain_block <- function(tax) {
  blocks <- vapply(unique(tax$domain), function(d) {
    items <- tax$specific_item[tax$domain == d]
    display <- tax$domain_display[tax$domain == d][1]
    paste0("### ", d, " (", display, ")\nRepresentative items in this domain (not exhaustive):\n- ",
           paste(items, collapse = "\n- "))
  }, character(1))
  paste(blocks, collapse = "\n\n")
}
domain_block <- build_domain_block(taxonomy)

domain_system <- paste0(
  "You are classifying a single extracted unit from a hospital board meeting's minutes ",
  "into ONE governance domain, or NONE if it genuinely doesn't fit any of the domains below.\n\n",
  "DOMAINS:\n", domain_block, "\n\n",
  "You will be given the unit's heading path (section / subsection / item titles, if present) ",
  "and its text content. Use BOTH -- the heading path alone is often too generic (\"New Business\", ",
  "a bare item number, a committee name) to tell you the domain; the content is what actually ",
  "carries the signal. Each domain above is headed by its identifier (e.g. Medical_Staff_Clinical_Governance) ",
  "followed by its plain-language name in parentheses -- respond with ONLY the identifier (the part before ",
  "the parentheses, copied exactly, underscores and capitalization included), never the plain-language name. ",
  "Or respond NONE if the unit is genuinely administrative/social/correspondence content that doesn't belong ",
  "to any domain, or is too vague/fragmentary to classify with any real confidence. Do not force a ",
  "guess just to avoid saying NONE. Also give a confidence (0 to 1) and a one-sentence rationale ",
  "pointing at what in the text drove the call."
)

domain_schema <- list(
  type = "object",
  properties = list(
    domain = list(type = "string", enum = c(domains, "NONE")),
    confidence = list(type = "number"),
    rationale = list(type = "string")
  ),
  required = list("domain", "confidence", "rationale")
)

strip_json_fences <- function(x) {
  x <- trimws(x)
  x <- sub("^```(json)?\\s*", "", x, perl = TRUE)
  x <- sub("\\s*```$", "", x, perl = TRUE)
  trimws(x)
}

## Defensive strip for hybrid-reasoning models (qwen3) that may wrap
## deliberation in <think>...</think> even with think=FALSE requested --
## same pattern as step3c_two_pass.R's Pass 2 (Aug 19 fix).
strip_think_block <- function(x) {
  stripped <- trimws(gsub("(?s)<think>.*?</think>", "", x, perl = TRUE))
  if (nzchar(stripped)) stripped else x
}

classify_unit <- function(section_title, subsection_title, item_title, unit_text) {
  heading_path <- paste(
    na.omit(c(section_title, subsection_title, item_title)),
    collapse = " > "
  )
  if (!nzchar(heading_path)) heading_path <- "(no heading captured)"
  
  prompt_p <- paste0(
    "HEADING PATH: ", heading_path, "\n\n",
    "UNIT TEXT:\n", unit_text
  )
  
  est_tokens <- ceiling((nchar(domain_system) + nchar(prompt_p)) / 3.5)
  num_ctx <- min(max(4096, ceiling((est_tokens + 1000) / 2048) * 2048), 16384)
  
  r <- tryCatch(
    request(base_url) |>
      req_url_path("/api/generate") |>
      req_body_json(list(
        model = domain_model, system = domain_system, prompt = prompt_p,
        format = domain_schema, think = FALSE, stream = FALSE,
        options = list(temperature = 0, num_ctx = num_ctx)
      )) |>
      req_timeout(240) |>
      req_perform(),
    error = function(e) {
      cat("ERROR:", conditionMessage(e), "\n")
      NULL
    }
  )
  if (is.null(r)) return(list(domain = NA_character_, confidence = NA_real_, rationale = "error_no_response"))
  
  raw <- strip_think_block(trimws(resp_body_json(r)$response))
  parsed <- tryCatch(fromJSON(strip_json_fences(raw)), error = function(e) NULL)
  if (is.null(parsed) || is.null(parsed$domain)) {
    return(list(domain = NA_character_, confidence = NA_real_,
                rationale = paste0("parse_error, raw=", substr(raw, 1, 200))))
  }
  list(domain = parsed$domain, confidence = suppressWarnings(as.numeric(parsed$confidence)),
       rationale = as.character(parsed$rationale))
}

## ---- Normalize for agreement comparison ----
## REVISION (2026-08-28): both sides of this comparison (taxonomy$domain
## and domain_hint) are now the same locked-down ASCII slug space (see
## the domain-identifier sanity check above), so the old aggressive
## normalization (stripping ALL non-letter characters, needed back when
## comparing "Corporate/Constitutional" against "Corporate / Constitutional")
## is no longer necessary for that reason. Kept deliberately light --
## case-fold and trim only -- as a defensive margin, not because slugs are
## expected to still disagree on punctuation.
normalize_domain <- function(x) {
  tolower(trimws(x))
}

cat("=====================================================\n")
cat("STAGE 2 DOMAIN MATCH TEST -- model:", domain_model, "| n =", nrow(sample_df), "\n")
cat("=====================================================\n")

results <- vector("list", nrow(sample_df))
for (i in seq_len(nrow(sample_df))) {
  row <- sample_df[i, ]
  cat(sprintf("[%d/%d] %s | %s ... ", i, nrow(sample_df), row$meeting_id,
              substr(ifelse(is.na(row$item_title), row$section_title, row$item_title), 1, 40)))
  res <- classify_unit(row$section_title, row$subsection_title, row$item_title, row$unit_text)
  cat(ifelse(is.na(res$domain), paste0("FAILED (", res$rationale, ")"), res$domain), "\n")
  
  hint_tokens <- if (is.na(row$domain_hint)) character(0) else strsplit(row$domain_hint, "; ", fixed = TRUE)[[1]]
  agrees <- if (is.na(res$domain) || res$domain == "NONE" || length(hint_tokens) == 0) {
    NA
  } else {
    normalize_domain(res$domain) %in% normalize_domain(hint_tokens)
  }
  
  results[[i]] <- data.frame(
    unit_id = row$unit_id, meeting_id = row$meeting_id, fac = row$fac,
    section_title = row$section_title, subsection_title = row$subsection_title,
    item_title = row$item_title, word_count = row$word_count,
    domain_hint = row$domain_hint,
    llm_domain = res$domain, llm_confidence = res$confidence, llm_rationale = res$rationale,
    agrees_with_hint = agrees,
    unit_text = row$unit_text,
    stringsAsFactors = FALSE
  )
}
final <- do.call(rbind, results)

model_tag <- gsub("[^A-Za-z0-9]+", "_", domain_model)
dir.create(here::here("outputs"), showWarnings = FALSE)
out_csv <- here::here("outputs", paste0("step2_domain_match_test_", model_tag, ".csv"))
write.csv(final, out_csv, row.names = FALSE, na = "")

## ---------------------------------------------------------------------
## Summary -- the actual numbers this test exists to produce. Built as a
## character vector and both printed AND written to its own file (see
## Aug 24, later #2 revision note above -- this is the fix for "I didn't
## see a summary block"). Wrapped in tryCatch so a real error surfaces as
## a visible line instead of silently stopping output.
## ---------------------------------------------------------------------
summary_lines <- character(0)
add <- function(...) summary_lines <<- c(summary_lines, sprintf(...))

summary_ok <- tryCatch({
  add("=====================================================")
  add("SUMMARY")
  add("=====================================================")
  
  n_failed <- sum(is.na(final$llm_domain))
  n_ok <- nrow(final) - n_failed
  add("LLM call failures/parse errors: %d of %d", n_failed, nrow(final))
  
  if (n_ok > 0) {
    ok <- final[!is.na(final$llm_domain), ]
    n_none <- sum(ok$llm_domain == "NONE")
    n_classified <- n_ok - n_none
    add("LLM classified %d of %d (%.0f%%) into a real domain; %d called NONE",
        n_classified, n_ok, 100 * n_classified / n_ok, n_none)
    
    had_hint <- sum(!is.na(ok$domain_hint))
    add("Of these, %d (%.0f%%) already had a domain_hint from Stage 0",
        had_hint, 100 * had_hint / n_ok)
    
    llm_only <- ok[is.na(ok$domain_hint) & ok$llm_domain != "NONE", ]
    n_hintless <- sum(is.na(ok$domain_hint))
    add("LLM classified %d unit(s) into a real domain that domain_hint MISSED entirely (%.0f%% of the %d hint-less units sampled)",
        nrow(llm_only), 100 * nrow(llm_only) / max(1, n_hintless), n_hintless)
    
    comparable <- ok[!is.na(ok$agrees_with_hint), ]
    if (nrow(comparable) > 0) {
      n_agree <- sum(comparable$agrees_with_hint)
      add("Among %d units where both domain_hint AND the LLM gave a real domain: agree on %d (%.0f%%)",
          nrow(comparable), n_agree, 100 * n_agree / nrow(comparable))
      if (n_agree < nrow(comparable)) {
        add("")
        add("Disagreements (domain_hint vs. LLM landed on different domains for the same unit):")
        dis <- comparable[!comparable$agrees_with_hint,
                          c("unit_id", "meeting_id", "item_title", "domain_hint", "llm_domain", "llm_rationale")]
        dis_txt <- capture.output(print(dis, row.names = FALSE))
        summary_lines <<- c(summary_lines, dis_txt)
      }
    }
    
    mean_conf <- mean(ok$llm_confidence[ok$llm_domain != "NONE"], na.rm = TRUE)
    add("")
    add("Mean LLM confidence on classified (non-NONE) units: %.2f", mean_conf)
  }
  
  add("")
  add("Full-corpus procedural accounting (for context, computed before sampling):")
  add("  %d of %d units (%.1f%%) are procedural and were excluded from the sampling pool entirely.",
      n_procedural, nrow(units), 100 * n_procedural / nrow(units))
  add("  %d additional unit(s) matched a broader CANDIDATE procedural keyword list not currently applied -- see the PROCEDURAL ACCOUNTING section printed earlier for the breakdown.", n_candidate)
  
  TRUE
}, error = function(e) {
  summary_lines <<- c(summary_lines, "", "SUMMARY BLOCK ERROR -- summary computation failed partway through:", conditionMessage(e))
  FALSE
})

cat(paste(summary_lines, collapse = "\n"), "\n")

summary_txt <- here::here("outputs", paste0("step2_domain_match_summary_", model_tag, ".txt"))
writeLines(summary_lines, summary_txt)

cat("\nSaved:\n  ", out_csv, "\n  ", summary_txt,
    "\n  (if console output ever gets cut off again, just send back this .txt file)\n", sep = "")
cat("\nSuggested next step for manual review, same spirit as the Aug 16 LACGH review:",
    "read through a handful of rows directly (especially any disagreements above, and a",
    "few of the llm_only rows) against the real unit_text in the CSV, and judge whether",
    "the LLM's domain call actually looks right -- that's the accuracy read this coverage",
    "number alone can't give you.\n")