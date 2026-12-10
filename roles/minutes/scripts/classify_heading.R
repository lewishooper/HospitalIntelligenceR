# classify_heading.R
#
# Classifies a board-minutes heading into a rollup category using
# heading_rollup_lookup.csv (columns: category, keyword).
#
# Matching is exact (after trimming whitespace and normalizing case/
# punctuation), not substring/fuzzy, since headings in the source list
# are short standalone labels rather than sentences.

library(dplyr)
library(stringr)
library(readr)
#setwd("E:/HospitalIntelligenceR/roles/minutes/scripts")
# ---- Load lookup table -----------------------------------------------
load_rollup_lookup <- function(path = "heading_rollup_lookup.csv") {
  lookup <- read_csv(path, col_types = cols(.default = col_character()))
  stopifnot(all(c("category", "keyword") %in% names(lookup)))
  lookup
}

# ---- Normalize text for matching --------------------------------------
# Lowercases, trims, collapses whitespace, and strips punctuation that
# varies across sources (e.g. "CEO's" vs "CEOs", "Business/Committee
# Reports" vs "Business Committee Reports").
.normalize_text <- function(x) {
  x <- tolower(x)
  x <- str_replace_all(x, "[\u2018\u2019']", "")   # apostrophes
  x <- str_replace_all(x, "[\u2013\u2014-]", " ")  # dashes -> space
  x <- str_replace_all(x, "[^a-z0-9 ]", " ")       # other punctuation -> space
  x <- str_squish(x)
  x
}

# ---- Classify a single heading -----------------------------------------
# Returns the matching category, or NA_character_ if no match is found.
classify_heading <- function(heading, lookup) {
  if (is.na(heading) || str_squish(heading) == "") return(NA_character_)

  target <- .normalize_text(heading)

  norm_keywords <- .normalize_text(lookup$keyword)
  hit <- lookup$category[norm_keywords == target]

  if (length(hit) == 0) return(NA_character_)
  hit[1]
}

# ---- Vectorized wrapper for use in dplyr pipelines ----------------------
classify_headings <- function(headings, lookup) {
  vapply(headings, classify_heading, character(1), lookup = lookup)
}

# ---- Example usage -------------------------------------------------------
# lookup <- load_rollup_lookup("E:/HospitalIntelligenceR/registry/heading_rollup_lookup.csv")
#
# minutes_df <- minutes_df %>%
#   mutate(heading_category = classify_headings(heading, lookup))
#
# classify_heading("CONSENT AGENDA", lookup)          # "Consent Agenda"
# classify_heading("Chair's Remarks", lookup)          # "Board Leadership & Governance"
# classify_heading("Some Unmapped Heading", lookup)    # NA
