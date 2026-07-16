# ==============================================================================
# minutes_dedup_preflight_981.R
# ------------------------------------------------------------------------------
# DEDUP PREFLIGHT — FAC 981 (Chatham-Kent Health Alliance), the known case.
#
# Why this runs before the full dedup:
#   981 is the cross-FAC catalogue-duplicate case. 42 legacy documents:
#   25 originally coded 981 + 17 folded from the miscoded 995. The prior check
#   (minutes_legacy_stage.R) blocked on legacy_date — now known unreliable — and
#   provisionally called it "additive, not duplicate." This re-tests that on the
#   trustworthy meeting_date, and uses the result to CALIBRATE the fuzzy-similarity
#   threshold the full dedup will inherit.
#
# It answers three questions, in order:
#   1. Do any of the 17 ex-995 docs share a meeting_date with any of the 25?
#      (block on fac + meeting_date — the real dedup's blocking key)
#   2. For colliding pairs, are they the SAME meeting (duplicate) or a
#      same-day special+regular pair (not duplicate)? (fuzzy confirmation)
#   3. Does the opening-600 region even DISCRIMINATE? Formulaic minute openings
#      (shared letterhead + roster) may score high across DIFFERENT meetings.
#      Compared against a control of known-different-date pairs to expose the gap.
#
# READ-ONLY. Touches no corpus file. Writes one review CSV.
#
# CAVEAT — SAME-SOURCE ONLY. 981 is legacy-only: every pair here is PDF
# text-layer vs PDF text-layer. This calibrates the CLEAN regime. The full
# dedup's hard case is legacy-PDF vs Tesseract-OCR, where similarity is dented.
# The threshold locked here is the same-source reference; a second calibration
# point on a known legacy<->current overlap is needed before trusting the full
# run on cross-corpus pairs. Flagged again at the end.
# ==============================================================================

# ---- SECTION 0 — SETUP -------------------------------------------------------

rm(list = ls())

library(dplyr)
library(stringr)
library(stringdist)   # install.packages("stringdist") if missing

source("core/logger.R")
init_logger(role = "minutes")

PROJECT_ROOT <- "E:/HospitalIntelligenceR"
LEGACY_PATH  <- file.path(PROJECT_ROOT, "roles/minutes/outputs/minutes_legacy_final.rds")
OUT_CSV      <- file.path(PROJECT_ROOT, "roles/minutes/outputs/dedup_preflight_981.csv")

TARGET_FAC   <- "981"
OPENING_N    <- 600            # must match the real dedup opening region
SET_SEED     <- 42            # control-pair sampling reproducibility

stopifnot(file.exists(LEGACY_PATH))
legacy <- readRDS(LEGACY_PATH)

required <- c("fac", "meeting_date", "dedup_eligible", "full_text",
              "fac_original", "fac_corrected", "legacy_id", "legacy_filename")
missing  <- setdiff(required, names(legacy))
if (length(missing) > 0) {
  stop(sprintf("Legacy corpus missing columns: %s", paste(missing, collapse = ", ")))
}
if (!is.character(legacy$fac)) stop("legacy$fac is not character.")


# ---- SECTION 1 — ISOLATE FAC 981, REPORT PROVENANCE --------------------------

blk <- legacy |> filter(fac == TARGET_FAC)

n_total     <- nrow(blk)
n_original  <- sum(!blk$fac_corrected)          # coded 981 in the source
n_from995   <- sum(blk$fac_corrected)           # folded from 995
n_eligible  <- sum(blk$dedup_eligible)
n_nodate    <- sum(is.na(blk$meeting_date))

cat("\n══════ FAC 981 — PROVENANCE ══════\n")
cat(sprintf("Total documents        : %d\n", n_total))
cat(sprintf("  originally coded 981  : %d\n", n_original))
cat(sprintf("  folded from 995       : %d\n", n_from995))
cat(sprintf("dedup_eligible          : %d\n", n_eligible))
cat(sprintf("no meeting_date (excl.) : %d\n", n_nodate))

if (n_total == 0) stop("FAC 981 is EMPTY in the legacy corpus — staging remap did not run.")
if (n_eligible < n_total) {
  log_warning(sprintf("%d of %d FAC 981 docs are not dedup-eligible; excluded from blocking.",
                      n_total - n_eligible, n_total))
}

# provenance label for readouts
blk <- blk |>
  mutate(prov = if_else(fac_corrected, "ex995", "orig981"),
         opening_norm = str_trim(str_replace_all(substr(full_text, 1, OPENING_N), "\\s+", " ")))

work <- blk |> filter(dedup_eligible)   # only dated docs block


# ---- SECTION 2 — BLOCK ON meeting_date --------------------------------------

date_counts <- work |> count(meeting_date, name = "n_docs") |> arrange(desc(n_docs))
collide     <- date_counts |> filter(n_docs > 1)

cat("\n══════ meeting_date BLOCKING ══════\n")
cat(sprintf("Distinct meeting dates  : %d\n", nrow(date_counts)))
cat(sprintf("Colliding dates (n>1)   : %d\n", nrow(collide)))

# cross-provenance collisions: the actual 995/981 duplicate question
cross_prov_dates <- work |>
  group_by(meeting_date) |>
  summarise(n = n(), n_orig = sum(prov == "orig981"), n_995 = sum(prov == "ex995"),
            .groups = "drop") |>
  filter(n_orig > 0 & n_995 > 0)

cat(sprintf("Dates where an ex-995 doc meets an original-981 doc: %d\n",
            nrow(cross_prov_dates)))

if (nrow(collide) == 0) {
  cat("\nNo meeting_date collisions inside FAC 981. On the trustworthy date, the\n")
  cat("17 ex-995 documents cover DIFFERENT meetings than the 25 — ADDITIVE.\n")
  cat("(The legacy_date-based check reached the same verdict; now confirmed on\n")
  cat(" the reliable key.)\n")
} else {
  print(as.data.frame(collide))
}


