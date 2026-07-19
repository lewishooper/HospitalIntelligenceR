# minutes_analytical_master.R
# Builds the analytical spine for the minutes role.
# Core columns: fac, filename, meeting_date, full_text, corpus, tier, local_path.
# Registry join (MOHMasterName, type) is a separate downstream step.

setwd("E:/HospitalIntelligenceR")
library(dplyr)

IN  <- "roles/minutes/outputs/minutes_dedup_final.rds"
OUT <- "roles/minutes/outputs/minutes_analytical_master.rds"

d <- readRDS(IN)
stopifnot(nrow(d) == 3386)

master <- d %>%
  transmute(
    fac          = as.character(fac),
    filename     = coalesce(filename, legacy_filename),
    meeting_date = meeting_date,
    corpus       = corpus,
    tier         = tier,
    local_path   = local_path,
    full_text    = full_text
  ) %>%
  arrange(fac, meeting_date)

# --- assertions -------------------------------------------------------------
# local_path and tier are deliberately NOT asserted non-NA:
# local_path is current-only by design; tier is reported below, not assumed.
stopifnot(nrow(master) == nrow(d))
stopifnot(is.character(master$fac))
stopifnot(inherits(master$meeting_date, "Date"))
stopifnot(!any(is.na(master$fac)))
stopifnot(!any(is.na(master$filename)))
stopifnot(!any(is.na(master$meeting_date)))
stopifnot(!any(is.na(master$full_text)))
stopifnot(all(master$corpus %in% c("legacy", "current")))

saveRDS(master, OUT)

# --- run summary ------------------------------------------------------------
fac_legacy  <- sort(unique(master$fac[master$corpus == "legacy"]))
fac_current <- sort(unique(master$fac[master$corpus == "current"]))
legacy_only <- setdiff(fac_legacy, fac_current)

dupe_keys <- master %>% count(fac, filename) %>% filter(n > 1)

cat("\n=========== minutes_analytical_master ===========\n")
cat(sprintf("Rows: %d   Columns: %d\n", nrow(master), ncol(master)))
cat(sprintf("Written to: %s\n\n", OUT))

cat("Corpus split:\n"); print(table(master$corpus))

cat("\nTier by corpus (NA shown):\n")
print(table(master$corpus, master$tier, useNA = "ifany"))

cat("\nlocal_path populated by corpus:\n")
print(table(master$corpus, ifelse(is.na(master$local_path), "NA", "present")))

cat(sprintf("\nDistinct FAC: %d   (legacy %d, current %d, both %d)\n",
            n_distinct(master$fac), length(fac_legacy), length(fac_current),
            length(intersect(fac_legacy, fac_current))))

cat(sprintf("\nDate range: %s to %s\n",
            format(min(master$meeting_date)), format(max(master$meeting_date))))

cat(sprintf("\nLEGACY-ONLY FAC (%d) — registry-match candidates:\n", length(legacy_only)))
print(d %>% filter(fac %in% legacy_only) %>%
        group_by(fac) %>%
        summarise(label   = first(na.omit(legacy_hospital_label)),
                  n_docs  = n(),
                  first   = min(meeting_date),
                  last    = max(meeting_date),
                  .groups = "drop") %>%
        arrange(fac) %>% as.data.frame())

cat(sprintf("\nDuplicate fac+filename keys: %d\n", nrow(dupe_keys)))
if (nrow(dupe_keys) > 0) print(as.data.frame(dupe_keys))
cat("=================================================\n")