# minutes_docx_scope_check.R
# Purpose: Scope how widespread the Geraldton file-type problem is — i.e.
#          whether other FACs' publicly listed board minutes are also only
#          available as .docx/.doc (or other non-PDF formats), which
#          .extract_links()'s is_pdf flag and downstream pipeline steps
#          would silently miss the same way Geraldton's were missed.
#
# THIS SCRIPT DOES NOT SCRAPE INTO THE CORPUS, CLASSIFY, OR WRITE TO THE
# REGISTRY. Read-only diagnostic across the registry's board minutes_url
# field. The only file written is a human-review CSV at the end.
#
# Scope: every FAC where registry board.minutes_found == 'Y' (63 FACs as of
# July 27, 2026). For each, fetches the single minutes_url page (one page
# only — NOT a full multi-depth crawl, to keep this fast and because the
# question here is "what format are the linked files," which the top-level
# listing page should already show for most sites).
#
# NOTE ON RUNTIME: fetcher.R's rate limiter pauses 2s between requests, so
# 63 FACs will take a few minutes minimum. This is expected.
#
# NOTE ON FAILURE HANDLING: unlike pipeline scripts, this diagnostic
# deliberately CONTINUES past individual per-FAC fetch failures (dead URLs,
# timeouts, etc.) rather than hard-halting — a dead URL here is itself a
# useful finding (add to the Lakeridge-style "registry URL needs updating"
# pile), not a logic error to stop the whole scan over.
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
source("core/crawler.R")   # for .extract_links() only — no crawl() used here

init_logger(role = "minutes")

.minute_pattern <- regex("minute|agenda", ignore_case = TRUE)

# Extract the file extension from a URL path, ignoring query strings.
.get_extension <- function(url) {
  path <- str_remove(url, "\\?.*$")
  ext  <- str_match(path, "\\.([A-Za-z0-9]{2,5})$")[, 2]
  if (is.na(ext)) return("no_extension")  # e.g. links to another HTML page, not a file
  tolower(ext)
}

hospitals <- load_registry()

target_hospitals <- keep(hospitals, function(h) {
  identical(h$status$board$minutes_found, "Y") && !is.null(h$status$board$minutes_url)
})

log_info(sprintf("Scanning %d FACs with board.minutes_found == 'Y'", length(target_hospitals)))

scan_one <- function(hospital) {

  fac <- as.character(hospital$FAC)
  url <- str_remove(hospital$status$board$minutes_url, "#.*$")  # strip fragment, same as crawler.R normalisation

  result <- tryCatch(
    fetch_html(fac, url, hospital),
    error = function(e) list(success = FALSE, skip_reason = "unhandled_error",
                              error_message = conditionMessage(e))
  )

  if (!isTRUE(result$success)) {
    return(data.frame(
      fac = fac, url_tested = url, fetch_success = FALSE,
      skip_reason = result$skip_reason %||% NA_character_,
      n_minute_links = NA_integer_, n_pdf = NA_integer_,
      n_docx = NA_integer_, n_doc = NA_integer_, n_other_ext = NA_integer_,
      other_ext_list = NA_character_
    ))
  }

  links <- .extract_links(result$content, url)
  minute_like <- links[str_detect(paste(links$url, links$link_text), .minute_pattern), ]

  if (nrow(minute_like) == 0) {
    return(data.frame(
      fac = fac, url_tested = url, fetch_success = TRUE,
      skip_reason = "no_minute_like_links_found",
      n_minute_links = 0L, n_pdf = 0L, n_docx = 0L, n_doc = 0L, n_other_ext = 0L,
      other_ext_list = NA_character_
    ))
  }

  exts <- map_chr(minute_like$url, .get_extension)

  n_pdf   <- sum(exts == "pdf")
  n_docx  <- sum(exts == "docx")
  n_doc   <- sum(exts == "doc")
  other_mask <- !exts %in% c("pdf", "docx", "doc")
  n_other   <- sum(other_mask)
  other_list <- if (n_other > 0) paste(sort(unique(exts[other_mask])), collapse = ";") else NA_character_

  data.frame(
    fac = fac, url_tested = url, fetch_success = TRUE, skip_reason = NA_character_,
    n_minute_links = nrow(minute_like), n_pdf = n_pdf, n_docx = n_docx, n_doc = n_doc,
    n_other_ext = n_other, other_ext_list = other_list
  )
}

scan_results <- bind_rows(lapply(target_hospitals, scan_one))

# ── Flag which FACs are PDF-dominant vs docx/other-dominant ────────────────

scan_results <- scan_results |>
  mutate(
    format_flag = case_when(
      !fetch_success ~ "fetch_failed",
      n_minute_links == 0 ~ "no_links_found",
      n_docx > 0 | n_doc > 0 ~ "has_docx_or_doc",
      n_other_ext > 0 & n_pdf == 0 ~ "other_nonpdf_only",
      TRUE ~ "pdf_only"
    )
  )

# ── Report ───────────────────────────────────────────────────────────────────

cat("\n===================================================================\n")
cat("REGISTRY-WIDE MINUTES FILE-FORMAT SCOPE CHECK\n")
cat("===================================================================\n\n")

cat(sprintf("FACs scanned: %d\n\n", nrow(scan_results)))

cat("Format flag counts:\n")
print(as.data.frame(scan_results |> count(format_flag, name = "n_facs")), row.names = FALSE)

cat("\nFACs with any non-PDF minutes format found (needs review):\n")
flagged <- scan_results |> filter(format_flag %in% c("has_docx_or_doc", "other_nonpdf_only"))
print(as.data.frame(flagged |> select(fac, n_minute_links, n_pdf, n_docx, n_doc, n_other_ext, other_ext_list)),
      row.names = FALSE)

cat("\nFACs where the fetch itself failed (dead/broken minutes_url — separate\n")
cat("issue from file format, but worth its own follow-up list):\n")
dead <- scan_results |> filter(format_flag == "fetch_failed")
print(as.data.frame(dead |> select(fac, url_tested, skip_reason)), row.names = FALSE)

cat("\nFACs where the page fetched fine but no minute/agenda-like links were\n")
cat("found at all (could be JS-rendered, could be a genuinely different page\n")
cat("structure — worth a manual look, not necessarily a format issue):\n")
no_links <- scan_results |> filter(format_flag == "no_links_found")
print(as.data.frame(no_links |> select(fac, url_tested)), row.names = FALSE)

review_path <- "analysis/data/minutes_docx_scope_check_review.csv"
write.csv(scan_results, review_path, row.names = FALSE)
cat(sprintf("\nFull results written to: %s (human-review CSV — do not open in Excel)\n", review_path))
cat("===================================================================\n")
