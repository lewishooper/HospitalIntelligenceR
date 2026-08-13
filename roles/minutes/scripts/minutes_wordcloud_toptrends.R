# minutes_wordcloud_toptrends.R
#
# Purpose: exploratory text-frequency descriptives — a word cloud by hospital
# type, and a top-20-words-by-time-period table. Purely descriptive term
# frequency (no LLM, no theme classification, no modeling) — an early look
# at possible foci differences ahead of the deeper thematic analytical work.
#
# PUBLICATION NOTE: the word cloud is faceted/coloured by type_group only —
# no hospital identifiers anywhere in the output.
#
# ASSUMPTIONS FLAGGED FOR REVIEW — these directly shape what "foci
# differences" show up, so check before treating results as final:
#   1. Stopword list combines tidytext's standard English stopwords with a
#      hand-built board-minutes procedural list (moved, seconded, carried,
#      quorum, etc.), a generic hospital-boilerplate list (hospital, centre,
#      ontario, etc.), and every word from any registry hospital name — the
#      last one specifically to stop a hospital re-identifying itself
#      through its own name dominating its type's word cloud.
#   2. Time bins for the top-20 table are NOT the strategy pipeline's
#      Pre-COVID/Early Recovery/Current scheme (03b_theme_trends.R) — that
#      only covers 2018-2026 and would drop most of the minutes legacy
#      corpus. Bins here are dynamic five-year windows spanning the corpus's
#      actual date range instead. Two different type_group-style vocabularies
#      for two different roles — don't conflate them.
#   3. Top-20 ranking uses rate per 10,000 tokens within each bin, not raw
#      count — raw count would mechanically favour bins with more documents,
#      which changes which words "win" independent of actual content shift.
#
# New dependency not yet in figure_standards.md's package list: ggwordcloud
# (CRAN). Install if not already present.

rm(list = ls())
setwd("E:/HospitalIntelligenceR")

library(dplyr)
library(tidyr)
library(stringr)
library(tidytext)
library(ggplot2)
library(ggwordcloud)
library(flextable)
library(officer)
library(lubridate)
library(yaml)
library(scales)

MASTER_PATH   <- "roles/minutes/outputs/minutes_analytical_master.rds"
REGISTRY_PATH <- "registry/hospital_registry.yaml"
FIG_DIR       <- "roles/minutes/outputs/figures/exploratory"

if (!dir.exists(FIG_DIR)) dir.create(FIG_DIR, recursive = TRUE)

type_colours <- c(
  "Community-Large" = "#1B9E77",
  "Community-Small" = "#D95F02",
  "Teaching"         = "#7570B3",
  "Specialty"        = "#66A61E"
)

# ---- Load --------------------------------------------------------------

master <- readRDS(MASTER_PATH)
stopifnot(nrow(master) > 0)
cat(sprintf("Loaded master: %d rows, %d unique FACs\n", nrow(master), n_distinct(master$fac)))

unmapped_type_groups <- setdiff(unique(master$type_group), names(type_colours))
if (length(unmapped_type_groups) > 0) {
  stop(sprintf(
    "type_group value(s) in master not covered by the fixed palette: %s.",
    paste(unmapped_type_groups, collapse = ", ")
  ))
}

registry_raw <- yaml.load_file(REGISTRY_PATH)
hospital_names_raw <- sapply(registry_raw$hospitals, function(h) {
  if (is.null(h$name)) NA_character_ else h$name
})
hospital_name_words <- hospital_names_raw %>%
  na.omit() %>%
  str_to_lower() %>%
  str_split("\\s+") %>%
  unlist() %>%
  str_remove_all("[^a-z]") %>%
  unique()
hospital_name_words <- hospital_name_words[nchar(hospital_name_words) > 2]

# ---- Stopwords -----------------------------------------------------------
# See header note #1 — review before treating results as final.

procedural_stopwords <- c(
  "moved", "seconded", "carried", "motion", "motions", "resolved", "whereas",
  "therefore", "quorum", "agenda", "minutes", "meeting", "meetings", "board",
  "chair", "chairperson", "vice", "regrets", "absent", "present", "attendance",
  "recorder", "recorded", "item", "items", "attachment", "attachments",
  "appendix", "page", "pages", "report", "reports", "discussion", "update",
  "updates", "none", "nil", "called", "order", "adjourned", "adjournment",
  "approved", "approval", "unanimously", "unanimous", "vote", "voted",
  "abstained", "recuse", "recused", "next", "held", "pm", "am", "date", "time",
  "yes", "no", "attached", "noted", "including", "including", "provided"
)

org_boilerplate_stopwords <- c(
  "hospital", "hospitals", "health", "centre", "center", "corporation", "inc",
  "ontario", "care", "services", "service", "system", "sciences", "general",
  "memorial", "regional", "community", "network", "healthcare", "authority",
  "foundation", "corp"
)

custom_stopwords <- tibble(word = unique(c(
  procedural_stopwords, org_boilerplate_stopwords, hospital_name_words
)))

cat(sprintf(
  "Custom stopword list: %d terms (%d derived from hospital names)\n",
  nrow(custom_stopwords), length(hospital_name_words)
))

# ---- Tokenize --------------------------------------------------------------

tokens <- master %>%
  select(fac, type_group, meeting_date, full_text) %>%
  unnest_tokens(word, full_text) %>%
  filter(!str_detect(word, "[0-9]")) %>%   # drop pure numbers / mixed alphanumerics
  filter(nchar(word) > 2) %>%
  anti_join(stop_words, by = "word") %>%
  anti_join(custom_stopwords, by = "word")

