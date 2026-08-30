## taxonomy_parse_v2.R
##
## Re-parses Ontario_Hospital_Board_Decision_Taxonomy v2 (Markdown) into
## the reference objects the Domain-Match Funnel reads.
##
## Written: 2026-08-28. Replaces the prior parser, which was tied to the
## superseded two-pass pipeline and could not handle v2's new `Sub-Tier`
## column (Governance & Compliance only) or the doc's restructured
## non-tabular sections (Coding Rules, Procedural Markers).
##
## WHY A FULL REWRITE, NOT A PATCH: the old parser isn't present anywhere
## in project knowledge or RESOURCES.md's manifest -- same "untraceable"
## pattern already seen once with minutes_analytical_master.R (see
## MINUTES_STATE.md, Aug 2). Rather than guess at its internals, this is
## a clean rebuild against v2's actual structure. If the old parser
## turns up later, worth a diff against this one out of curiosity, but
## not a blocker -- v1's schema (flat, no Sub-Tier) is fully subsumed by
## this one (sub_tier is simply NA for the 8 domains that don't have it).
##
## INPUT: the v2 taxonomy Markdown file. Update TAXONOMY_MD below once
## Skip has saved the reviewed draft into the repo under its permanent
## name (per PROJECT_STATE.md's Session-End Checklist, this replaces
## v1's BoardDecisionTaxonomy.md -- filename TBD at time of writing).
##
## OUTPUT (written to data/):
##   board_taxonomy_reference.rds   -- one row per specific item (45 rows
##     expected in v2): domain (ASCII snake_case slug -- the canonical,
##     code-facing identifier; see the slug-convention note below),
##     domain_display (original human-readable heading, for prose/charts
##     only), sub_tier, specific_item, action_type,
##     authority_tier, source_basis, identified_by, notes.
##     This is a flat data.frame, same shape contract as v1
##     (unique(taxonomy$domain), taxonomy$specific_item[...] both still
##     work unchanged) -- only two things are new: the sub_tier column
##     (NA except Governance & Compliance's 10 rows), and 9 domains
##     instead of 8.
##   board_taxonomy_procedural.rds  -- the Procedural Markers reference
##     table (category, examples) -- NOT used for actual exclusion logic
##     (that stays PROCEDURAL_EXCLUDED_KEYWORDS in step0_extract_structure.R,
##     per the taxonomy doc's own note); this is the human-readable
##     canonical list only.
##   board_taxonomy_coding_rules.txt -- the 4 Coding Rules, verbatim,
##     one per line, for pasting directly into the Stage 2 system prompt
##     per the doc's own instruction ("quote verbatim into the Stage 2
##     prompt").
##
## Also runs integrity checks (hard-stop, no silent fallback, per house
## style) before writing anything: expected domain count, no missing
## required fields, canonical domain-name spelling, sub_tier confined to
## Governance & Compliance with only the two expected values.
##
## ---------------------------------------------------------------------

rm(list = ls())

if (!requireNamespace("here", quietly = TRUE)) install.packages("here")
library(here)

## ---- Config ----
TAXONOMY_MD <- here::here("BoardDecisionTaxonomy_v2.md")  # <-- confirm/replace
                                                            #     with the real
                                                            #     saved filename
OUT_DIR <- here::here("data")
dir.create(OUT_DIR, showWarnings = FALSE, recursive = TRUE)

if (!file.exists(TAXONOMY_MD)) {
  stop("\n\nCannot find taxonomy file:\n  ", TAXONOMY_MD,
       "\n\nUpdate TAXONOMY_MD at the top of this script to point at the ",
       "saved v2 markdown file.\n", call. = FALSE)
}

## ---- Read + normalize lines ----
## Handles CRLF, and left-trims every line individually rather than
## detecting one "common" indent -- some exported copies of this doc
## carry inconsistent per-line indentation artifacts (e.g. an outer
## bullet/quote wrapper), and heading/table-row detection below only
## ever looks at line-start markers, so left-trimming is both simpler
## and more robust than assuming a single uniform offset. Trailing
## whitespace and internal spacing (table cell padding) are untouched
## here -- cell values are trimmed separately during table parsing.
## Read declaring the source encoding explicitly (this doc uses
## em-dashes and curly quotes throughout). On a non-UTF-8 session
## locale (seen in testing; may or may not apply on Skip's machine),
## these can otherwise get silently replaced with literal
## "<U+2014>"-style escape text on *write* rather than read -- see the
## useBytes=TRUE writes below, which is the actual fix for that.
raw <- readLines(TAXONOMY_MD, warn = FALSE, encoding = "UTF-8")
raw <- gsub("\r$", "", raw)
lines <- sub("^[ \t]+", "", raw)

