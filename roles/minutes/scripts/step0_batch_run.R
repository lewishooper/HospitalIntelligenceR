## step0_batch_run.R
## TestCode pilot (v2 / "fresh pilot") -- Stage 0 batch sanity check.
##
## Runs the Stage 0 extractor (step0_extract_structure.R) across a sample
## of real meetings from minutes_analytical_master.rds, before any
## fine-tuning. Goal per Skip's Aug 22 review: confirm the process holds
## up on a bigger, more varied sample before acting on anything specific
## (e.g. the Sinai formal-vs-informal-approval wording noted during
## review -- logged, not addressed yet, see the Stage 0 design note).
##
## Run this via source()/Rscript with no working-directory assumptions --
## paths are absolute (see MINUTES_SCRIPTS/MINUTES_OUTPUTS below).
## Reads step0_extract_structure_REVISED.R and minutes_analytical_master.rds
## from the minutes role's scripts/outputs folders (see the 2026-08-31
## revision note below for the folder-structure change from the
## TestCode-root/`data/`/`working/` layout this doc block used to
## describe).
## Outputs (both under E:/HospitalIntelligenceR/roles/minutes/outputs):
##   working/stage0_batch_units.csv -- every extracted unit, one row each,
##                                      tagged with meeting_id. Intermediate
##                                      data for a later stage to read.
##   stage0_batch_summary.csv       -- one row per sampled meeting: unit
##                                      counts, flag rates, domain-hint
##                                      coverage, and a structure_flag.
## Send both back (or just paste the printed summary) for review.
##
## ---------------------------------------------------------------------
## REVISION NOTE (Aug 22, 2026, this session): the copy of this script
## Skip had on hand turned out to be an EARLIER draft than the one the
## project's handoff notes describe as "ready for a full-corpus run" --
## the fixes below were never saved anywhere durable, so they're being
## re-applied here from the handoff doc's own description of what broke
## and how it was fixed, then re-validated against a fresh synthetic
## fixture (see the accompanying message for the fixture/test results).
## Six changes from the version you had:
##   1. Date column: was hardcoded to `doc_date`, which silently returns
##      NULL on a tibble instead of erroring. Real column is
##      `meeting_date` -- now resolved defensively (tries meeting_date
##      first, falls back to doc_date, errors with a clear message and
##      the real column list if neither exists).
##   2. Sampling-exclusion check: was rownames-based, which silently
##      breaks on tibbles (they don't preserve original rownames across
##      subsetting) and could let the same meeting be sampled twice.
##      Replaced with an explicit integer row-index column.
##   3. tier / hospital-name / filename passthrough: these weren't
##      carried into the output at all before. Added, with defensive
##      column-name detection since the exact hospital-name/filename
##      column names aren't confirmed from this side -- check the
##      "Resolved columns" line the script prints at startup and tell
##      me if any of them guessed wrong.
##   4. tier == "summary" auto-exclusion: wasn't implemented. Added,
##      with a printed count, per the fresh-pilot's assumption #2
##      (summary-tier minutes are out of scope for now).
##   5. EXCLUDE_FACS list: wasn't implemented. Added with FAC 781 (two-
##      column layout + non-numeric headings -- outside what the numbered-
##      heading parser can handle), meant to grow as more turn up.
##   6. structure_flag column (OK / MOSTLY_UNSTRUCTURED /
##      NO_HEADERS_DETECTED): wasn't implemented. Added using a heuristic
##      based on what fraction of a meeting's units actually hit a real
##      item-level heading -- this is a reconstruction, not recovered
##      original code (the original logic wasn't saved either), so treat
##      the thresholds as a first pass and tell me if they look wrong
##      once you see real output.
##   Output location also moved from the project root to working/ (units)
##   and outputs/ (summary), matching step3c_two_pass.R's own convention.
## ---------------------------------------------------------------------
##
## REVISION NOTE (Aug 22, 2026, same day, later): Skip ran the above
## version against the real, full corpus -- SAMPLE_SIZE 200 -- for the
## first time. 200 of 200 sampled meetings produced units cleanly (no
## ERROR / ZERO_UNITS), across a genuinely varied real corpus (.txt,
## .pdf, .docx, mixed tier values). Two things came out of that run:
##   1. hospital_name was NA for every row -- none of the guessed
##      candidate column names matched. Confirmed real column name:
##      `MOHMasterName`. Added to the front of the candidate list below.
##   2. Real signal, not a bug: of 31/200 meetings flagged by
##      structure_flag, structure problems clustered hard on a few
##      facilities rather than spreading evenly -- FAC 858 (6 of 31, all
##      NO_HEADERS_DETECTED), FAC 606 (5 of 31, all NO_HEADERS_DETECTED),
##      and FAC 933 (4 of 31, all MOSTLY_UNSTRUCTURED) alone account for
##      15 of the 31 flags. Worth pulling a raw full_text sample from
##      858 and 606 specifically to see what format they're actually in
##      before deciding whether to extend the parser or add them to
##      EXCLUDE_FACS -- not done yet, flagged for Skip's judgment call.
## ---------------------------------------------------------------------
##
## REVISION NOTE (Aug 22, same day, later still): two more changes from
## Skip's real 200-meeting output and follow-up samples:
##   1. `fac` is now zero-padded to a 3-character string (project
##      convention) -- was silently losing leading zeros wherever the
##      real column stores it as numeric or unpadded. See
##      normalize_fac() right after the data load below.
##   2. The structure_flag heuristic was WRONG for flat single-level
##      documents (RVH/FAC 606, Windsor Regional/FAC 933 -- real samples
##      Skip pulled after seeing them flagged NO_HEADERS_DETECTED,
##      confirming the flag was a false positive, not a real parsing
##      failure). Rebuilt using section_num/word-share instead of
##      unit_kind or item_num -- full reasoning is at classify_structure()
##      below, including a second wrong attempt caught and fixed before
##      delivery this time.
## ---------------------------------------------------------------------
##
## REVISION NOTE (Aug 23, 2026): take-3 classify_structure() confirmed
## OK on a 15-meeting re-run, but that run (same seed=42/SAMPLE_SIZE=15
## draw as every prior round) didn't happen to include FAC 606 (RVH),
## 858, or 933 (Windsor Regional) -- the three facilities that clustered
## hardest in the original 200-meeting run. Two changes for this round:
##   1. SAMPLE_SIZE back up to 200 (full-corpus-ish, per the handoff
##      doc's own "next step" note), so the stratified one-per-facility
##      draw actually includes 606/858/933 again instead of relying on
##      chance with a small sample.
##   2. Added a WATCHLIST block at the end of the script that pulls out
##      606/858/933 specifically from summary_df and prints their
##      structure_flag regardless of whether they're OK or still flagged
##      -- so the answer to "are they clean now" is explicit in the
##      console output rather than needing a manual scan of a 200-row
##      table. If any of the three didn't make it into this sample (a
##      facility can have all its meetings excluded upstream, e.g. all
##      summary-tier), the block says so instead of silently omitting it.
## ---------------------------------------------------------------------
##
## REVISION NOTE (Aug 24, 2026, later -- new thread): Skip's direction:
## stop treating Stage 2 (domain match) as a someday-later stage and get
## a real read on how well domain matching works, before investing more
## in Stage 0 fine-tuning or taxonomy cleanup. Two changes:
##   1. SAMPLE_SIZE raised from 200 to 1000 -- this becomes the baseline
##      corpus for measuring domain_hint coverage at real scale (if the
##      post-exclusion corpus has fewer than 1000 usable meetings, the
##      existing pick_sample() logic already just takes everything
##      available, which is fine -- that's effectively a full-corpus run).
##   2. Added a domain_hint distribution printout (below, in the "Overall
##      totals" block) alongside the existing coverage-rate line, so the
##      baseline report shows not just "what % of units got SOME hint"
##      but which domains the keyword dictionary is actually finding --
##      useful context before deciding whether/how to expand
##      DOMAIN_KEYWORDS in step0_extract_structure.R.
##   A companion prototype script, claude/step2_domain_match_poc.R, reads
##   this run's working/stage0_batch_units.csv output and runs a REAL LLM
##   domain classifier (all 8 taxonomy domains, via Ollama) against a
##   ~100-unit sample, to see how much better (or not) a genuine
##   classifier does versus this keyword-hint baseline -- run this script
##   first, then that one.
## ---------------------------------------------------------------------

