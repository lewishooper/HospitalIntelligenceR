# =============================================================================
# minutes_partner_date_clusters.R
#
# Cross-FAC meeting_date clustering — READ ONLY diagnostic.
#
# Purpose
#   Deduplication blocked on `fac + meeting_date`, so two hospitals under
#   shared governance filing one board's minutes under two FACs were never
#   compared. This script relaxes the FAC constraint and blocks on
#   `meeting_date` alone, to size the cross-FAC overlap problem.
#
#   This script does NOT adjudicate. It generates and sizes candidates.
#   Fuzzy / roster confirmation is a separate later script.
#
# Reads   roles/minutes/outputs/minutes_analytical_master.rds
# Writes  roles/minutes/outputs/minutes_partner_date_pairs.rds   (pair frame)
#
# Author: Skip                                        Project: HospitalIntelligenceR
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
})

PROJECT_ROOT <- "E:/HospitalIntelligenceR"

source(file.path(PROJECT_ROOT, "core", "logger.R"))
init_logger(role = "minutes")

MASTER_PATH <- file.path(PROJECT_ROOT, "roles", "minutes", "outputs",
                         "minutes_analytical_master.rds")
PAIRS_OUT   <- file.path(PROJECT_ROOT, "roles", "minutes", "outputs",
                         "minutes_partner_date_pairs.rds")

# Diagnostic annotation ONLY. Not used in any logic; present so the known
# groups can be located in the output and used to calibrate expectations.
KNOWN_GROUPS <- list(
  GG_CORNWALL        = c("644", "967"),
  GG_MICS            = c("638", "685", "723"),
  GG_BLANCHE_RIVER   = c("653", "696", "982"),
  GG_MIDDLESEX       = c("593", "814"),
  GG_MRHA            = c("597", "626"),
  GG_HURON_HEALTH    = c("655", "663"),
  GG_WHCA            = c("656", "963"),
  GG_RURAL_ROADS     = c("684", "824"),
  GG_LISTOWEL_WGHM   = c("709", "889"),
  GG_HPHA            = c("813", "983"),
  GG_WRHN            = c("930", "699"),
  GG_GUELPH          = c("665", "666")
)

# =============================================================================
# 1. LOAD AND INTEGRITY CHECK
# =============================================================================

log_info(sprintf("Reading master: %s", MASTER_PATH))
if (!file.exists(MASTER_PATH)) stop("Master not found: ", MASTER_PATH)

master <- readRDS(MASTER_PATH)

if (!all(c("fac", "meeting_date", "filename") %in% names(master))) {
  stop("Master is missing one of: fac, meeting_date, filename")
}
if (!is.character(master$fac))  stop("`fac` is not character. Halting.")
if (!inherits(master$meeting_date, "Date")) stop("`meeting_date` is not Date. Halting.")
if (any(is.na(master$meeting_date))) {
  stop(sprintf("%d rows have NA meeting_date. Dating was reported complete. Halting.",
               sum(is.na(master$meeting_date))))
}

n_docs <- nrow(master)
n_fac  <- n_distinct(master$fac)
log_info(sprintf("Master loaded: %d documents, %d distinct FACs", n_docs, n_fac))

# =============================================================================
# 2. FAC ACTIVE WINDOWS
#    The denominator problem: a pair sharing 3 dates out of 4 possible is not
#    the same finding as a pair sharing 3 dates out of 60. Windows are used in
#    section 5 to avoid flattering barely-overlapping pairs.
# =============================================================================

fac_window <- master %>%
  group_by(fac) %>%
  summarise(
    first_date = min(meeting_date),
    last_date  = max(meeting_date),
    n_dates    = n_distinct(meeting_date),
    n_docs     = n(),
    .groups    = "drop"
  )

# =============================================================================
# 3. DATE CLUSTER SIZES — the question asked
#    Distinct FACs per meeting_date. NOTE: within-FAC same-date collisions are
#    already authorised by the dedup apply step, so FACs are counted distinctly
#    rather than documents.
# =============================================================================

date_clusters <- master %>%
  group_by(meeting_date) %>%
  summarise(
    n_fac  = n_distinct(fac),
    n_docs = n(),
    facs   = paste(sort(unique(fac)), collapse = ";"),
    .groups = "drop"
  ) %>%
  arrange(desc(n_fac), meeting_date)

