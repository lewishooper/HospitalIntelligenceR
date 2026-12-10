## step2_classify_core.R
##
## Shared Stage 2 domain-match classification core. Sourced by BOTH
## `step2_domain_match_poc_REVISED.R` (the sample-based coverage/agreement
## test) and `step2_review_single_meeting.R` (the single-meeting full
## review tool, Aug 31). Split out into its own file specifically so the
## two consumers can never drift on the actual classification logic
## (system prompt, output schema, domain menu) the way `DOMAIN_KEYWORDS`
## and the taxonomy doc once drifted on domain-name spelling before the
## slug convention -- one file defines "how a unit gets classified," both
## scripts just call it.
##
## REVISION (2026-08-31): built this session alongside two changes:
##   1. Multi-domain output. Coding Rule 2 (the taxonomy's cross-domain
##      rule: up to 2 domains per unit, decided from real content, capped
##      and guarded) was settled Aug 27 but never implemented in code --
##      the schema was a single string enum. It's quoted close to
##      verbatim into the system prompt below, per Workstream C.1's own
##      instruction that a local model responds more reliably to an
##      explicit prompt instruction than to a change implied by taxonomy
##      structure, and the output schema is now an array of 1-2
##      {domain, confidence, rationale} objects from ONE LLM call -- not
##      two separate calls, and not a second pass. The model already saw
##      the full domain menu at once and picked its best answer(s) in a
##      single shot before this change (see the mechanics discussion in
##      the Aug 31 session) -- this is a natural extension of that same
##      one-shot judgment, not a redesign.
##   2. A multi-domain result is represented downstream as MULTIPLE ROWS
##      (one per unit-domain match, tagged with `domain_rank`), not extra
##      columns -- Skip's direction, for three reasons: (a) it matches
##      what the data is actually for (Paper 2's "quantify board effort
##      via domain x action-type x authority-tier" is a `group_by(domain)`
##      operation -- long format makes that trivial, wide format means
##      pivoting first, every time); (b) the project already has an
##      established, documented precedent for a non-unique key carrying
##      real information (`unit_id` is already not globally unique --
##      "always pair with meeting_date + meeting_id for unambiguous
##      citation"); (c) `bind_rows(lapply())`-style long data is already
##      this project's house style. Cost, not hidden: row count no longer
##      equals unit count once a unit can produce 2 rows -- any downstream
##      script computing "how many units were classified" must dedupe on
##      unit_id + meeting_id (or filter domain_rank == 1); a script
##      computing "count of domain-matches by domain" wants the raw row
##      count instead. Both consumer scripts' summary sections make this
##      distinction explicitly rather than leaving it to be rediscovered.
##
## One deliberate asymmetry, not a bug: `domain_hint` (Stage 0's
## keyword-based hint, already running at scale) stays a single
## semicolon-joined string per unit -- it is NOT exploded to match
## `llm_domain`'s long format. Not worth destabilizing a running Stage 0
## schema to fix a comparison-convenience issue; `expand_classification()`
## below tokenizes `domain_hint` per comparison instead.

library(httr2)
if (!requireNamespace("jsonlite", quietly = TRUE)) install.packages("jsonlite")
library(jsonlite)

## ---- Paths (shared with step0_batch_run.R's Aug 31 convention) ----
MINUTES_SCRIPTS <- "E:/HospitalIntelligenceR/roles/minutes/scripts"
MINUTES_OUTPUTS <- "E:/HospitalIntelligenceR/roles/minutes/outputs"
MINUTES_OUTPUTS_WORKING <- file.path(MINUTES_OUTPUTS, "working")

ollama_host <- "192.168.3.112"
ollama_port <- 11434
ollama_base_url <- sprintf("http://%s:%d", ollama_host, ollama_port)