## ---------------------------------------------------------------------
## REVISION (2026-08-31, Skip's direction): path handling rewritten to
## match the minutes role's actual, confirmed folder structure --
## scripts in E:/HospitalIntelligenceR/roles/minutes/scripts, all
## outputs (including minutes_analytical_master.rds -- there is no
## separate top-level E:/HospitalIntelligenceR/data folder) in
## E:/HospitalIntelligenceR/roles/minutes/outputs. `here::here()` is
## dropped in favour of explicit absolute paths, same reasoning as
## taxonomy_parse_v2.R's Aug 31 revision: it resolves the previously
## open "here::here() path resolution dependencies need confirmation
## before testing" item (MINUTES_STATE.md) rather than leaving it
## unconfirmed, and matches the convention every other minutes-role
## script already uses (plain absolute/relative strings, no here()).
##
## This also fixes, in passing, the source() filename bug tracked
## separately in MINUTES_STATE.md/PROJECT_STATE.md: this line used to
## read `source(here::here("step0_extract_structure.R"))` -- the
## ORIGINAL filename, without the "_REVISED" suffix the actual file on
## disk carries -- which would have hard-failed the moment this script
## was run standalone rather than left as a stale reference sitting
## next to the correct file. Now points at the real filename.
##
## Intermediate/working output, decided Aug 31: `stage0_batch_units.csv`
## (intermediate data for a later stage to read) lives in
## MINUTES_OUTPUTS_WORKING (roles/minutes/outputs/working), kept visibly
## separate from `stage0_batch_summary.csv` (a final, review-ready
## output) which stays directly in MINUTES_OUTPUTS. This was flagged as
## an open judgment call in the prior revision of this script (no
## top-level `working/` folder alongside `outputs/`, since the minutes
## role doesn't use one) -- Skip's direction: keep the working/final
## distinction, but as a subfolder under outputs/ rather than a
## top-level sibling folder.
## ---------------------------------------------------------------------

