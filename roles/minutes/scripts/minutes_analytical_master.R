# minutes_analytical_master.R
# Builds the analytical spine for the minutes role.
#
# Core:     fac, filename, meeting_date, full_text, corpus, tier, local_path
# Registry: MOHMasterName, type (MOH vocabulary), type_group (derived, 4-group)

setwd("E:/HospitalIntelligenceR")
library(dplyr)
library(yaml)

IN       <- "roles/minutes/outputs/minutes_dedup_final.rds"
REGISTRY <- "E:/HospitalIntelligenceR/registry/hospital_registry.yaml"
OUT      <- "roles/minutes/outputs/minutes_analytical_master.rds"

# --- 1. core columns --------------------------------------------------------
d <- readRDS(IN)
stopifnot(nrow(d) == 3386)

core <- d %>%
  transmute(
    fac          = as.character(fac),
    filename     = coalesce(filename, legacy_filename),
    meeting_date = meeting_date,
    corpus       = corpus,
    tier         = tier,
    local_path   = local_path,
    full_text    = full_text
  )

stopifnot(!any(is.na(core$fac)), !any(is.na(core$filename)))
stopifnot(!any(is.na(core$meeting_date)), !any(is.na(core$full_text)))
stopifnot(inherits(core$meeting_date, "Date"))
stopifnot(all(core$corpus %in% c("legacy", "current")))

# --- 2. registry lookup -----------------------------------------------------
reg_raw <- yaml::read_yaml(REGISTRY)

reg <- bind_rows(lapply(reg_raw$hospitals, function(h) {
  data.frame(
    fac           = trimws(as.character(h$FAC)),
    MOHMasterName = trimws(as.character(h$name)),
    type          = trimws(as.character(h$hospital_type)),
    stringsAsFactors = FALSE
  )
}))

stopifnot(!any(duplicated(reg$fac)))

# --- 3. type_group derivation ----------------------------------------------
# Explicit map. An unrecognised MOH type halts the build — no silent fallback.
TYPE_MAP <- c(
  "Teaching Hospital"                 = "Teaching",
  "Large Community Hospital"          = "Community-Large",
  "Small Hospital"                    = "Community-Small",
  "Chronic/Rehab Hospital"            = "Specialty",
  "Specialty Mental Health Hospital"  = "Specialty"
)

unmapped <- setdiff(unique(reg$type), names(TYPE_MAP))
if (length(unmapped) > 0) {
  stop("Unmapped hospital_type value(s) in registry: ",
       paste(unmapped, collapse = " | "))
}

reg$type_group <- unname(TYPE_MAP[reg$type])

# --- 4. join ----------------------------------------------------------------
master <- core %>%
  left_join(reg, by = "fac") %>%
  select(fac, MOHMasterName, type, type_group,
         filename, meeting_date, corpus, tier, local_path, full_text) %>%
  arrange(fac, meeting_date)

stopifnot(nrow(master) == nrow(core))   # join must not fan out
stopifnot(!any(duplicated(master[c("fac", "filename")])))

saveRDS(master, OUT)

# --- run summary ------------------------------------------------------------
unmatched <- master %>%
  filter(is.na(MOHMasterName)) %>%
  group_by(fac) %>%
  summarise(n_docs = n(), first = min(meeting_date),
            last = max(meeting_date), .groups = "drop")

cat("\n=========== minutes_analytical_master ===========\n")
cat(sprintf("Rows: %d   Columns: %d\n", nrow(master), ncol(master)))
cat(sprintf("Written to: %s\n\n", OUT))

cat(sprintf("Registry entries: %d   Corpus FACs: %d   Coverage: %.1f%%\n",
            nrow(reg), n_distinct(master$fac),
            100 * n_distinct(master$fac) / nrow(reg)))

cat("\nDocuments by type_group:\n")
print(table(master$type_group, useNA = "ifany"))

cat("\nDocuments by MOH type:\n")
print(table(master$type, useNA = "ifany"))

cat("\nHospitals by type_group (corpus vs registry):\n")
print(full_join(
  master %>% distinct(fac, type_group) %>% count(type_group, name = "in_corpus"),
  reg %>% count(type_group, name = "in_registry"),
  by = "type_group"
) %>% as.data.frame())

cat(sprintf("\nUNMATCHED FAC — no registry entry (%d FACs, %d docs):\n",
            nrow(unmatched), sum(unmatched$n_docs)))
if (nrow(unmatched) > 0) print(as.data.frame(unmatched)) else cat("  none\n")
cat("=================================================\n")