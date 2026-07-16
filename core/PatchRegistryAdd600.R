# patch_registry_add_600.R
# One-time registry patch: add FAC 600 (Atikokan General Hospital).
#
# WHY: FAC 600 appears in the legacy corpus (29 documents) but is absent from the
# registry, so the legacy staging join left hospital_name as NA. The hospital no
# longer publishes board minutes — which is exactly why it never entered the
# current corpus and was never added to the registry. It still needs a registry
# entry: FAC is the universal primary key, and every FAC carrying data must
# resolve.
#
# NOT A DUPLICATE CASE. The other unmatched FAC (995) is a different problem
# entirely — 995 is a legacy DATA ERROR for FAC 981 (Chatham-Kent Health
# Alliance, already in the registry). That is corrected in minutes_legacy_stage.R
# via LEGACY_FAC_CORRECTIONS, not here. Do not add 995 to the registry.
#
# ⚠ BEFORE RUNNING: CLOSE hospital_registry.yaml IN RSTUDIO.
#   RStudio holds the file in memory and will overwrite disk changes if prompted
#   to reload and answered "No". This is a standing project trap.
#
# Writes a timestamped backup before touching the registry.
#
# Run from: E:/HospitalIntelligenceR (project root)

rm(list = ls())

library(yaml)
library(purrr)
library(dplyr)

source("core/logger.R")
init_logger(role = "minutes")

REGISTRY_PATH <- "registry/hospital_registry.yaml"
BACKUP_PATH   <- sprintf("registry/hospital_registry_backup_%s.yaml",
                         format(Sys.time(), "%Y%m%d_%H%M%S"))

NEW_FAC  <- "600"
NEW_NAME <- "ATIKOKAN GENERAL HOSPITAL"

# ⚠ CONFIRM BEFORE RUNNING: hospital_type is set from the size/profile of the
# facility. Atikokan is a small northwestern Ontario hospital, so "Small Hospital"
# is near-certain — but this is an assumption, not a lookup. If the legacy
# FacilityType field said otherwise, change this line.
NEW_TYPE <- "Small Hospital"

stopifnot(file.exists(REGISTRY_PATH))

# --- BACKUP FIRST ---------------------------------------------------------
file.copy(REGISTRY_PATH, BACKUP_PATH, overwrite = FALSE)
log_info(sprintf("Registry backed up to: %s", BACKUP_PATH))

hospitals <- yaml.load_file(REGISTRY_PATH)$hospitals
log_info(sprintf("Registry loaded: %d hospitals", length(hospitals)))

# --- GUARD: do not double-add ---------------------------------------------
existing <- map_chr(hospitals, function(h) as.character(h$FAC))
if (NEW_FAC %in% existing) {
  log_warning(sprintf("FAC %s is ALREADY in the registry — nothing to do. Exiting without writing.", NEW_FAC))
  cat(sprintf("\nFAC %s already present. No change made.\n", NEW_FAC))
  cat("(The backup just written is harmless and can be deleted.)\n")
} else {
  
  # --- BUILD THE ENTRY ----------------------------------------------------
  # Schema mirrors the existing entries exactly. Board block records that minutes
  # were once published but no longer are — this is WHY the hospital is legacy-only.
  new_entry <- list(
    FAC                = NEW_FAC,
    name               = NEW_NAME,
    hospital_type      = NEW_TYPE,
    base_url           = "",
    base_url_validated = FALSE,
    robots_allowed     = FALSE,
    last_validated     = as.character(Sys.Date()),
    leadership_url     = "",
    notes              = "Added from legacy corpus. No longer publishes board minutes; present in legacy data only. base_url and leadership_url need validation.",
    status = list(
      strategy = list(
        last_search_date     = "",
        content_url          = "",
        content_type         = "",
        local_folder         = "",
        local_filename       = "",
        last_extraction_date = "",
        extraction_status    = "pending",
        manual_override      = FALSE,
        override_reason      = "",
        needs_review         = TRUE
      ),
      foundational = list(
        last_extraction_date = "",
        extraction_status    = "pending",
        manual_override      = FALSE,
        override_reason      = "",
        needs_review         = TRUE
      ),
      executives = list(
        last_extraction_date = "",
        extraction_status    = "pending",
        manual_override      = FALSE,
        override_reason      = "",
        needs_review         = TRUE
      ),
      board = list(
        minutes_found        = "N",
        minutes_url          = "",
        access_flag          = "withdrawn",
        last_extraction_date = "",
        extraction_status    = "legacy_only",
        manual_override      = FALSE,
        override_reason      = "Hospital previously published board minutes but no longer does. Legacy corpus holds 29 documents.",
        needs_review         = TRUE
      )
    )
  )
  
  # --- INSERT IN FAC ORDER ------------------------------------------------
  hospitals[[length(hospitals) + 1]] <- new_entry
  ord <- order(map_chr(hospitals, function(h) as.character(h$FAC)))
  hospitals <- hospitals[ord]
  
  write_yaml(list(hospitals = hospitals), REGISTRY_PATH)
  log_info(sprintf("FAC %s (%s) added. Registry now holds %d hospitals.",
                   NEW_FAC, NEW_NAME, length(hospitals)))
  
  cat("\n══════ REGISTRY PATCH ══════\n")
  cat(sprintf("Added FAC %s — %s (%s)\n", NEW_FAC, NEW_NAME, NEW_TYPE))
  cat(sprintf("Registry now holds %d hospitals.\n", length(hospitals)))
  cat(sprintf("Backup: %s\n", BACKUP_PATH))
  cat("\nFlagged needs_review = TRUE on all role blocks: base_url, leadership_url,\n")
  cat("and hospital_type all need confirmation.\n")
}

cat("\nNext: re-run minutes_legacy_stage.R (which also corrects FAC 995 -> 981).\n")