MINUTES_SCRIPTS <- "E:/HospitalIntelligenceR/roles/minutes/scripts"
MINUTES_OUTPUTS <- "E:/HospitalIntelligenceR/roles/minutes/outputs"
MINUTES_OUTPUTS_WORKING <- file.path(MINUTES_OUTPUTS, "working")

source(file.path(MINUTES_SCRIPTS, "step0_extract_structure_REVISED.R"))

meetings <- readRDS(file.path(MINUTES_OUTPUTS, "minutes_analytical_master.rds"))
cat("Loaded minutes_analytical_master.rds:", nrow(meetings), "rows,",
    ncol(meetings), "columns\n")

## fac normalization: project convention is a 3-character string (e.g.
## "084", not "84"). If `fac` came in as numeric, or as character without
## its leading zero(s), plain as.character()/paste0() would silently drop
## them. Zero-pad anything that's purely numeric; leave anything else
## (a non-numeric facility code, if one ever shows up) untouched rather
## than mangling it.
normalize_fac <- function(x) {
  chr <- trimws(as.character(x))
  is_num <- grepl("^[0-9]+$", chr)
  chr[is_num] <- formatC(as.integer(chr[is_num]), width = 3, flag = "0")
  chr
}
meetings$fac <- normalize_fac(meetings$fac)

## ---------------------------------------------------------------------
## Defensive column-name resolution. Column names have already drifted
## once (doc_date -> meeting_date) since this script was first written,
## so rather than hardcode names again, resolve against a candidate list
## and fail loudly (with the real column list) if a REQUIRED one is
## missing. Optional passthrough columns degrade to NA rather than
## erroring, since they don't block extraction itself.
## ---------------------------------------------------------------------
resolve_col <- function(df, candidates, required = TRUE, label = "") {
  hit <- candidates[candidates %in% names(df)]
  if (length(hit) == 0) {
    if (required) {
      stop("Could not find a column for '", label, "' among candidates: ",
           paste(candidates, collapse = ", "),
           ". Actual columns in minutes_analytical_master.rds: ",
           paste(names(df), collapse = ", "))
    }
    return(NA_character_)
  }
  hit[1]
}

date_col <- resolve_col(meetings, c("meeting_date", "doc_date"), label = "meeting date")
tier_col <- resolve_col(meetings, c("tier"), required = FALSE, label = "tier")
hosp_col <- resolve_col(meetings, c("MOHMasterName", "hospital_name", "facility_name", "hosp_name", "hospital"),
                        required = FALSE, label = "hospital name")
