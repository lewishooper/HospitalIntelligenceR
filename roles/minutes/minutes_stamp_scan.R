# minutes_stamp_scan.R
# roles/minutes/scripts/minutes_stamp_scan.R
#
# PURPOSE: Does the FAC 888 stamp pattern appear at any other hospital?
#
#   "Generated on: 2021-10-27 09:59:25 CONFIRMED MINUTES OPEN BOARD OF DIRECTORS
#    MEETING At the Open Board of Directors Meeting on Oct 26, 2021 these minutes
#    were confirmed as presented. Name: Temiskaming Hospital
#    Date: Tuesday, September 28, 2021 Time:"
#
# Read-only. Flags documents, keeps enough demographics to group them and to
# find the file, and saves the flagged rows. Nothing is fixed here.
#
# Run from the project root (E:/HospitalIntelligenceR).

rm(list = ls())

library(dplyr)
library(stringr)

LEGACY_FILE  <- "roles/minutes/outputs/minutes_legacy_staged.rds"
CURRENT_FILE <- "roles/minutes/outputs/minutes_merged_corpus.rds"
OUTPUT_FILE  <- "roles/minutes/outputs/stamp_scan.rds"

WINDOW <- 600L   # the extractor's escalation cap

# Three independent signals, kept separate so we can see WHICH part of the
# pattern a hospital has. A print stamp alone is a different problem from a
# confirmation sentence alone; only 888 is expected to carry both.
PAT_STAMP   <- "generated\\s+on|printed\\s+on|created\\s+on|produced\\s+on|report\\s+date|run\\s+date"
PAT_CONFIRM <- "these\\s+minutes\\s+were\\s+(confirmed|approved|adopted)|(confirmed|approved|adopted)\\s+as\\s+(presented|circulated)"
PAT_DATELBL <- "date\\s*:\\s*(mon|tues|wednes|thurs|fri|satur|sun)day"

opening <- function(x, n) str_trim(str_replace_all(substr(x, 1, n), "\\s+", " "))

scan <- function(df, id, fname, label) {
  op <- opening(df$full_text, WINDOW)
  tibble(
    corpus        = label,
    fac           = as.character(df$fac),
    hospital_name = df$hospital_name,
    doc_id        = as.character(id),
    filename      = fname,
    has_stamp     = str_detect(op, regex(PAT_STAMP,   ignore_case = TRUE)),
    has_confirm   = str_detect(op, regex(PAT_CONFIRM, ignore_case = TRUE)),
    has_date_lbl  = str_detect(op, regex(PAT_DATELBL, ignore_case = TRUE)),
    opening_300   = opening(df$full_text, 300L)
  ) |>
    mutate(is_888_pattern = has_stamp & has_confirm)   # the full 888 signature
}

legacy  <- readRDS(LEGACY_FILE)
current <- readRDS(CURRENT_FILE)

res <- bind_rows(
  scan(legacy,  legacy$legacy_id, legacy$legacy_filename, "legacy"),
  scan(current, str_c(current$fac, "::", current$filename), current$filename, "current")
)

# ── RESULTS ────────────────────────────────────────────────────────────────

cat(sprintf("\nScanned %s documents (%s legacy, %s current)\n\n",
            nrow(res), nrow(legacy), nrow(current)))

cat("── Full 888 signature (stamp AND confirmation) ──\n\n")
sig <- res |>
  filter(is_888_pattern) |>
  count(corpus, fac, hospital_name, name = "n_docs") |>
  arrange(desc(n_docs))
if (nrow(sig) == 0) cat("  none\n") else print(as.data.frame(sig), row.names = FALSE)

cat("\n\n── Any signal, by hospital (shows partial matches too) ──\n\n")
any_hit <- res |>
  filter(has_stamp | has_confirm) |>
  group_by(corpus, fac, hospital_name) |>
  summarise(n_docs = n(), stamp = sum(has_stamp), confirm = sum(has_confirm),
            both = sum(is_888_pattern), .groups = "drop") |>
  arrange(desc(both), desc(n_docs))
if (nrow(any_hit) == 0) cat("  none\n") else print(as.data.frame(any_hit), row.names = FALSE)

flagged <- res |> filter(has_stamp | has_confirm)
saveRDS(flagged, OUTPUT_FILE)

cat(sprintf("\n\n%d flagged rows saved: %s\n", nrow(flagged), OUTPUT_FILE))
cat('Inspect with:  flagged |> filter(fac == "888") |> pull(opening_300) |> cat(sep = "\\n\\n")\n\n')