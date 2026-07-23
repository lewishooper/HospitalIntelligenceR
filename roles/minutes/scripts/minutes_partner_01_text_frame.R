# =============================================================================
# minutes_partner_01_text_frame.R
#
# Step 1 of the cross-FAC partner identification sequence.
#
# Builds a minimal working frame from the analytical master and characterises
# text size. Nothing is inferred, matched, or flagged here.
#
# Reads   roles/minutes/outputs/minutes_analytical_master.rds
# Writes  roles/minutes/outputs/minutes_partner_text_frame.rds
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

MASTER_PATH <- file.path(PROJECT_ROOT, "roles", "minutes", "outputs",
                         "minutes_analytical_master.rds")
FRAME_OUT   <- file.path(PROJECT_ROOT, "roles", "minutes", "outputs",
                         "minutes_partner_text_frame.rds")

# =============================================================================
# 1. LOAD
# =============================================================================

log_info(sprintf("Reading master: %s", MASTER_PATH))
if (!file.exists(MASTER_PATH)) stop("Master not found: ", MASTER_PATH)

master <- readRDS(MASTER_PATH)

REQUIRED <- c("fac", "meeting_date", "corpus", "filename", "full_text")
missing_cols <- setdiff(REQUIRED, names(master))
if (length(missing_cols) > 0) {
  stop("Master is missing required columns: ", paste(missing_cols, collapse = ", "))
}

if (!is.character(master$fac)) stop("`fac` is not character. Halting.")
if (!inherits(master$meeting_date, "Date")) stop("`meeting_date` is not Date. Halting.")

# =============================================================================
# 2. BUILD THE FRAME
# =============================================================================

text_frame <- master %>%
  select(fac, meeting_date, corpus, filename, full_text) %>%
  mutate(text_size = nchar(full_text, type = "chars"))

# =============================================================================
# 3. INTEGRITY
# =============================================================================

n_rows      <- nrow(text_frame)
n_na_text   <- sum(is.na(text_frame$full_text))
n_zero_text <- sum(text_frame$text_size == 0, na.rm = TRUE)
n_dup_key   <- sum(duplicated(paste(text_frame$fac, text_frame$filename)))

if (n_dup_key > 0) {
  warning(sprintf("%d duplicate fac+filename keys. The master key was reported unique.",
                  n_dup_key))
}

saveRDS(text_frame, FRAME_OUT)
log_info(sprintf("Wrote text frame: %s (%d rows)", FRAME_OUT, n_rows))

# =============================================================================
# 4. HISTOGRAM — reference only, not publication standard
# =============================================================================

p <- ggplot(text_frame, aes(x = text_size)) +
  geom_histogram(bins = 60, fill = "#1B9E77", colour = "white", linewidth = 0.2) +
  scale_x_continuous(labels = scales::comma) +
  labs(
    title    = "Board Minutes — Text Size Distribution",
    subtitle = sprintf("%s documents", format(n_rows, big.mark = ",")),
    x        = "Characters",
    y        = "Documents"
  ) +
  theme_minimal(base_size = 12)

print(p)

# =============================================================================
# 5. RUN SUMMARY
# =============================================================================

cat("\n")
cat("==============================================================\n")
cat("  STEP 1 — TEXT FRAME\n")
cat("==============================================================\n\n")

cat(sprintf("Rows                     : %d\n", n_rows))
cat(sprintf("Distinct FACs            : %d\n", n_distinct(text_frame$fac)))
cat(sprintf("Date range               : %s to %s\n",
            min(text_frame$meeting_date), max(text_frame$meeting_date)))
cat(sprintf("NA full_text             : %d\n", n_na_text))
cat(sprintf("Zero-length full_text    : %d\n", n_zero_text))
cat(sprintf("Duplicate fac+filename   : %d\n\n", n_dup_key))

cat("--- TEXT SIZE (characters) ---\n\n")
print(summary(text_frame$text_size))

cat("\n--- DECILES ---\n\n")
print(round(quantile(text_frame$text_size, probs = seq(0, 1, 0.1), na.rm = TRUE)))

cat("\n--- BY CORPUS ---\n\n")
print(as.data.frame(
  text_frame %>%
    group_by(corpus) %>%
    summarise(
      n      = n(),
      min    = min(text_size),
      median = median(text_size),
      mean   = round(mean(text_size)),
      max    = max(text_size),
      .groups = "drop"
    )
), row.names = FALSE)

cat("\n==============================================================\n")
cat(sprintf("  Written: %s\n", FRAME_OUT))
cat("  READ ONLY against the master. Nothing was modified.\n")
cat("==============================================================\n\n")