## Strip a stray leading list-marker artifact sometimes seen on the very
## first line only (e.g. "- - # Title"), without touching legitimate
## content lines that start with "-" (taxonomy notes, bullets elsewhere).
lines[1] <- sub("^(-\\s*)+(?=#)", "", lines[1], perl = TRUE)

n <- length(lines)

## ---- Locate section boundaries by heading level ----
is_h1 <- grepl("^#\\s", lines)
is_h2 <- grepl("^##\\s", lines)
is_h3 <- grepl("^###\\s", lines)

h2_idx <- which(is_h2)
h2_titles <- trimws(sub("^##\\s*", "", lines[h2_idx]))

stopifnot(
  "Expected at least one '## ' domain/section heading -- got zero. Check TAXONOMY_MD points at the right file and that heading markers survived whatever produced this copy." =
    length(h2_idx) > 0
)

NON_DOMAIN_HEADINGS <- c(
  "Coding Rules (new in v2 — quote verbatim into the Stage 2 prompt)",
  "Procedural Markers (excluded from domain matching, tracked by flag — Workstream A item 2)",
  "Open Flags for Review",
  "Revision Log"
)
## Match by prefix, not exact string -- em-dash rendering and minor
## trailing-text drift between doc revisions shouldn't silently break
## section detection.
is_non_domain <- vapply(h2_titles, function(t) {
  any(startsWith(t, c("Coding Rules", "Procedural Markers", "Open Flags for Review", "Revision Log")))
}, logical(1))

domain_section_idx <- h2_idx[!is_non_domain]
domain_titles <- h2_titles[!is_non_domain]

cat("Domain sections found (", length(domain_section_idx), "):\n  ",
    paste(domain_titles, collapse = "\n  "), "\n\n", sep = "")

section_end <- function(start_idx) {
  later_h2 <- h2_idx[h2_idx > start_idx]
  if (length(later_h2) > 0) min(later_h2) - 1 else n
}

## ---- Domain slug convention (locked down 2026-08-28) ----
## The `domain` column is the canonical, code-facing identifier used
## everywhere for matching/joining/enum purposes (DOMAIN_KEYWORDS keys in
## step0_extract_structure.R, the LLM's constrained-output enum in
## step2_domain_match_poc.R, any future join). It is an ASCII snake_case
## slug -- e.g. "Corporate_Constitutional", "Medical_Staff_Clinical_Governance"
## -- derived ONCE, here, from each domain's markdown heading. This is the
## actual fix for the "Corporate/Constitutional" vs "Corporate / Constitutional"
## drift bug the old pipeline had: that bug wasn't really about which
## punctuation was better, it was about two files hand-typing the same
## name independently and drifting. A slug generated in exactly one place
## and read everywhere else can't drift the same way. Slashes, spaces,
## and ampersands (all three appear in the original headings) are equally
## collapsed to underscore -- no literal "_and_" substitution for "&".
## `domain_display` carries the original human-readable heading (with its
## natural slashes/spaces/ampersands) for prose, chart legends, and
## publication output -- never for matching.
slugify_domain <- function(x) {
  x <- gsub("[^A-Za-z0-9]+", "_", x)
  gsub("^_+|_+$", "", x)
}


