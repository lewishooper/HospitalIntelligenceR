# minutes_geraldton_docx_fetch.R
# Purpose: FAC-662-only fix for the Geraldton scrape gap diagnosed July 27, 2026
#          (see roles/minutes/MINUTES_STATE.md, "Lakeridge / Geraldton Scrape
#          Coverage Gap" section). geraldtondh.com/board-of-directors serves its
#          full 2016-2026 minutes history as plain static <a href> links, but
#          90 of 91 are .docx — the corpus pipeline is PDF-only, so every .docx
#          was silently dropped. This is a scoped, single-hospital fix, not a
#          generic crawler/fetcher rewrite (Skip's explicit call, per
#          MINUTES_STATE.md).
#
# What this script does:
#   1. Fetches the Geraldton board page.
#   2. Finds every .docx and .pdf link on it.
#   3. Downloads each file (skipping ones already on disk) into
#      roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL/.
#   4. Writes a standalone review index, minutes_index_geraldton_addition.csv,
#      matching minutes_index.csv's schema. This is NOT auto-merged into
#      minutes_index.csv — per mark-don't-delete / manual-review practice,
#      Skip reviews and appends it by hand.
#
# What this script deliberately does NOT do:
#   - No text extraction. minutes_classify.R does that (once its extraction
#     branch is added for .docx via officer::read_docx() / docx_summary() —
#     see MINUTES_STATE.md item 2, not yet built).
#   - No doc_date guessing from filename or link text. Per the project's date
#     hierarchy, a wrong date is worse than no date because it silently blocks
#     dedup against the wrong meeting. doc_date is left NA here; the corpus-wide
#     date-extraction pass populates it from document content later.
#   - No changes to core/fetcher.R or core/crawler.R. This script borrows their
#     conventions (robots check, rate limiting, retry) locally rather than
#     generalizing shared infrastructure for one hospital's file-type quirk.
#
# Run from: E:/HospitalIntelligenceR (project root)
# Output:   roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL/*.docx, *.pdf
#           roles/minutes/outputs/minutes_index_geraldton_addition.csv

rm(list = ls())

library(httr2)
library(rvest)
library(stringr)
library(dplyr)
library(purrr)

source("core/logger.R")
source("core/fetcher.R")    # reuses FETCHER_CONFIG, check_fetch_permitted(), .build_request()
source("core/registry.R")   # reuses get_hospital()
source("core/crawler.R")    # reuses .normalise_url()

init_logger(role = "minutes")

# ── Config ───────────────────────────────────────────────────────────────────
FAC          <- "662"
OUTPUT_DIR   <- "roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL"
ADDITION_CSV <- "roles/minutes/outputs/minutes_index_geraldton_addition.csv"

# ── 1. Load hospital + build seed URL ───────────────────────────────────────
hospital <- get_hospital(FAC)
hospital_name <- hospital$name

# board.minutes_url carries a #board-meetings fragment — strip it before
# fetching; fragments are a client-side concept and aren't meaningful to send
# to the server, and leaving it in risks confusing robots.txt path matching.
seed_url <- hospital$status$board$minutes_url %||% hospital$leadership_url
seed_url <- str_remove(seed_url, "#.*$")

log_info(sprintf("FAC %s (%s): fetching board page — %s", FAC, hospital_name, seed_url))

# ── 2. Fetch the board page ─────────────────────────────────────────────────
page <- fetch_html(FAC, seed_url, hospital)

if (!page$success) {
  log_error(sprintf(
    "FAC %s: could not fetch board page — %s (%s). Aborting.",
    FAC, page$skip_reason, page$error_message %||% ""
  ))
  stop(sprintf("Geraldton board page fetch failed: %s", page$skip_reason))
}

# ── 3. Extract .docx and .pdf links ─────────────────────────────────────────
nodes <- page$content |> html_elements("a[href]")

