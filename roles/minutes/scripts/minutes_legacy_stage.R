# minutes_legacy_stage.R  (v2)
# Load the legacy (Hooper-era) board minutes dataframe, clean it, correct known
# FAC errors, and stage it as minutes_legacy_staged.rds in a RICH schema.
#
# ─────────────────────────────────────────────────────────────────────────────
# NEW IN v2 — FAC CORRECTION MAP
#
#   FAC 995 in the legacy data is a DATA ERROR. Those 17 documents belong to
#   FAC 981 (Chatham-Kent Health Alliance), which is already in the registry.
#   995 is not a real facility code and must NOT be added to the registry.
#
#   The correction lives HERE, in staging, as an explicit documented map — not as
#   a patch applied to the staged .rds afterward. Staging stays the single
#   reproducible source of truth; corrections do not accumulate downstream where
#   a re-run would silently lose them.
#
#   ⚠ THIS CREATES A DUPLICATE RISK. FAC 981 already carries 25 legacy documents.
#   Folding 995's 17 into 981 means the SAME HOSPITAL's minutes arrived under two
#   different codes — structurally identical to the FAC 644 / 967 Cornwall case.
#   Those 42 documents may contain duplicates OF EACH OTHER. A collision check
#   runs below. This is exactly the cross-FAC catalogue duplicate that a
#   fac+filename check can NEVER see.
#
#   (FAC 600, Atikokan General, is a different matter — a real facility missing
#   from the registry. Added by patch_registry_add_600.R. Run that FIRST.)
# ─────────────────────────────────────────────────────────────────────────────
#
# STAGING IS DELIBERATELY NOT COMMON_COLS. We keep legacy-only columns
# (legacy_date, filename_date, special_meeting) precisely because they are the
# ground truth used to validate the date extractor. Narrowing to the corpus schema
# happens at CONSOLIDATION — downstream of both date extraction and dedup.
#
# This script does NOT touch minutes_merged_corpus.rds.
#
# KEY DECISIONS
#  - The source tibble is GROUPED (2,283 groups over 1,739 rows — a stale
#    group_by() never ungrouped). ungroup() is the first operation, or every
#    downstream mutate/summarise misbehaves silently.
#  - FAC is numeric in the source. Project rule is character ALWAYS. Numeric
#    storage means any leading-zero FAC has already lost its zero, so we coerce
#    AND validate against the registry. Unmatched FACs are reported loudly.
#  - The legacy `Hospital` field is a colloquial label, NOT authoritative
#    ("Aliston" vs registry "Alliston Stevenson Memorial Hospital"). Names are
#    fluid; FAC is trustworthy. hospital_name is RE-DERIVED from the registry.
#    Names never key, never join, never dedup.
#  - legacy_date (source DATE) was derived from the opening string by an earlier
#    script. PROVISIONAL. The FAC 661 investigation has since shown that method
#    was WRONG for at least some hospitals — extracted_date from
#    core/date_extract.R supersedes it. legacy_date is retained for AUDIT ONLY.
#  - filename_date is KNOWN SUSPECT (date filed vs date approved varies by
#    hospital). Third reference point, never truth.
#
# TEXT NORMALIZATION — DELIBERATELY LIGHT. Legacy text is PDF text-layer; the
# current corpus is Tesseract OCR. They will never be byte-identical, so we do not
# force legacy into the current format. Strip the leaked CSV cell-quote wrapper,
# un-escape doubled quotes, standardize line endings, STOP. No aggressive
# whitespace squishing, no fabricated page-break markers.
# Normalize lightly; extract tolerantly.
#
# Run from: E:/HospitalIntelligenceR (project root)
# PREREQUISITE: run patch_registry_add_600.R first, or FAC 600 will not resolve.

rm(list = ls())

library(dplyr)
library(stringr)
library(purrr)

source("core/logger.R")
source("core/registry.R")
init_logger(role = "minutes")

# --- CONFIG ---------------------------------------------------------------
LEGACY_SOURCE  <- "E:/Governancefiles/MeasuringCorporateBoards/Data/WorkingData/DBfiles.rds"
LEGACY_OBJNAME <- "ReviewDBFiles"   # only used for .RData/.rda sources

OUTPUT_FILE    <- "roles/minutes/outputs/minutes_legacy_staged.rds"
UNMATCHED_CSV  <- "roles/minutes/outputs/legacy_unmatched_fac.csv"
DUPRISK_CSV    <- "roles/minutes/outputs/legacy_995_981_duplicate_risk.csv"

# ── FAC CORRECTION MAP ────────────────────────────────────────────────────
# Known errors in the legacy FAC coding. Applied BEFORE the registry join.
# Format: c("wrong_fac" = "correct_fac")
LEGACY_FAC_CORRECTIONS <- c(
  "995" = "981"   # Chatham-Kent Health Alliance. 995 is not a real FAC code.
)

