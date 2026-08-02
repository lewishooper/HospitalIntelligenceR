# minutes_descriptive_review.R
#
# Board Minutes — Descriptive Review (W1: Corpus Demographics)
#
# Purpose: a purely descriptive profile of minutes_analytical_master.rds —
# coverage, timespan, volume, frequency. No lexicon, no LLM output, no
# analytical claims. Feeds the corpus-description section of Paper 2
# ("Strategy and Board Decisions").
#
# Source: roles/minutes/outputs/minutes_analytical_master.rds
#         (post Kingston-corpus-tag patch, Aug 1 2026)
#
# Standing caveat baked into every section below: Lakeridge (FAC 952) has
# more minutes on its public site than the crawler captured. This corpus is
# known non-exhaustive for 952 — treated as a recurring caveat, not a one-off
# footnote, since the same gap could exist elsewhere undetected.

rm(list = ls())
setwd("E:/HospitalIntelligenceR")

library(dplyr)
library(tidyr)
library(ggplot2)
library(scales)
library(lubridate)
library(yaml)
library(stringr)

MASTER_PATH   <- "roles/minutes/outputs/minutes_analytical_master.rds"
REGISTRY_PATH <- "registry/hospital_registry.yaml"
FIG_DIR       <- "roles/minutes/outputs/figures/exploratory"

if (!dir.exists(FIG_DIR)) dir.create(FIG_DIR, recursive = TRUE)

KNOWN_COVERAGE_GAP_FACS <- c("952")  # Lakeridge — see header note

# ---- Shared theme / colours -------------------------------------------------
# Matches docs/figure_standards.md base theme. Palette adapted to the
# minutes role's 4-group type_group vocabulary (hyphenated labels, confirmed
# against the actual master output — not figure_standards.md's strategy-role
# em-dash labels).

base_theme <- theme_linedraw(base_size = 11, base_family = "sans") +
  theme(
    plot.title       = element_text(face = "bold", size = 13),
    plot.subtitle    = element_text(size = 10, colour = "grey40"),
    plot.caption     = element_text(size = 8, colour = "grey50", hjust = 0),
    legend.position  = "right",
    legend.title     = element_text(size = 9),
    legend.text      = element_text(size = 8),
    axis.title       = element_text(size = 10),
    axis.text        = element_text(size = 9),
    panel.grid.minor = element_blank(),
    strip.background = element_rect(fill = "grey92", colour = NA),
    strip.text       = element_text(face = "bold", size = 9)
  )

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
    "type_group value(s) in master not covered by the fixed palette: %s. Check minutes_analytical_master.R's TYPE_MAP hasn't changed before proceeding.",
    paste(unmapped_type_groups, collapse = ", ")
  ))
}

# =============================================================================
# SECTION 1 — Hospital coverage
# =============================================================================

coverage_by_hospital <- master %>%
  group_by(fac, MOHMasterName, type_group) %>%
  summarise(n_docs = n(), .groups = "drop") %>%
  arrange(desc(n_docs))

coverage_by_type_tier <- master %>%
  count(type_group, tier, name = "n_docs")

cat("\n── Section 1: Hospital coverage ──\n")
cat(sprintf("Hospitals represented: %d\n", n_distinct(master$fac)))
print(as.data.frame(count(master, type_group, name = "n_docs")), row.names = FALSE)

gap_facs_present <- intersect(KNOWN_COVERAGE_GAP_FACS, unique(master$fac))
if (length(gap_facs_present) > 0) {
  cat(sprintf(
    "\nCAVEAT — known incomplete coverage for FAC(s) %s (see header). Document counts below undercount actual meeting volume for these hospitals.\n",
    paste(gap_facs_present, collapse = ", ")
  ))
}