# ---- SECTION 3 — SIMILARITY: COLLIDING PAIRS vs CONTROL ----------------------
# The calibration payload. We need the SEPARATION between:
#   (a) same-date pairs  — candidate duplicates, should score HIGH if truly dup
#   (b) different-date pairs (control) — distinct meetings, the false-merge risk
# computed on BOTH regions (opening-600 and full text) with TWO metrics each.

sim_cos <- function(a, b) stringdist::stringsim(a, b, method = "cosine",  q = 3)
sim_jac <- function(a, b) stringdist::stringsim(a, b, method = "jaccard", q = 2)

pair_row <- function(i, j, same_date) {
  a <- work[i, ]; b <- work[j, ]
  tibble(
    id_a         = a$legacy_id,      id_b        = b$legacy_id,
    prov_a       = a$prov,           prov_b      = b$prov,
    cross_prov   = a$prov != b$prov,
    same_date    = same_date,
    date_a       = a$meeting_date,   date_b      = b$meeting_date,
    open_cos     = sim_cos(a$opening_norm, b$opening_norm),
    open_jac     = sim_jac(a$opening_norm, b$opening_norm),
    full_cos     = sim_cos(a$full_text,    b$full_text),
    full_jac     = sim_jac(a$full_text,    b$full_text),
    nchar_a      = nchar(a$full_text), nchar_b   = nchar(b$full_text),
    head_a       = substr(a$opening_norm, 1, 70),
    head_b       = substr(b$opening_norm, 1, 70),
    file_a       = a$legacy_filename, file_b     = b$legacy_filename
  )
}

# (a) all within-block (same meeting_date) pairs
same_pairs <- list()
for (d in collide$meeting_date) {
  idx <- which(work$meeting_date == d)
  if (length(idx) >= 2) {
    cmb <- combn(idx, 2)
    same_pairs <- c(same_pairs,
                    lapply(seq_len(ncol(cmb)),
                           function(k) pair_row(cmb[1, k], cmb[2, k], TRUE)))
  }
}
same_df <- if (length(same_pairs) > 0) bind_rows(same_pairs) else tibble()

# (b) control: a sample of different-date pairs (the discrimination test)
set.seed(SET_SEED)
all_idx  <- seq_len(nrow(work))
ctrl_n   <- min(40, choose(nrow(work), 2))
ctrl_pairs <- list()
tries <- 0
while (length(ctrl_pairs) < ctrl_n && tries < 5000) {
  tries <- tries + 1
  ij <- sample(all_idx, 2)
  if (work$meeting_date[ij[1]] != work$meeting_date[ij[2]]) {
    ctrl_pairs <- c(ctrl_pairs, list(pair_row(ij[1], ij[2], FALSE)))
  }
}
ctrl_df <- if (length(ctrl_pairs) > 0) bind_rows(ctrl_pairs) else tibble()

pairs <- bind_rows(same_df, ctrl_df)


# ---- SECTION 4 — SEPARATION REPORT (HOW TO PICK THE THRESHOLD) ----------------

summarise_group <- function(df, label) {
  if (nrow(df) == 0) { cat(sprintf("%-18s: (none)\n", label)); return(invisible()) }
  cat(sprintf("%-18s  n=%2d | open_cos %.2f/%.2f/%.2f | full_cos %.2f/%.2f/%.2f\n",
              label, nrow(df),
              min(df$open_cos), median(df$open_cos), max(df$open_cos),
              min(df$full_cos), median(df$full_cos), max(df$full_cos)))
}

cat("\n══════ SEPARATION (min / median / max) ══════\n")
cat("If same-date sits HIGH and control sits LOW on a metric, that metric\n")
cat("discriminates and the gap between them is where the threshold goes.\n")
cat("If both sit high on open_cos, the opening region does NOT discriminate —\n")
cat("switch the real dedup to full_text.\n\n")
summarise_group(same_df, "same-date")
summarise_group(ctrl_df, "control (diff-date)")

cat("\n══════ COLLIDING PAIRS — full detail ══════\n")
if (nrow(same_df) > 0) {
  print(as.data.frame(
    same_df |> arrange(desc(full_cos)) |>
      select(date_a, id_a, id_b, prov_a, prov_b, cross_prov,
             open_cos, open_jac, full_cos, full_jac, head_a, head_b)
  ))
} else {
  cat("No same-date pairs to score — additive verdict stands.\n")
}


# ---- SECTION 5 — WRITE REVIEW CSV & THRESHOLD GUIDANCE ------------------------

if (nrow(pairs) > 0) {
  write.csv(pairs |> arrange(desc(same_date), desc(full_cos)),
            OUT_CSV, row.names = FALSE)
  log_info(sprintf("Preflight pairs written: %s (%d rows)", OUT_CSV, nrow(pairs)))
  cat(sprintf("\nReview CSV: %s\n", OUT_CSV))
}

cat("\n══════ NEXT ══════\n")
cat("Eyeball the colliding pairs above:\n")
cat("  - cross_prov = TRUE + very high full_cos  -> genuine 995/981 duplicate.\n")
cat("  - high full_cos, DIFFERENT motions/body    -> same-day special+regular, NOT dup.\n")
cat("  - control pairs should sit clearly BELOW the same-date duplicates.\n")
cat("Pick the metric with the widest gap, set the threshold IN the gap, tell me\n")
cat("the value, and the full dedup inherits it.\n")
cat("REMINDER: this calibrates the SAME-SOURCE (legacy/legacy) regime only. The\n")
cat("legacy<->current OCR pair needs a second calibration point before the full run.\n")
