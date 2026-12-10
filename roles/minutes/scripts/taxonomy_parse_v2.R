## taxonomy_parse_v2.R
##
## Re-parses Ontario_Hospital_Board_Decision_Taxonomy v3 (Markdown) into
## the reference objects the Domain-Match Funnel reads.
##
## UPDATED: 2026-08-31, for the v3 restructure. v3 retires the combined
## "Governance & Compliance" domain entirely and promotes its two
## Sub-Tiers to standalone `## ` domains (Compliance, Oversight); it
## also moves "Board self-evaluation" from Compliance to Oversight, and
## moves "In-Camera / Closed Meeting session" out of Oversight
## (Flag-Only) into Procedural Markers (unit-level `is_procedural` flag,
## no specific-item row at all). Net effect on this parser: the
## `sub_tier` column and all of the "### Sub-Tier: X" sub-heading
## splitting logic that existed to support Governance & Compliance in
## v2 are gone -- every domain in v3 is a single flat table, same shape
## as the 8 non-Governance domains already had in v2. This is a
## structural simplification, not just a relabeling: the h3-splitting
## branch below is removed rather than left dead, since a
## "sub_tier column now always NA" schema would silently look plausible
## downstream and hide the fact that the whole concept is gone.
##
## NOTE (surfaced, not decided here): DOMAIN_KEYWORDS in
## step0_extract_structure_REVISED.R still keys on "Governance_Compliance"
## and lists In-Camera-flavoured keywords under it. That dictionary is a
## separate hand-maintained file (per step2_domain_match_poc_REVISED.R's
## own "domain-identifier sanity check" comment, it's expected to be kept
## in sync with whatever taxonomy_parse_v2.R produces) and is NOT
## rewritten by this script. Skip decision needed: DOMAIN_KEYWORDS needs
## "Governance_Compliance" split into "Compliance" and "Oversight" keys
## (with keywords reassigned per the v3 doc's item movement), and its
## In-Camera keyword handling needs to move to the procedural-exclusion
## path rather than the domain-hint path. Running the Domain-Match
## Funnel against the newly-written board_taxonomy_reference.rds before
## that file is updated will trip the sanity check referenced above (or
## worse, silently mismatch) -- do that update before re-running
## step0/step2 against v3 output.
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
## this one, and v3 in turn drops Sub-Tier again, returning to a fully
## flat schema for every domain.
##
## INPUT: the v3 taxonomy Markdown file, read from the minutes role's
## scripts folder (E:/HospitalIntelligenceR/roles/minutes/scripts) --
## same location as this parser itself and every other minutes-role
## script, per Skip's Aug 31 confirmation of the role's actual folder
## structure. That filename carries a "_DRAFT" suffix and the doc's own
## Open Flag #7 (document title) is still unresolved -- if Skip renames
## the file when finalizing the title decision, update TAXONOMY_MD to
## match. Left as an explicit config constant rather than a glob/pattern
## match, same reasoning as before: a missing/renamed file should
## hard-stop with a clear message, not silently pick up something
## unexpected.
##
## PATH CONVENTION (2026-08-31): this script previously used
## here::here() for path resolution, whose actual root-detection
## behaviour was an open item ("here::here() path resolution
## dependencies need confirmation before testing" -- MINUTES_STATE.md).
## Per Skip's direction this session, that's resolved by dropping
## here::here() entirely in favour of the explicit absolute paths below,
## matching the convention every other minutes-role script already uses
## (see e.g. minutes_classify.R's "Run from: E:/HospitalIntelligenceR"
## header and its plain-string EXTRACT_DIR/INDEX_FILE/AUDIT_FILE
## constants) -- no ambiguity about what working directory RStudio
## happened to have open when this is sourced or run standalone. The
## `here` package is no longer a dependency of this script.
##
## FOLDER STRUCTURE (2026-08-31, per Skip): the minutes role does NOT use
## a top-level E:/HospitalIntelligenceR/data folder -- every prior
## reference to one in this script (OUT_DIR, the .rds/.csv/.txt writes
## below) is now the minutes role's own outputs folder,
## E:/HospitalIntelligenceR/roles/minutes/outputs. Scripts (including
## this parser and the taxonomy markdown it reads) live in
## E:/HospitalIntelligenceR/roles/minutes/scripts -- flagged, not
## confirmed, that the taxonomy doc itself belongs alongside the scripts
## rather than in outputs/ or elsewhere; update TAXONOMY_MD below if not.
##
## OUTPUT (written to E:/HospitalIntelligenceR/roles/minutes/outputs/):
##   board_taxonomy_reference.rds   -- one row per specific item (43 rows
##     expected in v3): domain (ASCII snake_case slug -- the canonical,
##     code-facing identifier; see the slug-convention note below),
##     domain_display (original human-readable heading, for prose/charts
##     only), specific_item, action_type, authority_tier, source_basis,
##     identified_by, notes. This is a flat data.frame. CHANGE FROM v2:
##     the `sub_tier` column is dropped entirely (it only ever existed
##     for Governance & Compliance, which no longer exists as a domain)
##     -- any downstream code still referencing taxonomy$sub_tier will
##     error, which is the intended behaviour (per house style: a hard
##     failure surfaces the v2->v3 dependency, rather than silently
##     returning NULL/NA and masking it).
##   board_taxonomy_procedural.rds  -- the Procedural Markers reference
##     table (category, examples) -- NOT used for actual exclusion logic
##     (that stays PROCEDURAL_EXCLUDED_KEYWORDS in
##     step0_extract_structure_REVISED.R, per the taxonomy doc's own
##     note); this is the human-readable canonical list only. v3 adds a
##     5th row here (In-Camera / Closed Meeting session) -- no parser
##     change needed, this table's shape (category | examples) is
##     unchanged, only its row count grows.
##   board_taxonomy_coding_rules.txt -- the 4 Coding Rules, verbatim,
##     one per line, for pasting directly into the Stage 2 system prompt
##     per the doc's own instruction ("quote verbatim into the Stage 2
##     prompt"). Still 4 rules in v3 (rule text content changed --
##     Coding Rule 2's accreditation example and Coding Rule 4's note --
##     but rule count is unchanged).
##
## Also runs integrity checks (hard-stop, no silent fallback, per house
## style) before writing anything: expected domain count (10), expected
## item count (43), no missing required fields, canonical domain-name
## spelling. The v2-era sub_tier checks are removed, not left in a
## permanently-vacuous "always true" state -- a check that can never
## fail is worse than no check, since it looks like coverage that isn't
## there.
##
## ---------------------------------------------------------------------