# PUBLICATION NOTE: no hospital names or FACs in this figure — each point is
# one hospital, identified only by type_group. Distribution shape (spread,
# outliers) is preserved without naming anyone.
fig1 <- coverage_by_hospital %>%
  mutate(gap_flag = fac %in% KNOWN_COVERAGE_GAP_FACS) %>%
  ggplot(aes(x = type_group, y = n_docs, colour = type_group)) +
  geom_jitter(width = 0.15, height = 0, size = 1.8, alpha = 0.7) +
  geom_jitter(
    data = ~ filter(., gap_flag),
    width = 0.15, height = 0, shape = 1, size = 4, colour = "black", stroke = 1
  ) +
  stat_summary(fun = mean, geom = "point", shape = 18, size = 4, colour = "black") +
  stat_summary(fun.data = mean_se, geom = "errorbar", width = 0.15, colour = "black") +
  scale_colour_manual(values = type_colours, guide = "none") +
  labs(
    title    = "Document volume is uneven across the corpus, most sharply within Community-Small",
    subtitle = "One point per hospital; diamond = mean ± SE; open circle marks known-incomplete coverage",
    x = NULL, y = "Documents",
    caption = sprintf("Source: minutes_analytical_master.rds | n = %d hospitals, %d documents", n_distinct(master$fac), nrow(master))
  ) +
  base_theme

ggsave(file.path(FIG_DIR, "descrev_01_coverage_by_type.png"), fig1, width = 7, height = 5, dpi = 300, units = "in")

fig1b <- coverage_by_type_tier %>%
  ggplot(aes(x = type_group, y = n_docs, fill = tier)) +
  geom_col(position = "stack") +
  scale_fill_brewer(palette = "Dark2", name = "Extraction tier") +
  labs(
    title = "MinutesOnly is the dominant tier across every hospital type",
    subtitle = "Document counts by hospital type group and extraction tier",
    x = NULL, y = "Documents",
    caption = sprintf("Source: minutes_analytical_master.rds | n = %d documents", nrow(master))
  ) +
  base_theme

ggsave(file.path(FIG_DIR, "descrev_01b_coverage_by_type_tier.png"), fig1b, width = 7, height = 5, dpi = 300, units = "in")

# =============================================================================
# SECTION 2 — Timespan by hospital
# =============================================================================

timespan <- master %>%
  group_by(fac, MOHMasterName, type_group) %>%
  summarise(
    min_date = min(meeting_date, na.rm = TRUE),
    max_date = max(meeting_date, na.rm = TRUE),
    n_docs   = n(),
    .groups  = "drop"
  ) %>%
  mutate(likely_scraper_gap = max_date < as.Date("2024-01-01"))

cat("\n── Section 2: Timespan by hospital ──\n")
cat(sprintf("Hospitals with most recent minute predating Jan 2024: %d\n", sum(timespan$likely_scraper_gap)))
cat("Per standing note: this is predominantly a scraping-coverage artifact, not a governance signal — six major hospitals are known to drop 2019-2022 for this reason (see MINUTES_STATE.md).\n")

# PUBLICATION NOTE: no hospital names or FACs — each hospital contributes
# one unlabeled start-date point and one unlabeled end-date point, grouped
# by type_group only.
timespan_long <- timespan %>%
  select(fac, type_group, likely_scraper_gap, min_date, max_date) %>%
  pivot_longer(c(min_date, max_date), names_to = "endpoint", values_to = "date") %>%
  mutate(endpoint = recode(endpoint, min_date = "Earliest minute", max_date = "Most recent minute"))

fig2 <- timespan_long %>%
  ggplot(aes(x = date, y = type_group, colour = type_group)) +
  geom_jitter(height = 0.15, width = 0, size = 1.6, alpha = 0.6) +
  geom_jitter(
    data = ~ filter(., endpoint == "Most recent minute" & likely_scraper_gap),
    height = 0.15, width = 0, shape = 4, size = 2.4, colour = "black", stroke = 1
  ) +
  scale_colour_manual(values = type_colours, guide = "none") +
  scale_x_date(date_breaks = "2 years", labels = date_format("%Y")) +
  facet_wrap(~ endpoint, ncol = 1) +
  labs(
    title    = "Coverage start and end dates cluster very differently across hospital types",
    subtitle = "One point per hospital; × marks a most-recent-minute date before 2024 (likely scraper gap, not closure)",
    x = NULL, y = NULL,
    caption = sprintf("Source: minutes_analytical_master.rds | n = %d hospitals", nrow(timespan))
  ) +
  base_theme