## ---- Procedural keyword list -- READ-ONLY re-derivation for reporting ----
## Must match step0_extract_structure_REVISED.R's PROCEDURAL_EXCLUDED_KEYWORDS
## exactly -- this is NOT a second source of truth (the actual exclusion
## flag, is_procedural_excluded, is computed once in Stage 0 and just read
## here), just a local copy so consumer scripts can report a keyword
## breakdown without sourcing all of step0_extract_structure_REVISED.R.
## SYNCED 2026-08-31 to the current step0 list -- this copy had drifted
## stale (still had "OTHER BUSINESS", which Skip had removed from step0's
## real list the same session; was missing the In-Camera/Closed Session
## entries step0 added back the same session). Re-sync here whenever
## step0's list changes.
PROCEDURAL_EXCLUDED_KEYWORDS <- c(
  "APPROVAL OF AGENDA", "CALL TO ORDER", "QUORUM", "ADJOURN",
  "IN-CAMERA", "IN CAMERA", "CLOSED SESSION", "RESUME PUBLIC SESSION"
)

## ---- Load taxonomy ----
load_taxonomy <- function() {
  path <- file.path(MINUTES_OUTPUTS, "board_taxonomy_reference.rds")
  if (!file.exists(path)) {
    stop("\n\nCannot find expected file:\n  ", path,
         "\n\nRun taxonomy_parse_v2.R first.\n", call. = FALSE)
  }
  taxonomy <- readRDS(path)
  list(taxonomy = taxonomy, domains = unique(taxonomy$domain))
}

## ---- Domain block (prompt prose) ----
## REVISION (2026-08-28, carried forward): tax$domain is the ASCII slug
## (the value the model must actually return, matching the schema enum),
## shown alongside domain_display (the human-readable heading) so the
## model gets natural-language framing without weakening the exact-match
## constraint on its output.
build_domain_block <- function(tax) {
  blocks <- vapply(unique(tax$domain), function(d) {
    items <- tax$specific_item[tax$domain == d]
    display <- tax$domain_display[tax$domain == d][1]
    paste0("### ", d, " (", display, ")\nRepresentative items in this domain (not exhaustive):\n- ",
           paste(items, collapse = "\n- "))
  }, character(1))
  paste(blocks, collapse = "\n\n")
}

## ---- System prompt ----
## REVISION (2026-08-31): rewritten for multi-domain output. The
## cross-domain paragraph below is quoted close to verbatim from the
## taxonomy's Coding Rule 2 (including both named guardrails) rather than
## paraphrased, per Workstream C.1's own instruction.
build_domain_system <- function(domain_block) {
  paste0(
    "You are classifying a single extracted unit from a hospital board meeting's minutes ",
    "into one or two governance domains, or NONE if it genuinely doesn't fit any of the ",
    "domains below.\n\n",
    "DOMAINS:\n", domain_block, "\n\n",
    "You will be given the unit's heading path (section / subsection / item titles, if present) ",
    "and its text content. Use BOTH -- the heading path alone is often too generic (\"New Business\", ",
    "a bare item number, a committee name) to tell you the domain; the content is what actually ",
    "carries the signal. Each domain above is headed by its identifier (e.g. Medical_Staff_Clinical_Governance) ",
    "followed by its plain-language name in parentheses -- respond with ONLY the identifier (the part before ",
    "the parentheses, copied exactly, underscores and capitalization included), never the plain-language name.\n\n",
    "CROSS-DOMAIN RULE (Coding Rule 2): Stage 2 may emit up to 2 domains for any unit, decided from ",
    "that unit's actual content -- this is not a pre-flagged property of specific taxonomy items. Any ",
    "two domains can co-occur if a unit's content genuinely, substantively supports both -- do not ",
    "restrict this to a whitelist. Two guardrails, so this doesn't become a general hedge: (a) each of ",
    "the two domains must be independently supported by real content in the unit, not just plausibly ",
    "adjacent -- a unit is not \"cross-domain\" merely because its heading is vague; (b) reserve the ",
    "second domain for units where a single-domain answer would genuinely lose something, not for every ",
    "borderline case.\n\n",
    "Respond with NONE (as the only entry, never alongside a real domain) if the unit is genuinely ",
    "administrative/social/correspondence content that doesn't belong to any domain, or is too vague/",
    "fragmentary to classify with any real confidence. Do not force a guess just to avoid saying NONE. ",
    "For each domain you name, give a confidence (0 to 1) and a one-sentence rationale pointing at what ",
    "in the text drove that specific call -- if you name two domains, each needs its OWN independent ",
    "rationale demonstrating it is separately supported; do not write one rationale covering both."
  )
}