cluster_size_dist <- date_clusters %>%
  count(n_fac, name = "n_dates") %>%
  arrange(n_fac) %>%
  mutate(
    n_docs_at_size = sapply(n_fac, function(k) sum(date_clusters$n_docs[date_clusters$n_fac == k])),
    pct_of_dates   = round(100 * n_dates / nrow(date_clusters), 1)
  )

multi_fac_dates <- date_clusters %>% filter(n_fac >= 2)

# =============================================================================
# 4. CALENDAR STRUCTURE
#    Sanity context: if multi-FAC dates concentrate on particular weekdays and
#    month-positions, size is being driven by scheduling convention, not by
#    shared governance.
# =============================================================================

weekday_profile <- multi_fac_dates %>%
  mutate(weekday = weekdays(meeting_date)) %>%
  group_by(weekday) %>%
  summarise(n_dates = n(), mean_fac = round(mean(n_fac), 2), .groups = "drop") %>%
  arrange(desc(n_dates))

month_profile <- multi_fac_dates %>%
  mutate(month = format(meeting_date, "%m")) %>%
  group_by(month) %>%
  summarise(n_dates = n(), mean_fac = round(mean(n_fac), 2), .groups = "drop") %>%
  arrange(month)

# =============================================================================
# 5. PAIR GENERATION AND SCORING — the informative view
# =============================================================================

pair_rows <- bind_rows(lapply(seq_len(nrow(multi_fac_dates)), function(i) {
  facs <- sort(strsplit(multi_fac_dates$facs[i], ";", fixed = TRUE)[[1]])
  if (length(facs) < 2) return(NULL)
  cb <- combn(facs, 2)
  data.frame(
    fac_a        = cb[1, ],
    fac_b        = cb[2, ],
    meeting_date = multi_fac_dates$meeting_date[i],
    stringsAsFactors = FALSE
  )
}))

log_info(sprintf("Generated %d FAC-pair-date observations", nrow(pair_rows)))

pair_shared <- pair_rows %>%
  group_by(fac_a, fac_b) %>%
  summarise(
    n_shared_dates  = n_distinct(meeting_date),
    first_shared    = min(meeting_date),
    last_shared     = max(meeting_date),
    .groups = "drop"
  )

# Active-window denominators
pair_scored <- pair_shared %>%
  left_join(fac_window %>% rename(fac_a = fac,
                                  a_first = first_date, a_last = last_date,
                                  a_dates_all = n_dates, a_docs = n_docs),
            by = "fac_a") %>%
  left_join(fac_window %>% rename(fac_b = fac,
                                  b_first = first_date, b_last = last_date,
                                  b_dates_all = n_dates, b_docs = n_docs),
            by = "fac_b") %>%
  mutate(
    win_start = pmax(a_first, b_first),
    win_end   = pmin(a_last,  b_last),
    win_days  = as.integer(win_end - win_start)
  ) %>%
  filter(win_days >= 0)

# Dates each FAC actually has INSIDE the shared active window
dates_in_window <- function(f, s, e) {
  sum(master$fac == f & master$meeting_date >= s & master$meeting_date <= e &
        !duplicated(paste(master$fac, master$meeting_date)))
}

pair_scored <- pair_scored %>%
  rowwise() %>%
  mutate(
    a_dates_win = dates_in_window(fac_a, win_start, win_end),
    b_dates_win = dates_in_window(fac_b, win_start, win_end)
  ) %>%
  ungroup() %>%
  mutate(
    denom      = pmin(a_dates_win, b_dates_win),
    pct_shared = ifelse(denom > 0, round(100 * n_shared_dates / denom, 1), NA_real_),
    band = case_when(
      is.na(pct_shared)  ~ "undefined",
      pct_shared >= 60   ~ "strong (>=60%)",
      pct_shared >= 30   ~ "moderate (30-59%)",
      TRUE               ~ "weak (<30%)"
    )
  ) %>%
  arrange(desc(pct_shared), desc(n_shared_dates))

# Known-group annotation (diagnostic only)
known_lookup <- bind_rows(lapply(names(KNOWN_GROUPS), function(g) {
  f <- KNOWN_GROUPS[[g]]
  if (length(f) < 2) return(NULL)
  cb <- combn(sort(f), 2)
  data.frame(fac_a = cb[1, ], fac_b = cb[2, ], known_group = g,
             stringsAsFactors = FALSE)
}))

pair_scored <- pair_scored %>%
  left_join(known_lookup, by = c("fac_a", "fac_b"))