ggsave(file.path(FIG_DIR, "descrev_02_timespan_by_type.png"), fig2, width = 7, height = 6, dpi = 300, units = "in")

# =============================================================================
# SECTION 3 — Word count distribution
# =============================================================================
# word_count is not a stored column — derived here in-memory only, never
# written back to the master (matches the "graphics/analytical scripts never
# save derived summaries as files" convention in figure_standards.md).

word_counts <- master %>%
  mutate(word_count = str_count(full_text, "\\S+")) %>%
  select(fac, type_group, tier, word_count)

wc_summary <- word_counts %>%
  group_by(type_group) %>%
  summarise(
    median_wc = median(word_count),
    iqr_low   = quantile(word_count, 0.25),
    iqr_high  = quantile(word_count, 0.75),
    n         = n(),
    .groups   = "drop"
  )

cat("\n── Section 3: Word count distribution ──\n")
print(as.data.frame(wc_summary), row.names = FALSE)
cat("Caveat: word count reflects OCR pipeline output, not necessarily true document length.\n")

fig3 <- word_counts %>%
  ggplot(aes(x = word_count, fill = type_group)) +
  geom_histogram(bins = 50, alpha = 0.85) +
  scale_fill_manual(values = type_colours, name = "Hospital type") +
  scale_x_continuous(labels = comma) +
  facet_wrap(~ type_group, scales = "free_y", ncol = 2) +
  labs(
    title    = "Document length varies more within type groups than between them",
    subtitle = "Word count per document, derived from OCR'd full text — not a stored corpus field",
    x = "Word count", y = "Documents",
    caption = sprintf("Source: minutes_analytical_master.rds | n = %d documents", nrow(word_counts))
  ) +
  base_theme +
  theme(legend.position = "none")

ggsave(file.path(FIG_DIR, "descrev_03_wordcount_hist.png"), fig3, width = 7, height = 6, dpi = 300, units = "in")

# ---- 3B: average words per document, by hospital type ----------------------

wc_by_type <- word_counts %>%
  group_by(type_group) %>%
  summarise(
    mean_wc   = mean(word_count),
    se_wc     = sd(word_count) / sqrt(n()),
    median_wc = median(word_count),
    n         = n(),
    .groups   = "drop"
  ) %>%
  arrange(desc(mean_wc))

cat("\n── Section 3B: Average words per document, by hospital type ──\n")
print(as.data.frame(wc_by_type), row.names = FALSE)

fig3b <- wc_by_type %>%
  ggplot(aes(x = reorder(type_group, mean_wc), y = mean_wc, fill = type_group)) +
  geom_col(width = 0.6) +
  geom_errorbar(aes(ymin = mean_wc - se_wc, ymax = mean_wc + se_wc), width = 0.15, colour = "grey30") +
  geom_text(aes(label = comma(round(mean_wc))), hjust = -0.2, size = 3.2) +
  scale_fill_manual(values = type_colours, guide = "none") +
  scale_y_continuous(labels = comma, expand = expansion(mult = c(0, 0.15))) +
  coord_flip() +
  labs(
    title    = "Average minute-set length differs by hospital type",
    subtitle = "Mean words per document ± SE",
    x = NULL, y = "Mean words per document",
    caption = sprintf("Source: minutes_analytical_master.rds | n = %d documents", nrow(word_counts))
  ) +
  base_theme

ggsave(file.path(FIG_DIR, "descrev_03b_wordcount_by_type.png"), fig3b, width = 7, height = 4, dpi = 300, units = "in")

# ---- 3C: average words per document over time, by hospital type ------------
# Descriptive only — raw yearly means, no smoothing/modeling. Point size
# reflects n for that type-year so sparse early years read as less certain
# without needing a separate uncertainty band.

wc_by_year_type <- master %>%
  mutate(
    word_count = str_count(full_text, "\\S+"),
    year       = year(meeting_date)
  ) %>%
  filter(!is.na(year)) %>%
  group_by(type_group, year) %>%
  summarise(mean_wc = mean(word_count), n = n(), .groups = "drop")

