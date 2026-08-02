# minutes_geraldton_ocr_fix.R
# Purpose: One-off OCR pass for FAC 662's september-15-2020-bod-minutes.pdf —
#          confirmed by Skip's manual review (July 28, 2026) to be genuine
#          minutes that pdftools::pdf_text() returned as empty (image-only
#          scan), which the classifier correctly flagged as "needs_ocr".
#
# Reuses the project's existing OCR pattern from
# minutes_extract_minutesonly.R (pdftools::pdf_convert() -> PNG @ 300 DPI ->
# tesseract::ocr()) rather than introducing a new approach. Scoped to this
# single file — not a batch OCR pipeline, per "manual review faster than
# automation at small document counts" (this is a count of one).
#
# The structural detection functions below are duplicated from
# minutes_classify.R rather than sourced, because minutes_classify.R runs a
# full rm(list=ls()) + corpus-wide loop top to bottom and isn't built to be
# sourced for a single function. Duplication is deliberate and scoped to this
# one-off script; if a second OCR-fix case arises, that's the trigger to
# factor detection logic into its own sourceable file instead of duplicating
# a third time.
#
# Run from: E:/HospitalIntelligenceR (project root)
# Input:    roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL/
#             september-15-2020-bod-minutes.pdf
#           roles/minutes/outputs/minutes_corpus_audit_geraldton_review_corrected.csv
# Output:   roles/minutes/outputs/minutes_corpus_audit_geraldton_resolved.csv

rm(list = ls())

library(dplyr)
library(stringr)
library(pdftools)
library(tesseract)

source("core/logger.R")
init_logger(role = "minutes")

# ── Config ───────────────────────────────────────────────────────────────────
TARGET_FAC      <- "662"
TARGET_FILENAME <- "september-15-2020-bod-minutes.pdf"
TARGET_PATH     <- file.path(
  "roles/minutes/outputs/extracted/662_GERALDTON_DISTRICT_HOSPITAL",
  TARGET_FILENAME
)
CORRECTED_FILE  <- "roles/minutes/outputs/minutes_corpus_audit_geraldton_review_corrected.csv"
RESOLVED_FILE   <- "roles/minutes/outputs/minutes_corpus_audit_geraldton_resolved.csv"
OCR_DPI         <- 300L
THIN_THRESHOLD  <- 100L

if (!file.exists(TARGET_PATH)) {
  stop(sprintf("Target file not found: %s", TARGET_PATH))
}

# ── 1. OCR extraction (identical pattern to minutes_extract_minutesonly.R) ──
extract_pages_ocr <- function(pdf_path, dpi = OCR_DPI) {
  eng <- tesseract::tesseract("eng")
  tryCatch({
    images <- pdftools::pdf_convert(pdf_path, format = "png", dpi = dpi, verbose = FALSE)
    on.exit(unlink(images), add = TRUE)
    unlist(lapply(images, function(img_path) tesseract::ocr(img_path, engine = eng)))
  }, error = function(e) {
    log_warning(sprintf("OCR failed for %s — %s", basename(pdf_path), conditionMessage(e)))
    character(0)
  })
}

log_info(sprintf("Running OCR on %s (this can take a minute or two)...", TARGET_FILENAME))
pages <- extract_pages_ocr(TARGET_PATH)

if (length(pages) == 0) {
  stop("OCR produced no text at all — needs manual inspection before proceeding ",
       "(check the PDF isn't corrupted, and that tesseract's 'eng' language data is installed).")
}

text_raw   <- paste(pages, collapse = "\n\n")
text_clean <- str_squish(text_raw)
word_count <- str_count(text_clean, "\\S+")

log_info(sprintf("OCR complete — %d pages, %d words extracted", length(pages), word_count))

# ── 2. Structural detection (duplicated from minutes_classify.R — see header) ─
detect_header <- function(text) {
  head_text <- str_sub(text, 1, 1500)
  str_detect(str_to_lower(head_text), paste0(
    "minutes of|", "board of directors|", "board meeting|", "open session|",
    "meeting of the board|", "regular meeting|", "special meeting|",
    "annual meeting|", "annual general meeting"
  ))
}

detect_attendance <- function(text) {
  att_text <- str_sub(text, 1, nchar(text) * 0.40)
  str_detect(str_to_lower(att_text), paste0(
    "members present|", "board members present|", "directors present|",
    "in attendance|", "also in attendance|", "regrets:|", "regrets /|",
    "quorum (confirmed|declared|established|achieved)|",
    "quorum was established|", "there was a quorum|", "confirmed that there was|",
    "\\bpresent:|", "\\bpresent\\b|", "\\bregrets\\b|", "staff present|",
    "anson general hospital|", "bingham memorial hospital|", "lady minto hospital"
  ))
}

detect_motions <- function(text) {
  str_detect(str_to_lower(text), paste0(
    "moved by|", "seconded by|", "\\bcarried\\b|", "\\bdefeated\\b|",
    "be it resolved|", "resolved that|", "motion (that|to)|",
    "\\bmotion:\\b|", "it was moved"
  ))
}