## Returns a data.frame keyed by the table's own header row (trimmed),
## so column order in the source doc doesn't matter -- only column
## *names* do. Tolerant of a leading/trailing empty cell from the outer
## pipes.
parse_pipe_table <- function(block_lines) {
  is_row <- grepl("^\\|", trimws(block_lines))
  row_lines <- block_lines[is_row]
  if (length(row_lines) < 2) return(NULL)  # need header + separator at least

  split_row <- function(l) {
    cells <- strsplit(l, "\\|")[[1]]
    cells <- trimws(cells)
    ## drop the empty leading/trailing artifact from a line starting/ending with "|"
    if (length(cells) > 0 && !nzchar(cells[1])) cells <- cells[-1]
    if (length(cells) > 0 && !nzchar(cells[length(cells)])) cells <- cells[-length(cells)]
    cells
  }

  header <- split_row(row_lines[1])
  ## row 2 is the "---|---|---" separator -- confirm and skip
  sep_row <- split_row(row_lines[2])
  stopifnot(
    "Second row of a detected pipe table doesn't look like a header separator (expected all-dashes cells)." =
      all(grepl("^:?-+:?$", sep_row))
  )
  data_rows <- row_lines[-(1:2)]
  if (length(data_rows) == 0) return(NULL)

  parsed <- lapply(data_rows, split_row)
  ## pad/truncate defensively to header length rather than hard-stop --
  ## a malformed row is a data problem worth surfacing via NA, not a
  ## reason to kill the whole parse (unlike the structural checks above,
  ## which guard the parser's own assumptions).
  parsed <- lapply(parsed, function(r) {
    length(r) <- length(header)
    r
  })
  df <- as.data.frame(do.call(rbind, parsed), stringsAsFactors = FALSE)
  names(df) <- header
  df
}

## Canonical column-name map: source header (any case) -> our field name
COLMAP <- c(
  "specific item"  = "specific_item",
  "action type"    = "action_type",
  "authority tier" = "authority_tier",
  "source basis"   = "source_basis",
  "identified by"  = "identified_by",
  "notes"          = "notes"
)

standardize_cols <- function(df) {
  key <- tolower(trimws(names(df)))
  mapped <- COLMAP[key]
  ok <- !is.na(mapped)
  df <- df[, ok, drop = FALSE]
  names(df) <- mapped[ok]
  df
}

## ---- Walk each domain section, splitting on Sub-Tier subheadings where present ----
all_items <- list()

for (i in seq_along(domain_section_idx)) {
  start <- domain_section_idx[i]
  end <- section_end(start)
  domain_name <- domain_titles[i]
  ## Strip a trailing "(new domain, v2 — ...)" or "*(new domain, v2 — ...)*"
  ## style annotation from the heading text itself -- the canonical domain
  ## name is the part before any such parenthetical/em-dash annotation,
  ## whether or not it's additionally wrapped in italics markers.
  domain_name <- trimws(sub("\\s*\\*?\\(.*$", "", domain_name))

  body <- lines[start:end]
  h3_local <- which(grepl("^###\\s", body))

  if (length(h3_local) == 0) {
    ## No sub-tiers in this domain -- one table (or zero, e.g. if a
    ## domain heading exists with no table yet) for the whole section.
    tbl <- parse_pipe_table(body)
    if (!is.null(tbl)) {
      tbl <- standardize_cols(tbl)
      tbl$domain <- domain_name
      tbl$sub_tier <- NA_character_
      all_items[[length(all_items) + 1]] <- tbl
    }
  } else {
    ## Sub-tiered domain (Governance & Compliance in v2): one block per
    ## "### Sub-Tier: X" heading, each parsed independently.
    starts <- h3_local
    ends <- c(h3_local[-1] - 1, length(body))
    for (j in seq_along(starts)) {
      sub_title <- trimws(sub("^###\\s*", "", body[starts[j]]))
      ## Expect "Sub-Tier: Compliance" / "Sub-Tier: Oversight" style;
      ## take the token after the colon as the sub_tier value, falling
      ## back to the raw heading text (annotation stripped) if the
      ## "Sub-Tier:" prefix isn't there for some reason -- surfaced via
      ## the integrity check below either way, not silently accepted.
      sub_val <- if (grepl("^Sub-Tier\\s*:", sub_title, ignore.case = TRUE)) {
        trimws(sub("^Sub-Tier\\s*:\\s*", "", sub_title, ignore.case = TRUE))
      } else {
        sub_title
      }
      sub_val <- trimws(sub("\\s*\\*?\\(.*$", "", sub_val))

      sub_body <- body[starts[j]:ends[j]]
      tbl <- parse_pipe_table(sub_body)
      if (!is.null(tbl)) {
        tbl <- standardize_cols(tbl)
        tbl$domain <- domain_name
        tbl$sub_tier <- sub_val
        all_items[[length(all_items) + 1]] <- tbl
      }
    }
  }
}