rm(list = ls())

## ---- Config ----
## No `here` dependency -- see the PATH CONVENTION note above. Explicit
## absolute paths matching the minutes role's actual folder structure.
MINUTES_SCRIPTS <- "E:/HospitalIntelligenceR/roles/minutes/scripts"
MINUTES_OUTPUTS <- "E:/HospitalIntelligenceR/roles/minutes/outputs"

TAXONOMY_MD <- file.path(MINUTES_SCRIPTS, "Ontario_Hospital_Board_Decision_Taxonomy_v3_DRAFT.md")
                                                            # <-- confirm/replace
                                                            #     if Skip has renamed
                                                            #     the file (e.g. once
                                                            #     Open Flag #7, the
                                                            #     document-title
                                                            #     question, is settled)
                                                            #     or moved it out of
                                                            #     scripts/.
OUT_DIR <- MINUTES_OUTPUTS
dir.create(OUT_DIR, showWarnings = FALSE, recursive = TRUE)

if (!file.exists(TAXONOMY_MD)) {
  stop("\n\nCannot find taxonomy file:\n  ", TAXONOMY_MD,
       "\n\nUpdate TAXONOMY_MD at the top of this script to point at the ",
       "saved v3 markdown file.\n", call. = FALSE)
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

## Match by prefix, not exact string -- em-dash rendering and minor
## trailing-text drift between doc revisions shouldn't silently break
## section detection. (v3's actual heading text for these two dropped
## their v2-era parenthetical suffixes -- "Coding Rules" no longer says
## "new in v2", "Procedural Markers" no longer says "Workstream A item
## 2" -- prefix matching absorbs that without needing an edit here.)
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

## ---- Domain slug convention (locked down 2026-08-28, unchanged in v3) ----
## The `domain` column is the canonical, code-facing identifier used
## everywhere for matching/joining/enum purposes (DOMAIN_KEYWORDS keys in
## step0_extract_structure.R, the LLM's constrained-output enum in
## step2_domain_match_poc.R, any future join). It is an ASCII snake_case
## slug -- e.g. "Corporate_Constitutional", "Compliance", "Oversight" --
## derived ONCE, here, from each domain's markdown heading. Per the v3
## doc's Coding Rule 4 note, Compliance and Oversight (the two new v3
## domain names) carry no slash/spacing ambiguity of their own -- this
## same slug function applies to them with no special-casing needed.
## `domain_display` carries the original human-readable heading (with
## its natural slashes/spaces/ampersands) for prose, chart legends, and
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

## Canonical column-name map: source header (any case) -> our field name.
## No "sub-tier" entry -- v3 dropped that column from every table (it
## only ever existed on Governance & Compliance's sub-tables in v2, and
## that domain is gone). If a stray "Sub-Tier" column somehow survives
## in a copy-pasted table, standardize_cols() below silently drops it
## (COLMAP lookup misses -> excluded), which is the same behaviour v1
## already relied on for any unrecognized column -- not a new risk.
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

## ---- Walk each domain section: one flat table per domain ----
## CHANGE FROM v2: the v2 script branched here on whether a domain had
## "### Sub-Tier: X" sub-headings (true only for Governance & Compliance)
## and parsed each sub-tier block separately. v3 has no sub-tiered
## domains left -- Compliance and Oversight are each a single `## `
## section with one table, exactly like every other domain -- so that
## branch and the h3-splitting logic it required are removed rather than
## kept as permanently-dead code behind a condition that can never fire.
all_items <- list()

for (i in seq_along(domain_section_idx)) {
  start <- domain_section_idx[i]
  end <- section_end(start)
  domain_name <- domain_titles[i]
  ## Strip a trailing "(New in v3 — ...)" or "*(New in v3 — ...)*" style
  ## annotation from the heading text itself -- the canonical domain
  ## name is the part before any such parenthetical/em-dash annotation,
  ## whether or not it's additionally wrapped in italics markers. (v3's
  ## Compliance/Oversight headings themselves carry no such suffix -- the
  ## "(New in v3 -- ...)" text sits in an italicized line *below* the
  ## heading, not on the heading line -- but this strip is left in place
  ## defensively in case a future revision puts one there.)
  domain_name <- trimws(sub("\\s*\\*?\\(.*$", "", domain_name))

  body <- lines[start:end]
  tbl <- parse_pipe_table(body)
  if (!is.null(tbl)) {
    tbl <- standardize_cols(tbl)
    tbl$domain <- domain_name
    all_items[[length(all_items) + 1]] <- tbl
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
## CHANGE FROM v2: no `sub_tier` column in this list -- dropped entirely.
taxonomy <- taxonomy[, c("domain", "domain_display", "specific_item", "action_type",
                         "authority_tier", "source_basis", "identified_by", "notes")]
rownames(taxonomy) <- NULL

## ---- Procedural Markers table (separate object, not folded into taxonomy) ----
## v3 adds a 5th row (In-Camera / Closed Meeting session) to this table --
## no parsing change needed, the table shape (category | examples) is
## unchanged.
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
## (no silent fallback). These encode what we *know* v3 should look like;
## if the doc changes again, this is the guard that should trip, not a
## silent bad parse.
## =======================================================================

stopifnot(
  "Expected 10 domains in v3 (the v2 9, minus Governance & Compliance, plus its two successor domains Compliance and Oversight) -- got a different count. Check for a renamed/missing/duplicated '## ' heading." =
    length(unique(taxonomy$domain)) == 10,

  "specific_item has missing values -- a table row failed to parse cleanly." =
    !anyNA(taxonomy$specific_item) && all(nzchar(taxonomy$specific_item)),

  "action_type has missing values." =
    !anyNA(taxonomy$action_type) && all(nzchar(taxonomy$action_type)),

  "authority_tier has missing values." =
    !anyNA(taxonomy$authority_tier) && all(nzchar(taxonomy$authority_tier)),

  "Canonical domain naming (locked down 2026-08-28): every `domain` value must be an ASCII snake_case slug (letters/digits/underscore only, no leading/trailing/double underscore) -- no slashes, spaces, or ampersands. This generalizes the old Coding Rule 4 check (which only guarded the one Corporate/Constitutional spelling) to all 10 domains, since the actual fix is the slug convention itself, not a one-off spelling correction." =
    all(grepl("^[A-Za-z0-9]+(_[A-Za-z0-9]+)*$", taxonomy$domain)),

  "domain_display has missing values -- every row should carry its original human-readable heading alongside the slug." =
    !anyNA(taxonomy$domain_display) && all(nzchar(taxonomy$domain_display)),

  "Coding Rules: expected 4 numbered rules (per Workstream A), found a different count." =
    length(coding_rules) == 4,

  "Expected 43 total specific items in v3 (confirmed by hand-count against the v3 draft: 2 Executive Leadership + 4 Medical Staff & Clinical Governance + 9 Financial Stewardship + 5 Strategic Direction + 6 Quality & Patient Safety + 3 Corporate/Constitutional + 3 Compliance + 5 Oversight + 3 Risk Management + 3 Community Relations & Partnerships = 43; two fewer than v2's 45: In-Camera / Closed Meeting session moved to the unit-level is_procedural flag, and Board meeting minutes was removed August 31, 2026 as a procedural duplicate of the existing Prior minutes approval Procedural Marker category. If this trips on a legitimate future taxonomy edit, update the expected count here deliberately -- don't just relax the check." =
    nrow(taxonomy) == 43
)

cat("Integrity checks passed.\n\n")
cat("Parsed", nrow(taxonomy), "specific items across", length(unique(taxonomy$domain)), "domains.\n")
print(table(taxonomy$domain, useNA = "ifany"))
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