# --- LOAD -----------------------------------------------------------------
load_legacy <- function(path, objname) {
  if (!file.exists(path)) {
    stop(sprintf("Legacy source not found: %s — set LEGACY_SOURCE correctly.", path))
  }
  ext <- tolower(tools::file_ext(path))
  if (ext == "rds") return(readRDS(path))
  if (ext %in% c("rdata", "rda")) {
    e <- new.env(); load(path, envir = e)
    if (!objname %in% ls(e)) {
      stop(sprintf("Object '%s' not in %s. Present: %s", objname, path,
                   paste(ls(e), collapse = ", ")))
    }
    return(get(objname, envir = e))
  }
  stop(sprintf("Unsupported extension: .%s", ext))
}

legacy_raw <- load_legacy(LEGACY_SOURCE, LEGACY_OBJNAME)
log_info(sprintf("Legacy source loaded: %d rows, %d columns",
                 nrow(legacy_raw), ncol(legacy_raw)))

if (dplyr::is_grouped_df(legacy_raw)) {
  log_warning(sprintf("Legacy source is GROUPED (%d groups) — ungrouping.",
                      n_groups(legacy_raw)))
}
legacy_raw <- ungroup(legacy_raw)

# --- TEXT NORMALIZATION (LIGHT) -------------------------------------------
normalize_legacy_text <- function(x) {
  x <- as.character(x)
  x <- str_replace_all(x, "\r\n|\r", "\n")
  x <- str_replace(x, '^\\s*"', "")
  x <- str_replace(x, '"\\s*$', "")
  x <- str_replace_all(x, '""', '"')
  str_trim(x, side = "both")
}

# --- REGISTRY LOOKUP ------------------------------------------------------
reg <- load_registry()
reg_lookup <- tibble(
  fac           = map_chr(reg, function(h) as.character(h$FAC)),
  registry_name = map_chr(reg, function(h) as.character(h$name %||% NA_character_)),
  registry_type = map_chr(reg, function(h) as.character(h$hospital_type %||% NA_character_))
)
log_info(sprintf("Registry loaded: %d hospitals", nrow(reg_lookup)))

# --- MAP TO STAGED SCHEMA -------------------------------------------------
legacy_staged <- legacy_raw |>
  transmute(
    legacy_id             = as.integer(ID),
    fac_original          = as.character(FAC),      # PRE-correction, for audit
    legacy_hospital_label = as.character(Hospital), # audit only, NOT authoritative
    legacy_filename       = as.character(FileName),
    legacy_date           = as.Date(DATE),          # provisional, superseded
    special_meeting       = as.logical(SpecialMeet),
    raw_text              = as.character(RawText),
    full_text             = normalize_legacy_text(RawText)
  ) |>
  # Apply the FAC correction map. fac_original is retained so the correction is
  # always traceable and never silent.
  mutate(
    fac = if_else(fac_original %in% names(LEGACY_FAC_CORRECTIONS),
                  unname(LEGACY_FAC_CORRECTIONS[fac_original]),
                  fac_original),
    fac_corrected = fac != fac_original
  ) |>
  mutate(
    filename_date_str = str_extract(legacy_filename, "\\d{4}-\\d{2}-\\d{2}"),
    filename_date     = suppressWarnings(as.Date(filename_date_str)),
    extracted_date    = as.Date(NA)   # filled by core/date_extract.R
  ) |>
  select(-filename_date_str) |>
  left_join(reg_lookup, by = "fac") |>
  mutate(
    hospital_name = registry_name,
    hospital_type = registry_type,
    tier          = "legacy",
    corpus_source = "legacy"
  ) |>
  select(-registry_name, -registry_type) |>
  select(legacy_id, fac, fac_original, fac_corrected, hospital_name, hospital_type,
         legacy_hospital_label, legacy_filename, legacy_date, filename_date,
         extracted_date, special_meeting, full_text, raw_text, tier, corpus_source)

# --- VALIDATION -----------------------------------------------------------
cat("\n══════ LEGACY STAGING — VALIDATION ══════\n")

# 0. FAC corrections applied
n_corr <- sum(legacy_staged$fac_corrected)
cat(sprintf("\nFAC corrections applied: %d documents\n", n_corr))
if (n_corr > 0) {
  print(as.data.frame(
    legacy_staged |> filter(fac_corrected) |>
      count(fac_original, fac, hospital_name, name = "n_docs")
  ))
  log_info(sprintf("FAC correction map applied to %d documents", n_corr))
}

# 1. FAC registry match
unmatched <- legacy_staged |> filter(is.na(hospital_name))
if (nrow(unmatched) > 0) {
  log_warning(sprintf("%d legacy rows have a FAC not in the registry — see %s",
                      nrow(unmatched), UNMATCHED_CSV))
  us <- unmatched |> count(fac, legacy_hospital_label, name = "n_docs") |> arrange(desc(n_docs))
  cat("\nUNMATCHED FACs — REQUIRES REVIEW:\n")
  print(as.data.frame(us))
  write.csv(us, UNMATCHED_CSV, row.names = FALSE)
} else {
  log_info("All legacy FACs matched the registry.")
  cat("\nFAC match: all legacy FACs resolved against the registry. OK.\n")
  cat("(Expected now that FAC 600 is registered and 995 -> 981 is corrected.)\n")
}