## ---- Output schema: array of 1-2 domain matches from ONE call ----
build_domain_schema <- function(domains) {
  list(
    type = "object",
    properties = list(
      domains = list(
        type = "array",
        minItems = 1,
        maxItems = 2,
        items = list(
          type = "object",
          properties = list(
            domain = list(type = "string", enum = c(domains, "NONE")),
            confidence = list(type = "number"),
            rationale = list(type = "string")
          ),
          required = list("domain", "confidence", "rationale")
        )
      )
    ),
    required = list("domains")
  )
}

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

## ---- classify_unit(): ONE LLM call, returns a validated result ----
## Returns list(domains = data.frame(domain, confidence, rationale) with
## 1-2 rows, or NULL on failure; error = NA_character_ or a description;
## schema_violation = NA_character_ or a note). expand_classification()
## below turns this into 1-2 output rows.
##
## Validation performed HERE, not left to the schema alone -- a local
## model's constrained decoding is a best-effort guardrail, not a
## guarantee:
##   - NONE may not appear alongside a real domain. If the model returns
##     both, that's incoherent, not a legitimate multi-domain case --
##     flagged as a schema_violation and collapsed to NONE alone (NONE is
##     kept, not the real domain, since NONE is the more conservative
##     reading of an incoherent answer).
##   - A duplicate domain (same identifier returned twice) is
##     deduplicated and flagged.
##   - More than 2 entries (schema already caps maxItems at 2, but this is
##     a defensive backstop) is truncated to the first 2 and flagged.
## None of these are silently absorbed -- every violation is counted in
## `schema_violation` and surfaced in both consumer scripts' summaries.
classify_unit <- function(section_title, subsection_title, item_title, unit_text,
                          domain_system, domain_schema, model) {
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
    httr2::request(ollama_base_url) |>
      httr2::req_url_path("/api/generate") |>
      httr2::req_body_json(list(
        model = model, system = domain_system, prompt = prompt_p,
        format = domain_schema, think = FALSE, stream = FALSE,
        options = list(temperature = 0, num_ctx = num_ctx)
      )) |>
      httr2::req_timeout(240) |>
      httr2::req_perform(),
    error = function(e) {
      cat("ERROR:", conditionMessage(e), "\n")
      NULL
    }
  )
  if (is.null(r)) return(list(domains = NULL, error = "error_no_response", schema_violation = NA_character_))
  
  raw <- strip_think_block(trimws(httr2::resp_body_json(r)$response))
  parsed <- tryCatch(jsonlite::fromJSON(strip_json_fences(raw)), error = function(e) NULL)
  if (is.null(parsed) || is.null(parsed$domains) || length(parsed$domains) == 0) {
    return(list(domains = NULL, error = paste0("parse_error, raw=", substr(raw, 1, 200)),
                schema_violation = NA_character_))
  }
  
  dom_df <- tryCatch(as.data.frame(parsed$domains, stringsAsFactors = FALSE), error = function(e) NULL)
  if (is.null(dom_df) || !all(c("domain", "confidence", "rationale") %in% names(dom_df))) {
    return(list(domains = NULL, error = paste0("malformed_domains_field, raw=", substr(raw, 1, 200)),
                schema_violation = NA_character_))
  }
  dom_df$confidence <- suppressWarnings(as.numeric(dom_df$confidence))
  dom_df$domain <- as.character(dom_df$domain)
  dom_df$rationale <- as.character(dom_df$rationale)
  
  schema_violation <- NA_character_
  
  if (any(dom_df$domain == "NONE") && nrow(dom_df) > 1) {
    schema_violation <- "NONE returned alongside a real domain -- collapsed to NONE"
    dom_df <- dom_df[dom_df$domain == "NONE", , drop = FALSE][1, , drop = FALSE]
  }
  if (anyDuplicated(dom_df$domain) > 0) {
    dup_note <- "duplicate domain entries -- deduplicated"
    schema_violation <- if (is.na(schema_violation)) dup_note else paste0(schema_violation, "; ", dup_note)
    dom_df <- dom_df[!duplicated(dom_df$domain), , drop = FALSE]
  }
  if (nrow(dom_df) > 2) {
    trunc_note <- "more than 2 domains returned -- truncated to first 2"
    schema_violation <- if (is.na(schema_violation)) trunc_note else paste0(schema_violation, "; ", trunc_note)
    dom_df <- dom_df[1:2, , drop = FALSE]
  }
  
  list(domains = dom_df, error = NA_character_, schema_violation = schema_violation)
}