file_col <- resolve_col(meetings, c("filename", "file_name", "source_file", "local_path"),
                        required = FALSE, label = "filename")

cat("Resolved columns -> date:", date_col,
    "| tier:", ifelse(is.na(tier_col), "(not found)", tier_col),
    "| hospital name:", ifelse(is.na(hosp_col), "(not found)", hosp_col),
    "| filename:", ifelse(is.na(file_col), "(not found)", file_col), "\n")
cat("If any of the optional ones say '(not found)' but a matching column\n",
    "really exists under a different name, tell me the real name and I'll\n",
    "adjust the candidate list.\n\n", sep = "")

get_col <- function(df, col) if (is.na(col)) rep(NA, nrow(df)) else df[[col]]

## ---------------------------------------------------------------------
## Exclusions -- tracked by name with a reason, not silently absorbed
## (per the fresh-pilot decision to grow this list as exceptions turn up
## rather than special-case them one at a time).
## ---------------------------------------------------------------------
n_start <- nrow(meetings)

if (!is.na(tier_col)) {
  is_summary <- !is.na(meetings[[tier_col]]) & meetings[[tier_col]] == "summary"
  n_summary <- sum(is_summary)
  meetings <- meetings[!is_summary, , drop = FALSE]
  cat("Excluded", n_summary, "summary-tier meeting(s) (tier == 'summary') --",
      "no real agenda structure, out of scope per the fresh-pilot's assumption #2.\n")
} else {
  cat("No tier column found -- skipping summary-tier exclusion (nothing to exclude on).\n")
}

EXCLUDE_FACS <- list(
  "781" = "Two-column layout AND non-numeric headings -- genuinely outside what Stage 0a's numbered-heading parser can currently handle (harder case than Campbellford's numeric-headed two-column layout)."
)
if ("fac" %in% names(meetings) && length(EXCLUDE_FACS) > 0) {
  fac_chr <- as.character(meetings$fac)
  is_excl_fac <- fac_chr %in% names(EXCLUDE_FACS)
  if (any(is_excl_fac)) {
    for (f in unique(fac_chr[is_excl_fac])) {
      cat("Excluding FAC", f, "--", EXCLUDE_FACS[[f]], "\n")
    }
  }
  meetings <- meetings[!is_excl_fac, , drop = FALSE]
}

has_text <- !is.na(meetings$full_text) & nchar(trimws(meetings$full_text)) > 200
n_no_text <- sum(!has_text)
meetings <- meetings[has_text, , drop = FALSE]
cat("Excluded", n_no_text, "meeting(s) with missing/too-short full_text (<= 200 chars).\n")
cat("Meetings remaining after exclusions:", nrow(meetings), "of", n_start, "\n\n")

## RAISED to 1000 (2026-09-02, Skip's direction) -- resolves the standing
## discrepancy between this line (previously 100) and every revision-note
## comment above claiming 1000 was already the baseline. This is the
## actual full-corpus-ish run those comments describe; pick_sample()
## below already falls back to "take everything available" if the
## post-exclusion corpus has fewer than 1000 usable meetings, so this is
## safe to leave at 1000 even if the real number sampled comes out lower.
SAMPLE_SIZE <- 1000
set.seed(42)  # reproducible -- rerun with a different seed for a second look

## Stratified-ish sample: one meeting per distinct facility first (so a
## few large hospitals with lots of meetings don't crowd out the rest),
## then fill remaining slots randomly from whatever's left. Falls back to
## a plain random sample if `fac` isn't a usable column.
##
## FIX (this session): the exclusion check below used to compare
## rownames(remaining) against rownames(one_per_fac) to avoid re-picking
## an already-sampled row. Tibbles don't preserve original rownames
## across subsetting (they always show 1, 2, 3, ...), so that check
## silently failed and could let a meeting be drawn twice. Replaced with
## an explicit integer row-index column that survives subsetting.
pick_sample <- function(df, n) {
  df$.row_idx <- seq_len(nrow(df))
  if (!"fac" %in% names(df) || length(unique(df$fac)) < 2) {
    out <- df[sample(nrow(df), min(n, nrow(df))), , drop = FALSE]
    out$.row_idx <- NULL
    return(out)
  }
  facs <- unique(df$fac)
  one_per_fac <- do.call(rbind, lapply(facs, function(f) {
    rows <- df[df$fac == f, , drop = FALSE]
    rows[sample(nrow(rows), 1), , drop = FALSE]
  }))
  if (nrow(one_per_fac) >= n) {
    out <- one_per_fac[sample(nrow(one_per_fac), n), , drop = FALSE]
    out$.row_idx <- NULL
    return(out)
  }
  remaining <- df[!(df$.row_idx %in% one_per_fac$.row_idx), , drop = FALSE]
  need <- n - nrow(one_per_fac)
  out <- one_per_fac
  if (nrow(remaining) > 0 && need > 0) {
    extra <- remaining[sample(nrow(remaining), min(need, nrow(remaining))), , drop = FALSE]
    out <- rbind(one_per_fac, extra)
  }
  out$.row_idx <- NULL
  out
}