# 2. THE 995 -> 981 DUPLICATE CHECK — the cross-FAC catalogue duplicate case.
#    Same hospital, two codes: FAC 644/967 all over again. A fac+filename check
#    would never see this; only a date collision will.
if (n_corr > 0) {
  cat("\n══════ 995 -> 981 DUPLICATE RISK ══════\n")
  merged_fac <- unique(unname(LEGACY_FAC_CORRECTIONS))
  block <- legacy_staged |> filter(fac %in% merged_fac)
  
  cat(sprintf("FAC %s now holds %d documents (%d original + %d corrected from 995).\n",
              merged_fac, nrow(block),
              sum(!block$fac_corrected), sum(block$fac_corrected)))
  
  collide <- block |>
    filter(!is.na(legacy_date)) |>
    count(legacy_date, name = "n_docs") |>
    filter(n_docs > 1)
  
  if (nrow(collide) > 0) {
    cat(sprintf("\n⚠ %d DATE COLLISIONS inside FAC %s — the same meeting date appears\n",
                nrow(collide), merged_fac))
    cat("more than once. These are candidate duplicates and need resolution.\n")
    dup_detail <- block |>
      semi_join(collide, by = "legacy_date") |>
      select(legacy_id, fac_original, legacy_date, filename_date, legacy_filename) |>
      arrange(legacy_date, fac_original)
    print(as.data.frame(dup_detail))
    write.csv(dup_detail, DUPRISK_CSV, row.names = FALSE)
    log_warning(sprintf("%d date collisions in FAC %s written to %s",
                        nrow(collide), merged_fac, DUPRISK_CSV))
    cat(sprintf("\nWritten to: %s\n", DUPRISK_CSV))
    cat("NOTE: legacy_date is the OLD (unreliable) date. RE-CHECK after the date\n")
    cat("extractor runs — extracted_date is the trustworthy key.\n")
  } else {
    cat(sprintf("\nNo date collisions inside FAC %s. The 995 documents appear to cover\n", merged_fac))
    cat("DIFFERENT meetings than the 981 documents — additive, not duplicate.\n")
    cat("(Still provisional: legacy_date is unreliable. Re-check post-extraction.)\n")
  }
}

# 3. Leading-zero check
short_fac <- legacy_staged |> filter(nchar(fac) < 3) |>
  count(fac, legacy_hospital_label, name = "n_docs")
if (nrow(short_fac) > 0) {
  log_warning(sprintf("%d FAC(s) shorter than 3 chars — possible lost leading zero.",
                      nrow(short_fac)))
  cat("\nSHORT FACs (possible lost leading zero) — REQUIRES REVIEW:\n")
  print(as.data.frame(short_fac))
} else {
  cat("\nFAC width: no suspiciously short FACs. OK.\n")
}

# 4. Date coverage
cat("\nDATE COVERAGE:\n")
cat(sprintf("  legacy_date   present: %d / %d\n",
            sum(!is.na(legacy_staged$legacy_date)), nrow(legacy_staged)))
cat(sprintf("  filename_date present: %d / %d\n",
            sum(!is.na(legacy_staged$filename_date)), nrow(legacy_staged)))

# 5. Text health
cat("\nTEXT HEALTH:\n")
cat(sprintf("  full_text empty/NA: %d\n",
            sum(is.na(legacy_staged$full_text) | nchar(legacy_staged$full_text) == 0)))
cat(sprintf("  full_text median chars: %s\n",
            format(median(nchar(legacy_staged$full_text), na.rm = TRUE), big.mark = ",")))
cat(sprintf("  still starting with a quote char: %d (should be 0)\n",
            sum(str_detect(legacy_staged$full_text, '^"'), na.rm = TRUE)))

# --- SAVE -----------------------------------------------------------------
saveRDS(legacy_staged, OUTPUT_FILE)
log_info(sprintf("Legacy staged corpus written: %d documents to %s",
                 nrow(legacy_staged), OUTPUT_FILE))

cat("\n══════ LEGACY STAGED — SUMMARY ══════\n")
cat(sprintf("Total legacy documents: %d\n", nrow(legacy_staged)))
cat(sprintf("Distinct FACs: %d (was 37; expect 36 after the 995 -> 981 merge)\n",
            n_distinct(legacy_staged$fac)))
cat(sprintf("Date range (legacy_date): %s to %s\n",
            min(legacy_staged$legacy_date, na.rm = TRUE),
            max(legacy_staged$legacy_date, na.rm = TRUE)))
cat("\nDocuments per hospital:\n")
print(as.data.frame(
  legacy_staged |> count(fac, hospital_name, name = "n_docs") |> arrange(desc(n_docs))
))
cat("\nNOTE: NOT deduplicated, NOT date-validated.\n")
cat("Next: minutes_date_validate_legacy.R (with core/date_extract.R v3).\n")