stopifnot(
  "Parsed zero domain tables -- something structural is wrong (heading detection or table detection). Not writing anything." =
    length(all_items) > 0
)

taxonomy <- do.call(rbind, all_items)
taxonomy$domain_display <- taxonomy$domain
taxonomy$domain <- slugify_domain(taxonomy$domain)
## Column order for readability; content unaffected. `domain` (slug) first
## since it's the canonical/matching column; `domain_display` immediately
## after it so the human-readable pairing is obvious on inspection.
taxonomy <- taxonomy[, c("domain", "domain_display", "sub_tier", "specific_item", "action_type",
                         "authority_tier", "source_basis", "identified_by", "notes")]
rownames(taxonomy) <- NULL

## ---- Procedural Markers table (separate object, not folded into taxonomy) ----
proc_idx <- h2_idx[startsWith(h2_titles, "Procedural Markers")]
procedural <- NULL
if (length(proc_idx) == 1) {
  proc_body <- lines[proc_idx:section_end(proc_idx)]
  proc_tbl <- parse_pipe_table(proc_body)
  if (!is.null(proc_tbl)) {
    names(proc_tbl) <- tolower(trimws(names(proc_tbl)))
    names(proc_tbl)[names(proc_tbl) == "category"] <- "category"
    names(proc_tbl)[names(proc_tbl) == "examples"] <- "examples"
    procedural <- proc_tbl
  }
}

## ---- Coding Rules (verbatim numbered list, for the Stage 2 prompt) ----
rules_idx <- h2_idx[startsWith(h2_titles, "Coding Rules")]
coding_rules <- character(0)
if (length(rules_idx) == 1) {
  rules_body <- lines[rules_idx:section_end(rules_idx)]
  rule_lines <- grep("^[0-9]+\\.\\s", rules_body, value = TRUE)
  coding_rules <- trimws(rule_lines)
}

## =======================================================================
## Integrity checks -- hard-stop on anything unexpected, per house style
## (no silent fallback). These encode what we *know* v2 should look like;
## if the doc changes again, this is the guard that should trip, not a
## silent bad parse.
## =======================================================================

stopifnot(
  "Expected 9 domains in v2 (8 original + Community Relations & Partnerships) -- got a different count. Check for a renamed/missing/duplicated '## ' heading." =
    length(unique(taxonomy$domain)) == 9,

  "specific_item has missing values -- a table row failed to parse cleanly." =
    !anyNA(taxonomy$specific_item) && all(nzchar(taxonomy$specific_item)),

  "action_type has missing values." =
    !anyNA(taxonomy$action_type) && all(nzchar(taxonomy$action_type)),

  "authority_tier has missing values." =
    !anyNA(taxonomy$authority_tier) && all(nzchar(taxonomy$authority_tier)),

  "Canonical domain naming (locked down 2026-08-28): every `domain` value must be an ASCII snake_case slug (letters/digits/underscore only, no leading/trailing/double underscore) -- no slashes, spaces, or ampersands. This generalizes the old Coding Rule 4 check (which only guarded the one Corporate/Constitutional spelling) to all 9 domains, since the actual fix is the slug convention itself, not a one-off spelling correction." =
    all(grepl("^[A-Za-z0-9]+(_[A-Za-z0-9]+)*$", taxonomy$domain)),

  "domain_display has missing values -- every row should carry its original human-readable heading alongside the slug." =
    !anyNA(taxonomy$domain_display) && all(nzchar(taxonomy$domain_display)),

  "sub_tier is populated outside Governance & Compliance -- sub_tier should be NA for all other domains in v2." =
    all(is.na(taxonomy$sub_tier[taxonomy$domain != "Governance_Compliance"])),

  "Governance & Compliance rows are missing a sub_tier value -- every row in this domain should carry Compliance or Oversight." =
    !anyNA(taxonomy$sub_tier[taxonomy$domain == "Governance_Compliance"]),

  "Unexpected sub_tier value(s) found -- only 'Compliance' and 'Oversight' are defined in v2." =
    all(na.omit(unique(taxonomy$sub_tier)) %in% c("Compliance", "Oversight")),

  "Coding Rules: expected 4 numbered rules (per Workstream A), found a different count." =
    length(coding_rules) == 4,

  "Expected 45 total specific items in v2 (confirmed by hand-count against the reviewed draft: 2 Executive Leadership + 4 Medical Staff + 9 Financial Stewardship + 5 Strategic Direction + 6 Quality & Patient Safety + 3 Corporate/Constitutional + 10 Governance & Compliance + 3 Risk Management + 3 Community Relations & Partnerships). If this trips on a legitimate future taxonomy edit, update the expected count here deliberately -- don't just relax the check." =
    nrow(taxonomy) == 45
)