sample_df <- pick_sample(meetings, SAMPLE_SIZE)
cat("Sampled", nrow(sample_df), "meetings across",
    length(unique(sample_df$fac)), "facilities\n\n")

## ---------------------------------------------------------------------
## structure_flag heuristic (RECONSTRUCTED this session -- the original
## thresholds, if any were tuned beyond a first pass, weren't saved.
##
## REVISED TWICE (Aug 22, same day, later still). First pass used
## item_num as the sole structure signal, which was wrong for a whole
## class of real documents Skip found in the first 200-meeting run --
## RVH (FAC 606) and Windsor Regional (FAC 933) both use a genuinely
## flat, single-level heading convention (every topic is its own
## top-level "N.0 TITLE" or bare-ALL-CAPS "N. TITLE:" heading, with no
## N.N sub-items ever). That's real, clean structure, but item_num stays
## NA for all of it (section-level, not item-level, by the extractor's
## own distinction) -- so the old rule flagged these as
## NO_HEADERS_DETECTED even though they're not.
##
## Second attempt tried counting units by unit_kind instead (looking for
## "section_heading" etc.) -- caught as ALSO wrong before delivery, by
## testing against RVH/Windsor-shaped fixture rows: build_units()
## overwrites unit_kind to "narrative" the moment ANY body text follows
## a heading (see step0_extract_structure.R's build_units(), the
## "first body text under a heading" comment) -- so unit_kind stays
## "section_heading"/"item_heading" ONLY for the rare heading-with-
## no-body-text case. For a normal document almost every unit ends up
## labeled "narrative" regardless of how cleanly it's segmented, so
## counting by unit_kind barely ever found any heading units either.
##
## Working version, take 3: the heading METADATA columns (section_num
## etc.) are reliable even though unit_kind isn't, so NO_HEADERS_DETECTED
## uses those. But the MOSTLY_UNSTRUCTURED half of take 2 (above) was
## ALSO wrong -- caught this time only after delivery, from Skip pasting
## the real full_text for Windsor Regional's Jan 9, 2025 meeting
## (FAC 933) after it kept showing MOSTLY_UNSTRUCTURED post-fix. Ran it
## through the actual extractor: all 11 of its 12 real headings WERE
## found correctly (section_num populated throughout) -- but 2 of those
## 11 sections (the CEO report, 454 words; the financial presentation,
## 170 words) are legitimately long, pushing narrative-flagged word
## share to ~79% and tripping the take-2 rule even though the parser did
## its job completely. The mistake: conflating "is the content narrative-
## heavy" with "did the parser miss headings" -- a document can be
## perfectly well-structured (every heading found, everything cleanly
## segmented) and still contain one or two genuinely long report
## sections. That's exactly what needs_narrative_split already exists to
## flag, at the unit level (and it does, correctly, on both of those
## sections here) -- it isn't itself evidence of a structure problem.
##
## New signal: how SPARSE the heading-derived segmentation is relative
## to the document's size, not how narrative-heavy the resulting content
## is. A document that's really missing headings produces very FEW units
## for a lot of text (everything falls into 1-2 undifferentiated blobs);
## a well-structured document produces many units regardless of whether
## a couple of them are individually long.
##   NO_HEADERS_DETECTED  -- section_num is NA on every single unit --
##                           not one heading was recognized anywhere;
##                           the whole document came through as one
##                           undifferentiated blob.
##   MOSTLY_UNSTRUCTURED  -- 3 or fewer heading-derived units for a
##                           document with substantial content (over 300
##                           words total) -- suggests real headings are
##                           being missed, since 3-or-fewer-sections-for-
##                           300-plus-words is a strong sign the document
##                           has more real structure than the parser
##                           found, not that the content is inherently
##                           unsplittable.
##   OK                   -- otherwise. Windsor Regional's real Jan 9,
##                           2025 meeting (11 units, 787 words) now
##                           correctly reads OK.
## Still a first-pass reconstruction -- keep flagging real counterexamples
## as you find them, the same way all three attempts above came from one
## (the last one only found AFTER delivery -- worth re-checking anything
## already marked OK too, not just the flagged ones, next time you spot-
## check a document against its real text).
## ---------------------------------------------------------------------
classify_structure <- function(out) {
  if (nrow(out) == 0 || all(is.na(out$section_num))) return("NO_HEADERS_DETECTED")
  total_words <- sum(out$word_count)
  if (nrow(out) <= 3 && total_words > 300) return("MOSTLY_UNSTRUCTURED")
  "OK"
}

