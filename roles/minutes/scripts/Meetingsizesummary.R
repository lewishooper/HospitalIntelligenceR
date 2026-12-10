## minutes_meeting_size_summary.R
##
## Quick descriptive summary of meeting "size" across the board minutes
## corpus, measured as word count of full_text (one row = one document in
## minutes_analytical_master.rds; same-day AGM stacks count as separate
## meetings, per the Standing Dedup Design).
##
## Output: mean / SD / quartiles overall, by corpus, and by type_group,
## printed to console and written to outputs/minutes_meeting_size_summary.csv.

rm(list = ls())
library(dplyr)

MINUTES_OUTPUTS <- "E:/HospitalIntelligenceR/roles/minutes/outputs"
master_path <- file.path(MINUTES_OUTPUTS, "minutes_analytical_master.rds")
if (!file.exists(master_path)) stop("Cannot find expected file:\n  ", master_path, call. = FALSE)

d <- readRDS(master_path)
stopifnot(nrow(d) > 0, "full_text" %in% names(d))
cat("Rows read from master:", nrow(d), "\n")

## ---- Word count -------------------------------------------------------------
txt <- trimws(ifelse(is.na(d$full_text), "", d$full_text))
d$word_count <- ifelse(nchar(txt) == 0, 0L, lengths(strsplit(txt, "\\s+")))

n_empty <- sum(d$word_count == 0)
if (n_empty > 0) {
  cat("NOTE:", n_empty, "documents have empty/NA full_text -- excluded from the summary.\n")
}
d <- d[d$word_count > 0, , drop = FALSE]

## ---- Summary helper --------------------------------------------------------
size_summary <- function(df) {
  df %>%
    summarise(
      n_meetings = n(),
      mean_words = round(mean(word_count)),
      sd_words   = round(sd(word_count)),
      min        = min(word_count),
      q1         = quantile(word_count, 0.25),
      median     = quantile(word_count, 0.50),
      q3         = quantile(word_count, 0.75),
      max        = max(word_count),
      .groups    = "drop"
    )
}

overall  <- size_summary(d) %>% mutate(grouping = "All", level = "All")
by_corp  <- d %>% group_by(level = corpus)     %>% size_summary() %>% mutate(grouping = "corpus")
by_type  <- d %>% group_by(level = type_group) %>% size_summary() %>% mutate(grouping = "type_group")

out <- bind_rows(overall, by_corp, by_type) %>%
  mutate(level = as.character(level)) %>%
  select(grouping, level, everything())

## ---- Quartile bands: how many meetings fall in each ------------------------
qs <- quantile(d$word_count, c(0, 0.25, 0.5, 0.75, 1))
d$size_quartile <- cut(d$word_count, breaks = qs, include.lowest = TRUE,
                       labels = c("Q1 (smallest)", "Q2", "Q3", "Q4 (largest)"))
bands <- d %>%
  group_by(size_quartile) %>%
  summarise(n = n(), min_words = min(word_count), max_words = max(word_count),
            .groups = "drop")

## ---- Print & save ----------------------------------------------------------
cat("\n=== Meeting size (words per document) ===\n")
print(as.data.frame(out), row.names = FALSE)

cat("\n=== Quartile bands (corpus-wide) ===\n")
print(as.data.frame(bands), row.names = FALSE)

out_path <- file.path(MINUTES_OUTPUTS, "minutes_meeting_size_summary.csv")
write.csv(out, out_path, row.names = FALSE)
cat("\nWritten:", out_path, "\n")