cat("\n── Section 3C: Average words per document over time, by hospital type ──\n")
cat("Years with very low n per type will show as small points — read as noisy, not as a real level shift.\n")
print(as.data.frame(wc_by_year_type %>% arrange(type_group, year)), row.names = FALSE)

fig3c <- wc_by_year_type %>%
  filter(year >= 2000, year <= 2026) %>%
  ggplot(aes(x = year, y = mean_wc, colour = type_group)) +
  geom_line(linewidth = 0.6, alpha = 0.7) +
  geom_point(aes(size = n), alpha = 0.8) +
  scale_colour_manual(values = type_colours, name = "Hospital type") +
  scale_size_continuous(name = "Documents\nthat year", range = c(0.5, 3.5)) +
  scale_y_continuous(labels = comma) +
  scale_x_continuous(breaks = seq(2000, 2026, 4)) +
  labs(
    title    = "Whether minutes have gotten longer or shorter differs by hospital type",
    subtitle = "Mean words per document by year; point size = documents contributing to that year's mean",
    x = NULL, y = "Mean words per document",
    caption = sprintf("Source: minutes_analytical_master.rds | n = %d dated documents", sum(!is.na(master$meeting_date)))
  ) +
  base_theme

ggsave(file.path(FIG_DIR, "descrev_03c_wordcount_trend_by_type.png"), fig3c, width = 7, height = 5, dpi = 300, units = "in")

# =============================================================================
# SECTION 4 — Meeting frequency
# =============================================================================

freq_by_year <- master %>%
  mutate(year = year(meeting_date)) %>%
  count(fac, year, name = "n_meetings")

freq_summary <- freq_by_year %>%
  group_by(year) %>%
  summarise(total_meetings = sum(n_meetings), hospitals_reporting = n_distinct(fac), .groups = "drop") %>%
  arrange(year)

cat("\n── Section 4: Meeting frequency ──\n")
print(as.data.frame(freq_summary), row.names = FALSE)
cat("2020 is expected to show a genuine dip (COVID) — flagged explicitly, not folded into a smoothed trend line.\n")

fig4 <- freq_summary %>%
  filter(year >= 2010, year <= 2026) %>%
  ggplot(aes(x = year, y = total_meetings)) +
  geom_col(fill = "#1B9E77") +
  geom_vline(xintercept = 2020, linetype = "dashed", colour = "grey40") +
  annotate("text", x = 2020, y = max(freq_summary$total_meetings, na.rm = TRUE), label = "2020", hjust = -0.2, size = 3, colour = "grey40") +
  scale_x_continuous(breaks = seq(2010, 2026, 2)) +
  labs(
    title    = "Total dated meetings per year, corpus-wide",
    subtitle = "Dashed line marks 2020; the dip there is a genuine COVID-era pattern, not a scraping gap",
    x = NULL, y = "Meetings (dated)",
    caption = sprintf("Source: minutes_analytical_master.rds | n = %d dated documents", sum(!is.na(master$meeting_date)))
  ) +
  base_theme

ggsave(file.path(FIG_DIR, "descrev_04_frequency_by_year.png"), fig4, width = 7, height = 5, dpi = 300, units = "in")

# =============================================================================
# SUMMARY
# =============================================================================

cat("\n══════ DESCRIPTIVE REVIEW — FIGURES WRITTEN ══════\n")
cat(sprintf("Output directory: %s\n", FIG_DIR))
cat("  descrev_01_coverage_by_type.png       (hospital-anonymized)\n")
cat("  descrev_01b_coverage_by_type_tier.png\n")
cat("  descrev_02_timespan_by_type.png       (hospital-anonymized)\n")
cat("  descrev_03_wordcount_hist.png\n")
cat("  descrev_03b_wordcount_by_type.png     (new)\n")
cat("  descrev_03c_wordcount_trend_by_type.png (new)\n")
cat("  descrev_04_frequency_by_year.png\n")
cat("\nSection 5 (Known limitations) is prose, not produced by this script.\n")