all_units <- list()
summary_rows <- list()

for (i in seq_len(nrow(sample_df))) {
  row <- sample_df[i, ]
  meeting_date_val <- row[[date_col]]
  meeting_id <- paste0(row$fac, "_", meeting_date_val)
  cat("[", i, "/", nrow(sample_df), "] ", meeting_id, "... ", sep = "")
  
  out <- tryCatch(
    extract_stage0(row$full_text, fac = row$fac, doc_date = meeting_date_val),
    error = function(e) {
      cat("ERROR:", conditionMessage(e), "\n")
      NULL
    }
  )
  
  hosp_val <- get_col(row, hosp_col)
  file_val <- get_col(row, file_col)
  tier_val <- get_col(row, tier_col)
  
  if (is.null(out) || nrow(out) == 0) {
    if (!is.null(out)) cat("zero units\n")
    summary_rows[[i]] <- data.frame(
      meeting_id = meeting_id, fac = row$fac, meeting_date = as.character(meeting_date_val),
      hospital_name = hosp_val, filename = file_val, tier = tier_val,
      n_units = 0, n_motion = 0, n_bundled = 0, n_excluded = 0,
      n_narrative_split = 0, domain_hint_rate = NA_real_,
      structure_flag = "NO_HEADERS_DETECTED",
      status = if (is.null(out)) "ERROR" else "ZERO_UNITS",
      stringsAsFactors = FALSE
    )
    next
  }
  
  cat(nrow(out), "units\n")
  out$meeting_id <- meeting_id
  out$hospital_name <- hosp_val
  out$filename <- file_val
  out$tier <- tier_val
  all_units[[length(all_units) + 1]] <- out
  summary_rows[[i]] <- data.frame(
    meeting_id = meeting_id, fac = row$fac, meeting_date = as.character(meeting_date_val),
    hospital_name = hosp_val, filename = file_val, tier = tier_val,
    n_units = nrow(out),
    n_motion = sum(out$is_motion),
    n_bundled = sum(out$is_bundled),
    n_excluded = sum(out$is_procedural_excluded),
    n_narrative_split = sum(out$needs_narrative_split),
    domain_hint_rate = round(mean(!is.na(out$domain_hint)), 2),
    structure_flag = classify_structure(out),
    status = "OK",
    stringsAsFactors = FALSE
  )
}

summary_df <- do.call(rbind, summary_rows)
combined <- if (length(all_units) > 0) do.call(rbind, all_units) else data.frame()

dir.create(MINUTES_OUTPUTS, showWarnings = FALSE, recursive = TRUE)
dir.create(MINUTES_OUTPUTS_WORKING, showWarnings = FALSE, recursive = TRUE)
write.csv(summary_df, file.path(MINUTES_OUTPUTS, "stage0_batch_summary.csv"), row.names = FALSE, na = "")
if (nrow(combined) > 0) {
  ## Was working/stage0_batch_units.csv under a top-level working/
  ## folder; now roles/minutes/outputs/working/stage0_batch_units.csv --
  ## see the Aug 31 revision note near the top of this script.
  write.csv(combined, file.path(MINUTES_OUTPUTS_WORKING, "stage0_batch_units.csv"), row.names = FALSE, na = "")
}

cat("\n===================== BATCH SUMMARY =====================\n")
print(summary_df, row.names = FALSE)

