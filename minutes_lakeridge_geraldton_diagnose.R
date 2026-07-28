# minutes_lakeridge_geraldton_diagnose.R
# Purpose: Diagnose why FAC 952 (Lakeridge) and FAC 662 (Geraldton) scraped far
#          fewer board minutes documents than are visibly listed on their public
#          sites (Lakeridge: 4 captured; Geraldton: 1 captured; both have
#          multiple years listed publicly).
#
# THIS SCRIPT DOES NOT SCRAPE, CLASSIFY, OR WRITE ANYTHING. Read-only diagnostic.
# No registry writes, no corpus writes, no files saved beyond console output and
# an optional review CSV at the very end.
#
# What it tests, per candidate URL:
#   1. Raw fetch_html() success/failure (same fetcher.R path production uses)
#   2. Total <a href> links present in the raw static HTML
#   3. Of those, how many look PDF-like or minutes/agenda-like BY TEXT MATCH
#      ALONE (i.e. before any scoring/keyword-weight logic runs) — this is the
#      key diagnostic number. If this is already small, the problem is that the
#      static HTML never contained the documents (JS-rendered portal, most
#      likely) — a rendering-gap problem, not a crawler config problem.
#   4. What crawl()/top_candidate() actually return today, for direct comparison
#      against #3. If raw HTML has many more minute-like links than crawl()
#      returned, the gap is in scoring/config (Kingston-like exclusion bug).
#      If raw HTML and crawl() both come back low, the gap is upstream of the
#      crawler entirely.
#
# IMPORTANT: keywords_tier1 / keywords_tier2 below are PLACEHOLDERS. Replace
# with the actual keyword vectors minutes_scrape.R uses for the board role —
# that script is client-side only and wasn't available to build this against.
# Using the wrong keywords here would make step 4 uninformative.
#
# Run from: E:/HospitalIntelligenceR (project root)
# =============================================================================

rm(list = ls())

library(dplyr)
library(stringr)
library(purrr)

source("core/logger.R")
source("core/registry.R")
source("core/fetcher.R")
source("core/crawler.R")

init_logger(role = "minutes")

# ── CONFIG — check/replace before running ───────────────────────────────────

# TODO: paste the real board-role keyword vectors from minutes_scrape.R here.
keywords_tier1 <- c("board minutes", "meeting minutes", "board of trustees minutes")
keywords_tier2 <- c("agenda", "board", "minutes", "trustees", "meeting")

# Candidate seed URLs to test per FAC. Registry URL is always included.
# Lakeridge's registry URL is on the old (on.ca) domain via a document.aspx
# portal link — testing it directly since that's the actual page title match
# ("Meeting Agendas and Minutes") found during manual review.
# Geraldton's registry URL carries a #board-meetings fragment, which
# .normalise_url() in crawler.R strips before fetching — testing the
# fragment-stripped page as production actually sees it, plus the hospital's
# top-level board-of-directors page as a fallback in case the real archive
# lives one level up or down from that anchor.

test_targets <- list(
  "952" = c(
    "https://www.lakeridgehealth.on.ca/en/document/document.aspx?param=wR4FS8PlUs2X8uJ6T2O9yWuTQeQuAleQuAl",
    "https://www.lh.ca/about-us/leadership-team/board-of-trustees/board-agendas-and-board-minutes/"
  ),
  "662" = c(
    "https://www.geraldtondh.com/board-of-directors",
    "https://www.geraldtondh.com/board-meetings"
  )
)

# ── Diagnostic pass ──────────────────────────────────────────────────────────

.minute_pattern <- regex("minute|agenda", ignore_case = TRUE)