cat("Integrity checks passed.\n\n")
cat("Parsed", nrow(taxonomy), "specific items across", length(unique(taxonomy$domain)), "domains.\n")
print(table(taxonomy$domain, useNA = "ifany"))
cat("\nGovernance & Compliance sub-tier breakdown:\n")
print(table(taxonomy$sub_tier[taxonomy$domain == "Governance_Compliance"]))
if (!is.null(procedural)) {
  cat("\nProcedural Markers table:", nrow(procedural), "categories.\n")
}
cat("\nCoding Rules extracted:", length(coding_rules), "\n")

## ---- Write outputs ----
saveRDS(taxonomy, file.path(OUT_DIR, "board_taxonomy_reference.rds"))
cat("\nWrote:", file.path(OUT_DIR, "board_taxonomy_reference.rds"), "\n")

if (!is.null(procedural)) {
  saveRDS(procedural, file.path(OUT_DIR, "board_taxonomy_procedural.rds"))
  cat("Wrote:", file.path(OUT_DIR, "board_taxonomy_procedural.rds"), "\n")
} else {
  cat("NOTE: Procedural Markers table not found/parsed -- board_taxonomy_procedural.rds NOT written. Check the '## Procedural Markers' heading text if this is unexpected.\n")
}

## Explicit UTF-8 output connections for both text outputs below --
## same belt-and-suspenders reasoning as the read side above, so an
## em-dash or curly quote in a Notes field or a Coding Rule can't get
## silently replaced with literal "<U+2014>"-style escape text on a
## non-UTF-8 session locale.
## useBytes=TRUE writes each string's stored bytes as-is (they're
## already correctly UTF-8-encoded internally from the read step above)
## with no further encoding-conversion layer -- deliberately NOT using
## a pre-opened file(..., encoding="UTF-8") connection here, since that
## adds a native-encoding round-trip that broke on a non-UTF-8 session
## locale in testing (silently producing "<U+2014>"-style escape text,
## or on some builds an outright conversion error).
writeLines(coding_rules, file.path(OUT_DIR, "board_taxonomy_coding_rules.txt"), useBytes = TRUE)
cat("Wrote:", file.path(OUT_DIR, "board_taxonomy_coding_rules.txt"), "\n")

## Also a human-readable CSV mirror for spot-checking in Excel-adjacent
## tools -- NEVER open this one in Excel itself (house rule: Excel
## silently rewrites ISO dates; no dates here, but keep the habit).
## CSV is a review export only -- the .rds above is the one anything
## downstream should ever read.
## Same useBytes reasoning as above -- write.csv() itself (even writing
## to stdout() and capturing) goes through a connection encoding
## round-trip that broke on a non-UTF-8 session locale in testing, so
## the CSV is hand-built here (standard double-quote-everything CSV
## quoting -- fields in this table are simple prose, no embedded
## newlines) and written with writeLines(..., useBytes=TRUE).
csv_quote <- function(x) {
  x <- ifelse(is.na(x), "", x)
  paste0('"', gsub('"', '""', x, fixed = TRUE), '"')
}
csv_lines <- c(
  paste(csv_quote(names(taxonomy)), collapse = ","),
  apply(taxonomy, 1, function(r) paste(csv_quote(r), collapse = ","))
)
writeLines(csv_lines, file.path(OUT_DIR, "board_taxonomy_reference_REVIEW.csv"), useBytes = TRUE)
cat("Wrote (review export only):", file.path(OUT_DIR, "board_taxonomy_reference_REVIEW.csv"), "\n")