n_bad <- sum(summary_df$status != "OK")
cat("\n", nrow(summary_df) - n_bad, "of", nrow(summary_df),
    "sampled meetings produced units cleanly.\n", sep = " ")
if (n_bad > 0) {
  cat(n_bad, "meeting(s) produced ZERO units or ERRORed -- worth looking at",
      "directly, since that's a stronger signal than a wrong flag on an",
      "otherwise-working extraction:\n")
  print(summary_df[summary_df$status != "OK", c("meeting_id", "status")], row.names = FALSE)
}

n_unstructured <- sum(summary_df$structure_flag != "OK")
if (n_unstructured > 0) {
  cat("\n", n_unstructured, " meeting(s) flagged with structure issues:\n", sep = "")
  print(summary_df[summary_df$structure_flag != "OK", c("meeting_id", "structure_flag")], row.names = FALSE)
}

if (nrow(combined) > 0) {
  cat("\nOverall totals across", nrow(summary_df) - n_bad, "meetings:\n")
  cat("  Units:", nrow(combined), "\n")
  cat("  unit_kind distribution:\n")
  print(table(combined$unit_kind))
  cat("  is_motion:", sum(combined$is_motion), " | is_bundled:", sum(combined$is_bundled),
      " | is_procedural_excluded:", sum(combined$is_procedural_excluded), "\n")
  cat("  needs_narrative_split:", sum(combined$needs_narrative_split),
      sprintf(" (%.0f%% of units)\n", 100 * mean(combined$needs_narrative_split)))
  cat("  domain_hint coverage:",
      sprintf("%.0f%% of units got a hint\n", 100 * mean(!is.na(combined$domain_hint))))
  
  ## ADDED (Aug 24, 2026, later -- domain-match baseline): coverage alone
  ## doesn't say much about USEFULNESS -- also show which domains the
  ## keyword dictionary is actually finding, and how often, as a first
  ## look at the baseline this run is meant to establish. A unit's
  ## domain_hint can list more than one domain (semicolon-joined), so
  ## split those out before tabulating rather than counting the combined
  ## string as its own category.
  hint_vals <- combined$domain_hint[!is.na(combined$domain_hint)]
  if (length(hint_vals) > 0) {
    cat("  domain_hint distribution (a unit can hit more than one domain,",
        "so this can sum to more than the coverage count above):\n")
    print(sort(table(unlist(strsplit(hint_vals, "; ", fixed = TRUE))), decreasing = TRUE))
  }
}

cat("\nSaved:", file.path(MINUTES_OUTPUTS, "stage0_batch_summary.csv"),
    if (nrow(combined) > 0) paste0("\nand ", file.path(MINUTES_OUTPUTS_WORKING, "stage0_batch_units.csv")) else "", "\n")

## ---------------------------------------------------------------------
## WATCHLIST (added Aug 23, 2026): the three facilities that clustered
## hardest in the original 200-meeting run -- FAC 858 (6/31 flags, all
## NO_HEADERS_DETECTED), FAC 606 / RVH (5/31 flags, all
## NO_HEADERS_DETECTED), FAC 933 / Windsor Regional (4/31 flags, all
## MOSTLY_UNSTRUCTURED, later confirmed a false positive and fixed).
## Printed explicitly so "are they clean under take 3?" doesn't require
## scanning a (now much longer, at SAMPLE_SIZE=1000) table by eye.
## ---------------------------------------------------------------------
cat("\n===================== WATCHLIST (606 / 858 / 933) =====================\n")
WATCH_FACS <- c("606", "858", "933")
watch_rows <- summary_df[summary_df$fac %in% WATCH_FACS, ]
for (f in WATCH_FACS) {
  rows_f <- watch_rows[watch_rows$fac == f, ]
  if (nrow(rows_f) == 0) {
    cat("FAC", f, "-- not present in this sample (all its meetings may have been",
        "excluded upstream, e.g. summary-tier, or simply not drawn -- check",
        "meetings$fac directly if this is unexpected at this SAMPLE_SIZE).\n")
    next
  }
  n_flagged <- sum(rows_f$structure_flag != "OK")
  cat("FAC", f, "--", nrow(rows_f), "meeting(s) sampled,", n_flagged, "still flagged.\n")
  print(rows_f[, c("meeting_id", "hospital_name", "n_units", "structure_flag", "status")],
        row.names = FALSE)
}
cat("=========================================================================\n")