band_summary <- pair_scored %>%
  count(band, name = "n_pairs") %>%
  arrange(match(band, c("strong (>=60%)", "moderate (30-59%)", "weak (<30%)", "undefined")))

# Known pairs that did NOT surface at all
known_missing <- known_lookup %>%
  anti_join(pair_scored %>% select(fac_a, fac_b), by = c("fac_a", "fac_b"))

saveRDS(pair_scored, PAIRS_OUT)
log_info(sprintf("Wrote pair frame: %s (%d pairs)", PAIRS_OUT, nrow(pair_scored)))

# =============================================================================
# 6. RUN SUMMARY
# =============================================================================

cat("\n")
cat("==============================================================\n")
cat("  CROSS-FAC DATE CLUSTERS — DIAGNOSTIC\n")
cat("==============================================================\n\n")

cat(sprintf("Master              : %d documents, %d FACs\n", n_docs, n_fac))
cat(sprintf("Distinct dates      : %d\n", nrow(date_clusters)))
cat(sprintf("Dates with >=2 FACs : %d (%.1f%%)\n",
            nrow(multi_fac_dates),
            100 * nrow(multi_fac_dates) / nrow(date_clusters)))
cat(sprintf("Documents on those  : %d\n\n", sum(multi_fac_dates$n_docs)))

cat("--- 1. CLUSTER SIZE DISTRIBUTION (distinct FACs per date) ---\n\n")
print(as.data.frame(cluster_size_dist), row.names = FALSE)

cat("\n--- 2. LARGEST DATE CLUSTERS (top 15) ---\n\n")
print(as.data.frame(
  date_clusters %>% slice_head(n = 15) %>%
    mutate(facs = substr(facs, 1, 70)) %>%
    select(meeting_date, n_fac, n_docs, facs)
), row.names = FALSE)

cat("\n--- 3. CALENDAR STRUCTURE OF MULTI-FAC DATES ---\n")
cat("    (concentration here means scheduling convention, not partnership)\n\n")
print(as.data.frame(weekday_profile), row.names = FALSE)
cat("\n")
print(as.data.frame(month_profile), row.names = FALSE)

cat("\n--- 4. PAIR-LEVEL SUMMARY ---\n\n")
cat(sprintf("Distinct FAC pairs sharing >=1 date : %d\n", nrow(pair_scored)))
cat(sprintf("Pair-date observations              : %d\n\n", nrow(pair_rows)))
print(as.data.frame(band_summary), row.names = FALSE)

cat("\n--- 5. TOP 40 PAIRS BY %% SHARED (active-window denominator) ---\n\n")
print(as.data.frame(
  pair_scored %>% slice_head(n = 40) %>%
    select(fac_a, fac_b, n_shared_dates, denom, pct_shared,
           first_shared, last_shared, band, known_group)
), row.names = FALSE)

cat("\n--- 6. KNOWN GROUPS — WHERE THEY LANDED ---\n\n")
if (nrow(pair_scored %>% filter(!is.na(known_group))) > 0) {
  print(as.data.frame(
    pair_scored %>% filter(!is.na(known_group)) %>%
      select(known_group, fac_a, fac_b, n_shared_dates, denom,
             pct_shared, band, first_shared, last_shared) %>%
      arrange(known_group)
  ), row.names = FALSE)
} else {
  cat("  None of the known pairs surfaced. Investigate before proceeding.\n")
}

cat("\n  Known pairs with NO shared dates at all:\n")
if (nrow(known_missing) > 0) {
  print(as.data.frame(known_missing), row.names = FALSE)
  cat("  (expected where one or both FACs are absent from the corpus, or\n")
  cat("   where the pair files under one FAC only — the one-sided case)\n")
} else {
  cat("  None.\n")
}

cat("\n--- 7. FAC PRESENCE CHECK FOR KNOWN GROUPS ---\n\n")
kg_facs <- sort(unique(unlist(KNOWN_GROUPS)))
print(as.data.frame(
  data.frame(fac = kg_facs, stringsAsFactors = FALSE) %>%
    left_join(fac_window, by = "fac") %>%
    mutate(in_corpus = !is.na(n_docs))
), row.names = FALSE)

cat("\n==============================================================\n")
cat(sprintf("  Pair frame written: %s\n", PAIRS_OUT))
cat("  READ ONLY. Nothing in the master was modified.\n")
cat("==============================================================\n\n")