detect_consent_agenda <- function(text) {
  str_detect(str_to_lower(text), paste0(
    "consent agenda|", "items for approval|", "consent items|",
    "items on consent|", "approve.{1,30}consent"
  ))
}

detect_report_lead <- function(text) {
  head_text <- str_to_lower(str_sub(text, 1, 1500))
  str_detect(head_text, paste0(
    "ceo report|", "chief executive officer report|",
    "president.{1,10}ceo report|", "committee report|",
    "financial statements|", "quality improvement plan|", "annual report"
  ))
}

extract_meeting_type <- function(text) {
  head_text  <- str_to_lower(str_sub(text, 1, 1500))
  title_text <- str_to_lower(str_sub(text, 1, 300))
  if (str_detect(head_text, "annual general meeting|agm|annual meeting of")) return("annual")
  if (str_detect(head_text, "special meeting|called meeting"))                return("special")
  if (str_detect(head_text, "regular meeting|regular board"))                 return("regular")
  in_camera_signal    <- str_detect(title_text, "in[- ]camera|closed session")
  open_session_signal <- str_detect(title_text, "open session|public session")
  if (in_camera_signal && !open_session_signal) return("in_camera")
  return("unknown")
}

hdr  <- detect_header(text_clean)
att  <- detect_attendance(text_clean)
mot  <- detect_motions(text_clean)
cons <- detect_consent_agenda(text_clean)
rep  <- detect_report_lead(text_clean)
mtyp <- extract_meeting_type(text_clean)

if (!hdr && !att && !mot && rep) {
  doc_class <- "report"; corpus_include <- FALSE
} else if (hdr && att && mot && rep) {
  doc_class <- "mixed"; corpus_include <- TRUE
} else if (hdr && att && mot) {
  doc_class <- "minutes"; corpus_include <- TRUE
} else if (hdr && att && !mot) {
  doc_class <- "summary_minutes"; corpus_include <- TRUE
} else if (hdr && !att && !mot) {
  doc_class <- "agenda"; corpus_include <- FALSE
} else {
  doc_class <- "other"; corpus_include <- FALSE
}

log_info(sprintf("Post-OCR classification: doc_class = %s, corpus_include = %s",
                 doc_class, corpus_include))

if (doc_class %in% c("agenda", "other", "report")) {
  log_warning(sprintf(
    "Post-OCR classification came back '%s', not 'minutes' as Skip's manual review expected — flagging for a second look rather than silently accepting.",
    doc_class
  ))
}

# ── 3. Fold result into the corrected review file ───────────────────────────
if (!file.exists(CORRECTED_FILE)) {
  stop(sprintf(
    "Corrected review file not found: %s — run minutes_geraldton_manual_corrections.R first.",
    CORRECTED_FILE
  ))
}

corrected <- read.csv(CORRECTED_FILE, stringsAsFactors = FALSE) |>
  mutate(fac = as.character(fac))

target_row <- which(corrected$fac == TARGET_FAC & corrected$filename == TARGET_FILENAME)
if (length(target_row) != 1) {
  stop(sprintf(
    "Expected exactly one matching row for %s in %s, found %d.",
    TARGET_FILENAME, CORRECTED_FILE, length(target_row)
  ))
}

qa <- character(0)
if (word_count < THIN_THRESHOLD) qa <- c(qa, "thin")
qa <- c(qa, "ocr_recovered")

corrected$word_count[target_row]         <- word_count
corrected$doc_class[target_row]          <- doc_class
corrected$corpus_include[target_row]     <- corpus_include
corrected$has_header[target_row]         <- hdr
corrected$has_attendance[target_row]     <- att
corrected$has_motions[target_row]        <- mot
corrected$has_consent_agenda[target_row] <- cons
corrected$meeting_type[target_row]       <- mtyp
corrected$is_thin[target_row]            <- word_count < THIN_THRESHOLD
corrected$qa_flags[target_row]           <- paste(qa, collapse = "; ")
if ("manual_override" %in% names(corrected)) {
  corrected$manual_override[target_row] <- FALSE
}
if ("override_reason" %in% names(corrected)) {
  corrected$override_reason[target_row] <- ""
}

write.csv(corrected, RESOLVED_FILE, row.names = FALSE)

# ── 4. Summary ────────────────────────────────────────────────────────────
cat(strrep("=", 72), "\n")
cat("  GERALDTON OCR FIX — SUMMARY\n")
cat(strrep("=", 72), "\n")
cat(sprintf("  File          : %s\n", TARGET_FILENAME))
cat(sprintf("  Pages OCR'd   : %d\n", length(pages)))
cat(sprintf("  Word count    : %d\n", word_count))
cat(sprintf("  doc_class     : %s\n", doc_class))
cat(sprintf("  corpus_include: %s\n", corpus_include))
cat(sprintf("\n  Resolved file written to: %s\n", RESOLVED_FILE))
cat("\n  All 93 Geraldton documents are now resolved in this file:\n")
print(corrected |> count(doc_class, corpus_include) |> arrange(desc(n)))
cat(strrep("=", 72), "\n")

log_run_summary()