diagnose_url <- function(fac, url, hospital) {
  
  log_info(sprintf("FAC %s: testing %s", fac, url))
  
  fetch_result <- fetch_html(fac, url, hospital)
  
  base_row <- list(
    fac                     = fac,
    url_tested              = url,
    fetch_success           = fetch_result$success,
    http_status             = fetch_result$metadata$status_code %||% NA_integer_,
    skip_reason             = fetch_result$skip_reason %||% NA_character_,
    total_links_raw         = NA_integer_,
    pdf_links_raw           = NA_integer_,
    minute_keyword_links_raw = NA_integer_,
    crawl_candidates_returned = NA_integer_,
    crawl_pdf_candidates    = NA_integer_
  )
  
  if (!fetch_result$success) {
    return(list(summary = base_row, raw_minute_links = NULL))
  }
  
  links <- .extract_links(fetch_result$content, url)
  
  minute_like <- links[str_detect(paste(links$url, links$link_text), .minute_pattern), ]
  
  base_row$total_links_raw          <- nrow(links)
  base_row$pdf_links_raw            <- sum(links$is_pdf)
  base_row$minute_keyword_links_raw <- nrow(minute_like)
  
  # Run the actual production crawl logic against the same seed for comparison.
  # depth 1 only here — we want to know what THIS PAGE alone yields, not what a
  # multi-page crawl eventually finds; production crawl() would go deeper.
  crawl_result <- tryCatch(
    crawl(fac, url, hospital, keywords_tier1, keywords_tier2, max_depth = 1),
    error = function(e) {
      log_info(sprintf("FAC %s: crawl() errored on %s — %s", fac, url, conditionMessage(e)))
      data.frame()
    }
  )
  
  base_row$crawl_candidates_returned <- nrow(crawl_result)
  base_row$crawl_pdf_candidates <- if (nrow(crawl_result) > 0) sum(crawl_result$is_pdf) else 0L
  
  list(summary = base_row, raw_minute_links = minute_like)
}

# ── Run across both FACs ─────────────────────────────────────────────────────

all_results <- list()
all_minute_links <- list()

for (fac in names(test_targets)) {
  
  hospital <- get_hospital(fac)
  
  for (url in test_targets[[fac]]) {
    result <- diagnose_url(fac, url, hospital)
    all_results[[length(all_results) + 1]] <- result$summary
    if (!is.null(result$raw_minute_links) && nrow(result$raw_minute_links) > 0) {
      result$raw_minute_links$fac <- fac
      result$raw_minute_links$source_url <- url
      all_minute_links[[length(all_minute_links) + 1]] <- result$raw_minute_links
    }
  }
}

summary_df <- bind_rows(lapply(all_results, as.data.frame))

# ── Report ───────────────────────────────────────────────────────────────────

cat("\n===================================================================\n")
cat("LAKERIDGE / GERALDTON SCRAPE-GAP DIAGNOSTIC\n")
cat("===================================================================\n\n")

cat("Per-URL summary:\n")
print(as.data.frame(summary_df), row.names = FALSE)

cat("\n-------------------------------------------------------------------\n")
cat("Interpretation guide:\n")
cat("- If minute_keyword_links_raw is small (near the current corpus count)\n")
cat("  for ALL urls tested for a FAC: the static HTML never contained the\n")
cat("  bulk of the documents. Likely a JS-rendered portal/widget — needs a\n")
cat("  headless-browser fetch or the portal's underlying data endpoint, not\n")
cat("  a crawler.R/classify_link() config change.\n")
cat("- If minute_keyword_links_raw is much LARGER than crawl_candidates_\n")
cat("  returned for the same url: the links exist in static HTML but the\n")
cat("  crawler/scoring is discarding them — closer to the Kingston\n")
cat("  'agenda' exclusion pattern, fixable in crawler config/keywords.\n")
cat("-------------------------------------------------------------------\n")

if (length(all_minute_links) > 0) {
  minute_links_df <- bind_rows(all_minute_links) |>
    select(fac, source_url, url, link_text, is_pdf)
  
  cat(sprintf("\n%d minute/agenda-like links found in raw HTML across all tested URLs.\n",
              nrow(minute_links_df)))
  cat("Full list below — eyeball against what's actually visible on each site:\n\n")
  print(as.data.frame(minute_links_df), row.names = FALSE)
  
  review_path <- "analysis/data/lakeridge_geraldton_raw_links_review.csv"
  write.csv(minute_links_df, review_path, row.names = FALSE)
  cat(sprintf("\nAlso written to: %s (human-review CSV — do not open in Excel)\n", review_path))
} else {
  cat("\nNo minute/agenda-like links found in raw HTML for any tested URL.\n")
  cat("This is a strong signal for the JS-rendering hypothesis on both FACs.\n")
}

cat("===================================================================\n")