if (length(nodes) == 0) {
  stop("FAC 662: page fetched successfully but contains no <a href> links. ",
       "Page structure may have changed since the July 27, 2026 diagnosis — ",
       "hard-stopping rather than silently producing an empty addition file.")
}

hrefs      <- html_attr(nodes, "href")
link_texts <- trimws(html_text2(nodes))

urls <- map_chr(hrefs, function(h) {
  norm <- .normalise_url(h, seed_url)
  if (is.null(norm)) NA_character_ else norm
})

links <- data.frame(
  url       = urls,
  link_text = link_texts,
  stringsAsFactors = FALSE
) |>
  filter(!is.na(url)) |>
  distinct(url, .keep_all = TRUE) |>
  mutate(
    ext = case_when(
      str_detect(str_to_lower(url), "\\.docx(\\?|$)") ~ "docx",
      str_detect(str_to_lower(url), "\\.pdf(\\?|$)")  ~ "pdf",
      TRUE ~ NA_character_
    )
  ) |>
  filter(!is.na(ext))

log_info(sprintf(
  "FAC %s: found %d candidate files (%d .docx, %d .pdf)",
  FAC, nrow(links), sum(links$ext == "docx"), sum(links$ext == "pdf")
))

if (nrow(links) == 0) {
  stop("FAC 662: no .docx or .pdf links found on the board page. ",
       "This contradicts the July 27, 2026 diagnosis (90 .docx + 1 .pdf expected) — ",
       "hard-stopping for manual review rather than silently proceeding.")
}

# ── 4. Generic file downloader ──────────────────────────────────────────────
# fetcher.R's fetch_pdf() extracts text via pdftools, which we don't want here
# (extraction belongs in minutes_classify.R, once its .docx branch exists).
# This mirrors fetch_pdf()'s robots/rate-limit/retry/size-cap structure but
# just writes bytes to disk — kept local to this script, not promoted to
# core/fetcher.R, consistent with the scoped-fix decision.
download_file <- function(fac, url, hospital, local_path) {
  if (!check_fetch_permitted(hospital, url)) {
    return(list(success = FALSE, skip_reason = "robots_disallowed"))
  }
  
  Sys.sleep(FETCHER_CONFIG$rate_limit_seconds)
  
  tryCatch({
    head_resp <- request(url) |>
      req_user_agent(FETCHER_CONFIG$user_agent) |>
      req_timeout(FETCHER_CONFIG$timeout_seconds) |>
      req_method("HEAD") |>
      req_perform()
    
    content_length <- as.numeric(resp_header(head_resp, "content-length") %||% "0")
    if (content_length > FETCHER_CONFIG$max_pdf_size_bytes) {
      return(list(success = FALSE, skip_reason = "file_too_large",
                  file_size_bytes = content_length))
    }
    
    dir.create(dirname(local_path), recursive = TRUE, showWarnings = FALSE)
    
    resp <- .build_request(url) |> req_perform(path = local_path)
    
    status <- resp_status(resp)
    if (status != 200) {
      return(list(success = FALSE, skip_reason = "http_error",
                  error_message = sprintf("HTTP %d", status)))
    }
    
    list(success = TRUE, file_size_bytes = file.info(local_path)$size)
    
  }, error = function(e) {
    list(success = FALSE, skip_reason = "request_error",
         error_message = conditionMessage(e))
  })
}

# ── 5. Download loop ─────────────────────────────────────────────────────────
results <- vector("list", nrow(links))

