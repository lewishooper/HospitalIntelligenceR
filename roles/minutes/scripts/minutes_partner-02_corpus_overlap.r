# =============================================================================
# minutes_partner_02_corpus_overlap.R
#
# Step 2 of the cross-FAC partner identification sequence.
#
# Characterises the legacy / current overlap in time. Descriptive only —
# nothing is matched, flagged, or filtered here.
#
# Reads   roles/minutes/outputs/minutes_partner_text_frame.rds
# Writes  nothing
#
# Author: Skip                                  Project: HospitalIntelligenceR
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
})

PROJECT_ROOT <- "E:/HospitalIntelligenceR"

source(file.path(PROJECT_ROOT, "core", "logger.R"))
init_logger(role = "minutes")

FRAME_PATH <- file.path(PROJECT_ROOT, "roles", "minutes", "outputs",
                        "minutes_partner_text_frame.rds")

# =============================================================================
# 1. LOAD
# =============================================================================

log_info(sprintf("Reading text frame: %s", FRAME_PATH))
if (!file.exists(FRAME_PATH)) stop("Text frame not found. Run step 1 first: ", FRAME_PATH)

tf <- readRDS(FRAME_PATH)

REQUIRED <- c("fac", "meeting_date", "corpus", "text_size")
missing_cols <- setdiff(REQUIRED, names(tf))
if (length(missing_cols) > 0) {
  stop("Text frame is missing: ", paste(missing_cols, collapse = ", "))
}

# =============================================================================
# 2. CORPUS EXTENTS
# =============================================================================

corpus_extent <- tf %>%
  group_by(corpus) %>%
  summarise(
    n_docs    = n(),
    n_facs    = n_distinct(fac),
    n_dates   = n_distinct(meeting_date),
    first     = min(meeting_date),
    last      = max(meeting_date),
    .groups   = "drop"
  )

legacy_range  <- range(tf$meeting_date[tf$corpus == "legacy"])
current_range <- range(tf$meeting_date[tf$corpus == "current"])

overlap_start <- max(legacy_range[1], current_range[1])
overlap_end   <- min(legacy_range[2], current_range[2])
overlap_days  <- as.integer(overlap_end - overlap_start)

# =============================================================================
# 3. DOCUMENTS AND FACS INSIDE THE OVERLAP WINDOW
# =============================================================================

in_window <- tf %>%
  filter(meeting_date >= overlap_start, meeting_date <= overlap_end)

window_by_corpus <- in_window %>%
  group_by(corpus) %>%
  summarise(
    n_docs  = n(),
    n_facs  = n_distinct(fac),
    n_dates = n_distinct(meeting_date),
    .groups = "drop"
  )

# Calendar dates carrying BOTH corpora
dates_both <- in_window %>%
  group_by(meeting_date) %>%
  summarise(n_corpus = n_distinct(corpus), .groups = "drop") %>%
  filter(n_corpus == 2)

# FAC membership across corpora
fac_corpus <- tf %>%
  group_by(fac) %>%
  summarise(
    in_legacy  = any(corpus == "legacy"),
    in_current = any(corpus == "current"),
    .groups    = "drop"
  ) %>%
  mutate(
    membership = case_when(
      in_legacy & in_current  ~ "both",
      in_legacy               ~ "legacy only",
      TRUE                    ~ "current only"
    )
  )

fac_membership_summary <- fac_corpus %>%
  count(membership, name = "n_facs")

# =============================================================================
# 4. DATE FREQUENCY GRAPH
# =============================================================================

monthly <- tf %>%
  mutate(month = as.Date(format(meeting_date, "%Y-%m-01"))) %>%
  count(month, corpus, name = "n_docs")

p <- ggplot(monthly, aes(x = month, y = n_docs, fill = corpus)) +
  geom_col(width = 25) +
  annotate("rect",
           xmin = overlap_start, xmax = overlap_end,
           ymin = -Inf, ymax = Inf,
           alpha = 0.08, fill = "grey20") +
  scale_fill_manual(values = c(legacy = "#7570B3", current = "#1B9E77")) +
  scale_x_date(date_breaks = "2 years", date_labels = "%Y") +
  labs(
    title    = "Board Minutes — Document Frequency By Corpus",
    subtitle = sprintf("Shaded band is the legacy/current overlap: %s to %s",
                       overlap_start, overlap_end),
    x        = NULL,
    y        = "Documents Per Month",
    fill     = "Corpus"
  ) +
  theme_minimal(base_size = 12) +
  theme(legend.position = "top")

print(p)

# =============================================================================
# 5. RUN SUMMARY
# =============================================================================

cat("\n")
cat("==============================================================\n")
cat("  STEP 2 — LEGACY / CURRENT OVERLAP\n")
cat("==============================================================\n\n")

cat("--- CORPUS EXTENTS ---\n\n")
print(as.data.frame(corpus_extent), row.names = FALSE)

cat("\n--- OVERLAP WINDOW ---\n\n")
cat(sprintf("Legacy range   : %s to %s\n", legacy_range[1], legacy_range[2]))
cat(sprintf("Current range  : %s to %s\n", current_range[1], current_range[2]))
cat(sprintf("Overlap        : %s to %s  (%d days, %.1f years)\n",
            overlap_start, overlap_end, overlap_days, overlap_days / 365.25))

cat("\n--- INSIDE THE OVERLAP WINDOW ---\n\n")
print(as.data.frame(window_by_corpus), row.names = FALSE)
cat(sprintf("\nDistinct dates in window        : %d\n",
            n_distinct(in_window$meeting_date)))
cat(sprintf("Dates carrying BOTH corpora     : %d\n", nrow(dates_both)))

cat("\n--- FAC MEMBERSHIP ACROSS CORPORA ---\n\n")
print(as.data.frame(fac_membership_summary), row.names = FALSE)

cat("\n  Legacy-only FACs:\n  ")
cat(paste(sort(fac_corpus$fac[fac_corpus$membership == "legacy only"]), collapse = ", "))
cat("\n\n  Current-only FACs:\n  ")
cat(paste(sort(fac_corpus$fac[fac_corpus$membership == "current only"]), collapse = ", "))
cat("\n")

cat("\n--- TEXT SIZE BY CORPUS, INSIDE THE OVERLAP WINDOW ---\n\n")
print(as.data.frame(
  in_window %>%
    group_by(corpus) %>%
    summarise(
      n      = n(),
      p10    = round(quantile(text_size, 0.10)),
      median = median(text_size),
      p90    = round(quantile(text_size, 0.90)),
      max    = max(text_size),
      .groups = "drop"
    )
), row.names = FALSE)

cat("\n==============================================================\n")
cat("  READ ONLY. Nothing written.\n")
cat("==============================================================\n\n")