cat(sprintf("Tokens remaining after filtering: %s\n", comma(nrow(tokens))))

# =============================================================================
# PART 1 — Word cloud, corpus-wide (single figure, poster/cover use)
# =============================================================================
# Not faceted by type — that comparison wasn't earning the compute (separate
# top-frequency clouds mostly surface the same generic operational words in
# every panel). This is one corpus-wide cloud, sized larger for print/poster
# use, coloured by frequency rather than type.

top_words_overall <- tokens %>%
  count(word, sort = TRUE) %>%
  slice_max(n, n = 150, with_ties = FALSE)

set.seed(42)  # word cloud layout is randomized; fixed here for reproducibility

fig_wc <- top_words_overall %>%
  ggplot(aes(label = word, size = n, colour = n)) +
  geom_text_wordcloud_area(rm_outside = TRUE, shape = "square") +
  scale_size_area(max_size = 24) +
  scale_colour_distiller(palette = "YlGnBu", direction = 1, guide = "none") +
  theme_minimal(base_size = 11) +
  theme(
    plot.title    = element_text(face = "bold", size = 15, hjust = 0.5),
    plot.subtitle = element_text(size = 11, colour = "grey40", hjust = 0.5),
    plot.caption  = element_text(size = 8, colour = "grey50", hjust = 0.5)
  ) +
  labs(
    title    = "Ontario Hospital Board Minutes",
    subtitle = "Most frequent terms across the corpus, after removing procedural and boilerplate language",
    caption  = sprintf(
      "Source: minutes_analytical_master.rds | n = %d documents, %s tokens after filtering",
      nrow(master), comma(nrow(tokens))
    )
  )

ggsave(file.path(FIG_DIR, "descrev_05_wordcloud_corpuswide.png"), fig_wc, width = 10, height = 10, dpi = 300, units = "in")

# =============================================================================
# PART 2 — Top 20 words by time period
# =============================================================================
# See header note #2 (bin definition) and #3 (rate-based ranking).

date_range <- range(master$meeting_date, na.rm = TRUE)
cat(sprintf("\nCorpus date range: %s to %s\n", date_range[1], date_range[2]))

bin_start_year <- floor(year(date_range[1]) / 5) * 5
bin_end_year   <- ceiling((year(date_range[2]) + 1) / 5) * 5
bin_breaks     <- seq(bin_start_year, bin_end_year, by = 5)
time_bin_labels <- paste0(head(bin_breaks, -1), "-", tail(bin_breaks, -1) - 1)

tokens_binned <- tokens %>%
  mutate(
    year     = year(meeting_date),
    time_bin = cut(year, breaks = bin_breaks, labels = time_bin_labels, right = FALSE, include.lowest = TRUE)
  ) %>%
  filter(!is.na(time_bin))

bin_totals <- tokens_binned %>% count(time_bin, name = "bin_total_tokens")
cat("\nTokens per time bin (context for the rates below):\n")
print(as.data.frame(bin_totals), row.names = FALSE)

top20_by_bin <- tokens_binned %>%
  count(time_bin, word, name = "n") %>%
  left_join(bin_totals, by = "time_bin") %>%
  mutate(rate_per_10k = n / bin_total_tokens * 10000) %>%
  group_by(time_bin) %>%
  slice_max(rate_per_10k, n = 20, with_ties = FALSE) %>%
  mutate(rank = row_number()) %>%
  ungroup() %>%
  arrange(time_bin, rank)

cat("\n── Top 20 words per time bin (rate per 10,000 tokens) ──\n")
print(as.data.frame(top20_by_bin %>% select(time_bin, rank, word, n, rate_per_10k)), row.names = FALSE)

# Wide table: rank down rows, one column per time bin, cell = "word (rate)"
top20_wide <- top20_by_bin %>%
  mutate(cell = sprintf("%s (%.1f)", word, rate_per_10k)) %>%
  select(time_bin, rank, cell) %>%
  pivot_wider(names_from = time_bin, values_from = cell) %>%
  arrange(rank)

# ---- Publication table (flextable, per figure_standards.md Section 11) ----

ft <- flextable(top20_wide) %>%
  theme_vanilla() %>%
  bg(bg = "white", part = "all") %>%
  color(color = "black", part = "all") %>%
  font(fontname = "Arial", part = "all") %>%
  fontsize(size = 9, part = "body") %>%
  fontsize(size = 9, part = "header") %>%
  bold(part = "header") %>%
  bg(bg = "#F2F2F2", part = "header") %>%
  border_outer(part = "all", border = fp_border(color = "grey40", width = 1)) %>%
  border_inner_h(part = "body", border = fp_border(color = "grey80", width = 0.5)) %>%
  padding(padding = 3, part = "all") %>%
  align(align = "center", part = "body") %>%
  set_table_properties(layout = "autofit") %>%
  add_footer_lines(sprintf(
    paste0(
      "Word (rate per 10,000 tokens within that bin). Procedural, organizational, and hospital-name ",
      "terms excluded — see script header. Source: minutes_analytical_master.rds | n = %d documents"
    ),
    nrow(master)
  )) %>%
  fontsize(size = 7, part = "footer") %>%
  color(color = "grey50", part = "footer")

save_as_image(ft, path = file.path(FIG_DIR, "tbl_descrev_top20_by_period.png"), res = 300)

cat("\n══════ WORD CLOUD & TOP-20 TABLE — OUTPUT WRITTEN ══════\n")
cat(sprintf("Output directory: %s\n", FIG_DIR))
cat("  descrev_05_wordcloud_corpuswide.png\n")
cat("  tbl_descrev_top20_by_period.png\n")