for (i in seq_len(nrow(links))) {
  
  url       <- links$url[i]
  ext       <- links$ext[i]
  link_text <- links$link_text[i]
  
  # Filename: last path segment, URL-decoded, spaces collapsed to underscores.
  raw_name <- basename(url)
  raw_name <- utils::URLdecode(raw_name)
  raw_name <- str_replace_all(raw_name, "[[:space:]]+", "_")
  # Guard against a decoded name missing its extension (rare, but seen with
  # query-string-driven download links elsewhere in the registry).
  if (!str_detect(str_to_lower(raw_name), paste0("\\.", ext, "$"))) {
    raw_name <- paste0(raw_name, ".", ext)
  }
  
  local_path <- file.path(OUTPUT_DIR, raw_name)
  
  if (file.exists(local_path)) {
    log_info(sprintf("FAC %s: already on disk — skipping %s", FAC, raw_name))
    results[[i]] <- data.frame(
      fac           = FAC,
      hospital_name = hospital_name,
      folder_name   = basename(OUTPUT_DIR),
      filename      = raw_name,
      doc_date      = NA_character_,
      source_url    = url,
      download_date = NA_character_,
      file_size_kb  = round(file.info(local_path)$size / 1024, 1),
      status        = "already_downloaded",
      stringsAsFactors = FALSE
    )
    next
  }
  
  dl <- download_file(FAC, url, hospital, local_path)
  
  if (dl$success) {
    log_outcome(FAC, hospital_name, "success")
    results[[i]] <- data.frame(
      fac           = FAC,
      hospital_name = hospital_name,
      folder_name   = basename(OUTPUT_DIR),
      filename      = raw_name,
      doc_date      = NA_character_,
      source_url    = url,
      download_date = as.character(Sys.Date()),
      file_size_kb  = round(dl$file_size_bytes / 1024, 1),
      status        = "downloaded",
      stringsAsFactors = FALSE
    )
  } else {
    log_outcome(FAC, hospital_name, "failure",
                failure_type  = dl$skip_reason %||% "unknown",
                error_message = dl$error_message %||% "",
                url           = url)
    results[[i]] <- data.frame(
      fac           = FAC,
      hospital_name = hospital_name,
      folder_name   = basename(OUTPUT_DIR),
      filename      = raw_name,
      doc_date      = NA_character_,
      source_url    = url,
      download_date = NA_character_,
      file_size_kb  = NA_real_,
      status        = paste0("failed_", dl$skip_reason %||% "unknown"),
      stringsAsFactors = FALSE
    )
  }
}

addition_index <- bind_rows(results) |>
  mutate(fac = as.character(fac))   # FAC always character — no exceptions

# ── 6. Write review index (not auto-merged into minutes_index.csv) ─────────
write.csv(addition_index, ADDITION_CSV, row.names = FALSE)

# ── 7. Summary block ─────────────────────────────────────────────────────────
n_total     <- nrow(addition_index)
n_new       <- sum(addition_index$status == "downloaded")
n_existing  <- sum(addition_index$status == "already_downloaded")
n_failed    <- sum(str_starts(addition_index$status, "failed_"))

cat(strrep("=", 72), "\n")
cat(sprintf("  GERALDTON (FAC %s) DOCX/PDF FETCH — SUMMARY\n", FAC))
cat(strrep("=", 72), "\n")
cat(sprintf("  Links found on board page : %d (.docx + .pdf)\n", n_total))
cat(sprintf("  Newly downloaded          : %d\n", n_new))
cat(sprintf("  Already on disk           : %d\n", n_existing))
cat(sprintf("  Failed                    : %d\n", n_failed))
if (n_failed > 0) {
  cat("\n  Failure detail:\n")
  print(addition_index |> filter(str_starts(status, "failed_")) |>
          select(filename, status, source_url))
}
cat(sprintf("\n  Review index written to: %s\n", ADDITION_CSV))
cat(sprintf("  Files written to       : %s\n", OUTPUT_DIR))
cat("\n  NEXT STEP (not run by this script): manually review the addition CSV,\n")
cat("  then append to minutes_index.csv. minutes_classify.R still needs its\n")
cat("  .docx extraction branch before these documents can be classified —\n")
cat("  see MINUTES_STATE.md item 2. Confirm with Skip before proceeding.\n")
cat(strrep("=", 72), "\n")

log_run_summary()