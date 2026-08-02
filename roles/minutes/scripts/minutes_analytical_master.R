# minutes_analytical_master.R
# Builds the analytical spine for the minutes role.
#
# Core:     fac, filename, meeting_date, full_text, corpus, tier, local_path
# Registry: MOHMasterName, type (MOH vocabulary), type_group (derived, 4-group)

rm(list = ls())

setwd("E:/HospitalIntelligenceR")
library(dplyr)
library(yaml)

IN       <- "roles/minutes/outputs/minutes_dedup_final.rds"
REGISTRY <- "E:/HospitalIntelligenceR/registry/hospital_registry.yaml"
OUT      <- "roles/minutes/outputs/minutes_analytical_master.rds"

# --- 1. core columns --------------------------------------------------------
d <- readRDS(IN)

# No pinned row count here — the corpus grows (Kingston, Geraldton, Lakeridge,
# etc.) and a hardcoded number goes stale the moment it does. The real guard
# is a non-empty read; the actual count is logged below for the record.
stopifnot(nrow(d) > 0)
cat(sprintf("Source rows (minutes_dedup_final.rds): %d\n", nrow(d)))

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

# --- Kingston (FAC 978) corpus-tag patch ------------------------------------
# The Kingston incorporation added 34 current-side documents without
# populating `corpus`. Confirmed via diagnostic (Aug 1, 2026): all NA-corpus
# rows are FAC 978, and those documents are current-side per PROJECT_STATE.md.
# Patched narrowly here rather than loosening the check below — root cause
# belongs in the Kingston merge script, not here, but this keeps the master
# build unblocked in the meantime. Hard-halts if NA corpus ever shows up on
# any FAC other than 978, so this can't silently swallow an unrelated gap.
na_corpus_facs <- unique(core$fac[is.na(core$corpus)])
if (!all(na_corpus_facs %in% "978")) {
  stop(sprintf(
    "NA corpus found for FAC(s) other than the known Kingston gap (978): %s. This patch only covers 978 — investigate before patching further.",
    paste(setdiff(na_corpus_facs, "978"), collapse = ", ")
  ))
}
core <- core %>%
  mutate(corpus = if_else(fac == "978" & is.na(corpus), "current", corpus))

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