## ---- Normalize for agreement comparison ----
## Kept deliberately light (case-fold and trim only) -- both sides
## (taxonomy$domain and domain_hint) are already the same locked-down
## ASCII slug space (see the domain-identifier sanity check in the
## consumer scripts), so aggressive punctuation-stripping normalization
## (needed back when comparing "Corporate/Constitutional" against
## "Corporate / Constitutional") is no longer necessary.
normalize_domain <- function(x) tolower(trimws(x))

## ---- expand_classification(): turn one classify_unit() result into
## 1-2 output rows, each representing one unit-domain match ----
## `domain_rank`: 1 = the first/primary entry the model returned, 2 = the
## secondary entry (only present for genuine 2-domain results). A failed
## call (LLM error or parse failure) still produces exactly one row, with
## llm_domain = NA and the failure reason carried in llm_rationale, so a
## failed unit is never silently dropped from the output.
## `unit_row` must carry: unit_id, meeting_id, fac, section_title,
## subsection_title, item_title, word_count, domain_hint, is_policy_hint,
## unit_text.
##
## REVISION (2026-09-02): added `is_policy_hint` to base_cols below --
## it was present in stage0_batch_units.csv (added to
## step0_extract_structure_REVISED.R the same session) but silently
## dropped here, since this function builds its output columns from a
## fixed allowlist rather than passing unit_row through wholesale. Pure
## metadata carry-through, NOT wired into the LLM prompt/schema --
## policy status stays a Stage 0 deterministic flag (see that file's own
## header note on why), this just stops it from vanishing between the
## units CSV and the Stage 2 output CSV.
expand_classification <- function(unit_row, result) {
  base_cols <- data.frame(
    unit_id = unit_row$unit_id, meeting_id = unit_row$meeting_id, fac = unit_row$fac,
    section_title = unit_row$section_title, subsection_title = unit_row$subsection_title,
    item_title = unit_row$item_title, word_count = unit_row$word_count,
    domain_hint = unit_row$domain_hint, is_policy_hint = unit_row$is_policy_hint,
    stringsAsFactors = FALSE
  )
  
  if (is.null(result$domains)) {
    return(cbind(base_cols, data.frame(
      domain_rank = 1L, llm_domain = NA_character_, llm_confidence = NA_real_,
      llm_rationale = result$error, agrees_with_hint = NA,
      schema_violation = NA_character_, unit_text = unit_row$unit_text,
      stringsAsFactors = FALSE
    )))
  }
  
  hint_tokens <- if (is.na(unit_row$domain_hint)) character(0) else strsplit(unit_row$domain_hint, "; ", fixed = TRUE)[[1]]
  
  rows <- lapply(seq_len(nrow(result$domains)), function(i) {
    d <- result$domains[i, ]
    agrees <- if (is.na(d$domain) || d$domain == "NONE" || length(hint_tokens) == 0) {
      NA
    } else {
      normalize_domain(d$domain) %in% normalize_domain(hint_tokens)
    }
    cbind(base_cols, data.frame(
      domain_rank = as.integer(i), llm_domain = d$domain, llm_confidence = d$confidence,
      llm_rationale = d$rationale, agrees_with_hint = agrees,
      ## schema_violation is a property of the whole call, not a specific
      ## row -- attached to row 1 only so it isn't double-counted if
      ## someone naively sums a column across all rows.
      schema_violation = if (i == 1) result$schema_violation else NA_character_,
      unit_text = unit_row$unit_text,
      stringsAsFactors = FALSE
    ))
  })
  do.call(rbind, rows)
}