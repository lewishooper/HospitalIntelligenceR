# minutes_analytical_master.R
# Builds the analytical spine for the minutes role: ONE ROW PER UNIQUE BOARD
# MEETING RECORD. Shared-board duplicate copies are removed here, at the
# master, so no downstream script has to remember to filter them.
#
# REVISED December 2, 2026 — shared-board marking folded in.
#   Previously two files: minutes_analytical_master.rds (all documents) and
#   minutes_analytical_master_gov_v2.rds (built by minutes_partnership_dedup_mark.R,
#   adding partnership flag columns). Decision (Skip, Dec 2): one master, unique
#   minutes only, with a shared-board column. minutes_partnership_dedup_mark.R
#   and minutes_analytical_master_gov_v2.rds are SUPERSEDED by this script —
#   mark them deprecated in docs; do not delete (mark-don't-delete).
#
# OUTPUTS
#   minutes_analytical_master.rds         Unique minutes. Every analysis reads this.
#   minutes_analytical_master_marked.rds  Every document (audit trail), including
#                                         shared-board copies set aside, with
#                                         exclusion_reason. Same pattern as
#                                         minutes_dedup_final / _marked.
#
# SHARED-BOARD LOGIC (unchanged from minutes_partnership_dedup_mark.R, July 27)
#   A shared board = one board producing one minute record filed under >1 FAC.
#   Only rows with confidence == "confirmed" in governance_membership.csv count.
#   1. Date window first: a document outside the group's valid_from/valid_to is
#      never treated as shared (e.g. GG_003 before 2017-01-01).
#   2. Within the window, a meeting_date is "shared" only if >1 member FAC filed
#      a document for it. A date only one member filed is standalone and kept
#      (e.g. Almonte 597's local minutes).
#   3. On a shared date, the copy filed under the group's lead FAC
#      (minutes_filed_under) is kept; the other members' copies are set aside.
#   4. Shared date with the lead FAC's copy absent -> kept, flagged for manual
#      review. Ambiguous cases are never silently dropped.
#
# NEW COLUMNS IN THE MASTER
#   shared_board_group       group_id (e.g. "GG_003") when the document falls
#                            inside a confirmed group's date window; NA otherwise.
#   shared_board_facs        On a shared meeting: every FAC that filed it,
#                            ";"-separated (e.g. "638;685;723"). Lets a
#                            hospital-level coverage question still be answered
#                            from the master. NA when not shared.
#   partnership_dedup_status Detailed status, carried for transparency.
#
# DATE OVERRIDES (added Dec 3, 2026): analysis/data/minutes_date_overrides.csv
# (fac, filename, corrected_date, reason) is applied on every build, before the
# shared-board step, so a corrected date can surface a hidden shared-board
# duplicate. date_overridden (logical) is kept in the _marked file only.
#
# DRY_RUN = TRUE builds and checks everything and prints the summary, but
# writes nothing. Set FALSE to write. The existing master is backed up first.
#
# Core:     fac, filename, meeting_date, full_text, corpus, tier, local_path
# Registry: MOHMasterName, type (MOH vocabulary), type_group (derived, 4-group)

rm(list = ls())

setwd("E:/HospitalIntelligenceR")
library(dplyr)
library(readr)
library(yaml)

DRY_RUN <- TRUE

IN              <- "roles/minutes/outputs/minutes_dedup_final.rds"
REGISTRY        <- "E:/HospitalIntelligenceR/registry/hospital_registry.yaml"
MEMBERSHIP_FILE <- "analysis/data/governance_membership.csv"
OVERRIDES_FILE  <- "analysis/data/minutes_date_overrides.csv"
OUT            <- "roles/minutes/outputs/minutes_analytical_master.rds"
OUT_MARKED      <- "roles/minutes/outputs/minutes_analytical_master_marked.rds"
BACKUP          <- sprintf("roles/minutes/outputs/minutes_analytical_master_pre_sharedboard_%s.rds",
                           format(Sys.Date(), "%Y%m%d"))

# July 27, 2026 result on the old 3,386-row base. Printed for COMPARISON ONLY —
# not a guard. Differences are reported, not enforced.
PRIOR_EXCLUDED_BY_GROUP <- c(GG_002 = 18L, GG_003 = 184L, GG_006 = 18L,
                             GG_011 = 27L, GG_012 = 13L)
# Dec 3, 2026: expect GG_011 = 28 (+1) once the FAC 889 March 25, 2026 date
# override is in minutes_date_overrides.csv — the 709 copy becomes a shared
# duplicate. Any other difference needs review.

show <- function(df) print(as.data.frame(df), row.names = FALSE)

stopifnot(file.exists(IN), file.exists(REGISTRY), file.exists(MEMBERSHIP_FILE),
          file.exists(OVERRIDES_FILE))


# --- 1. core columns --------------------------------------------------------
d <- readRDS(IN)

# No pinned row count — the corpus grows. Non-empty read is the guard; the
# actual count is logged.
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
# populating `corpus`. Patched narrowly here; root cause belongs upstream.
# Hard-halts if NA corpus shows up on any FAC other than 978.
na_corpus_facs <- unique(core$fac[is.na(core$corpus)])
if (!all(na_corpus_facs %in% "978")) {
  stop(sprintf(
    "NA corpus found for FAC(s) other than the known Kingston gap (978): %s. This patch only covers 978 — investigate before patching further.",
    paste(setdiff(na_corpus_facs, "978"), collapse = ", ")
  ))
}
core <- core %>%
  mutate(corpus = if_else(fac == "978" & is.na(corpus), "current", corpus))

# --- Manual date overrides ----------------------------------------------------
# analysis/data/minutes_date_overrides.csv is applied on EVERY build, so a date
# correction is a standing input, not a one-off patch script. Overrides already
# baked into minutes_dedup_final.rds (e.g. Geraldton) re-apply harmlessly.
# An override whose document is not in this file (e.g. one dropped at dedup) is
# reported, not an error. An override matching more than one document halts.
overrides <- read_csv(OVERRIDES_FILE,
                      col_types = cols(fac = col_character(), filename = col_character(),
                                       corrected_date = col_date(format = ""),
                                       reason = col_character()),
                      show_col_types = FALSE)
stopifnot(!any(is.na(overrides$fac)), !any(is.na(overrides$filename)),
          !any(is.na(overrides$corrected_date)))
if (any(duplicated(overrides[c("fac", "filename")]))) {
  stop("minutes_date_overrides.csv has more than one row for the same fac + filename.")
}

ov_match <- core %>%
  mutate(.i = row_number()) %>%
  inner_join(overrides, by = c("fac", "filename"))
if (any(duplicated(ov_match[c("fac", "filename")]))) {
  stop("An override matches more than one document — fac + filename is not unique in the source.")
}
ov_unmatched <- overrides %>% anti_join(core, by = c("fac", "filename"))
ov_changed   <- ov_match %>% filter(meeting_date != corrected_date)

core$date_overridden <- FALSE
core$meeting_date[ov_match$.i]    <- ov_match$corrected_date
core$date_overridden[ov_match$.i] <- TRUE

cat(sprintf("\nDate overrides: %d in file, %d matched, %d changed a date this build, %d not in source\n",
            nrow(overrides), nrow(ov_match), nrow(ov_changed), nrow(ov_unmatched)))
if (nrow(ov_changed) > 0) {
  print(as.data.frame(ov_changed %>% select(fac, filename, was = meeting_date, now = corrected_date)),
        row.names = FALSE)
}
if (nrow(ov_unmatched) > 0) {
  cat("Overrides with no matching document in minutes_dedup_final.rds:\n")
  print(as.data.frame(ov_unmatched %>% select(fac, filename, corrected_date)), row.names = FALSE)
}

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
full <- core %>%
  left_join(reg, by = "fac") %>%
  select(fac, MOHMasterName, type, type_group,
         filename, meeting_date, date_overridden, corpus, tier, local_path, full_text) %>%
  arrange(fac, meeting_date) %>%
  mutate(.row_id = row_number())   # stable key for the shared-board join below

stopifnot(nrow(full) == nrow(core))   # join must not fan out
stopifnot(!any(duplicated(full[c("fac", "filename")])))
n_all <- nrow(full)


# --- 5. shared-board membership --------------------------------------------
membership_raw <- read_csv(
  MEMBERSHIP_FILE,
  col_types = cols(
    fac                 = col_character(),
    group_id            = col_character(),
    group_label         = col_character(),
    registry_name       = col_character(),
    domain              = col_character(),
    detected_by         = col_character(),
    n_docs_current      = col_integer(),
    role                = col_character(),
    valid_from          = col_date(format = ""),
    valid_to            = col_date(format = ""),
    minutes_filed_under = col_character(),
    confidence          = col_character(),
    note                = col_character()
  ),
  show_col_types = FALSE
)

confirmed <- membership_raw %>% filter(confidence == "confirmed")
stopifnot(nrow(confirmed) > 0)

dupe_fac <- confirmed %>% count(fac, name = "n_groups") %>% filter(n_groups > 1)
if (nrow(dupe_fac) > 0) {
  stop(sprintf("FAC(s) in more than one confirmed group: %s",
               paste(dupe_fac$fac, collapse = ", ")))
}

group_check <- confirmed %>%
  group_by(group_id) %>%
  summarise(n_lead     = n_distinct(minutes_filed_under),
            lead_fac   = first(minutes_filed_under),
            lead_in    = first(minutes_filed_under) %in% fac,
            n_from     = n_distinct(valid_from),
            n_to       = n_distinct(valid_to),
            .groups = "drop")
if (any(group_check$n_lead != 1) || !all(group_check$lead_in) ||
    any(group_check$n_from != 1) || any(group_check$n_to != 1)) {
  show(group_check)
  stop("governance_membership.csv integrity check failed — inconsistent lead FAC or date window within a group.")
}

cat("\nConfirmed shared-board groups:\n")
show(confirmed %>% group_by(group_id) %>%
       summarise(facs = paste(fac, collapse = ";"),
                 lead_fac = first(minutes_filed_under),
                 valid_from = first(valid_from), valid_to = first(valid_to),
                 .groups = "drop"))

# Kingston / Geraldton are expected to sit outside every group — report, not assume.
for (f in c("978", "662")) {
  cat(sprintf("FAC %s in a confirmed shared-board group: %s\n",
              f, if (f %in% confirmed$fac) "YES — check results below" else "no"))
}


# --- 6. classify each document within its group ----------------------------
process_group <- function(gid) {
  members  <- confirmed %>% filter(group_id == gid)
  lead_fac <- unique(members$minutes_filed_under)
  v_from   <- unique(members$valid_from)
  v_to     <- unique(members$valid_to)
  
  sub <- full %>%
    filter(fac %in% members$fac) %>%
    select(.row_id, fac, meeting_date) %>%
    mutate(in_window = (is.na(v_from) | meeting_date >= v_from) &
             (is.na(v_to)   | meeting_date <= v_to))
  
  date_summary <- sub %>%
    filter(in_window) %>%
    group_by(meeting_date) %>%
    summarise(n_facs         = n_distinct(fac),
              facs_present   = paste(sort(unique(fac)), collapse = ";"),
              lead_present   = lead_fac %in% fac,
              .groups = "drop")
  
  sub %>%
    left_join(date_summary, by = "meeting_date") %>%
    mutate(
      group_id = gid,
      lead_fac = lead_fac,
      partnership_dedup_status = case_when(
        !in_window                     ~ "not_in_partnership_outside_date_window",
        n_facs == 1                    ~ "standalone_not_partnership_duplicate",
        n_facs > 1 & !lead_present     ~ "shared_date_lead_absent_manual_review",
        n_facs > 1 & fac == lead_fac   ~ "kept_lead_copy",
        n_facs > 1 & fac != lead_fac   ~ "excluded_shared_board_duplicate",
        TRUE                           ~ "unclassified_investigate"
      )
    )
}

group_results <- bind_rows(lapply(unique(confirmed$group_id), process_group))

if (any(group_results$partnership_dedup_status == "unclassified_investigate")) {
  stop("Rows fell through to 'unclassified_investigate' — logic gap, do not proceed.")
}
stopifnot(!any(duplicated(group_results$.row_id)))


# --- 7. mark every document, then split -----------------------------------
SHARED_STATUSES <- c("kept_lead_copy", "excluded_shared_board_duplicate",
                     "shared_date_lead_absent_manual_review")
IN_GROUP_STATUSES <- c(SHARED_STATUSES, "standalone_not_partnership_duplicate")

marked <- full %>%
  left_join(group_results %>%
              select(.row_id, group_id, lead_fac, facs_present, partnership_dedup_status),
            by = ".row_id") %>%
  mutate(
    partnership_dedup_status = coalesce(partnership_dedup_status, "not_in_partnership"),
    shared_board_group = if_else(partnership_dedup_status %in% IN_GROUP_STATUSES,
                                 group_id, NA_character_),
    shared_board_facs  = if_else(partnership_dedup_status %in% SHARED_STATUSES,
                                 facs_present, NA_character_),
    exclusion_reason   = if_else(partnership_dedup_status == "excluded_shared_board_duplicate",
                                 paste0("shared_board_duplicate_kept_under_fac_", lead_fac),
                                 NA_character_),
    in_analytical_master = is.na(exclusion_reason)
  ) %>%
  select(-group_id, -lead_fac, -facs_present)

stopifnot(nrow(marked) == n_all)

master <- marked %>%
  filter(in_analytical_master) %>%
  select(fac, MOHMasterName, type, type_group,
         filename, meeting_date, corpus, tier, local_path, full_text,
         shared_board_group, shared_board_facs, partnership_dedup_status)

n_excluded <- sum(!marked$in_analytical_master)
stopifnot(nrow(master) + n_excluded == n_all)


# --- 8. checks --------------------------------------------------------------
# (a) every set-aside copy has its lead copy kept in the master, same group + date
excl <- marked %>% filter(!in_analytical_master)
kept_leads <- master %>% filter(partnership_dedup_status == "kept_lead_copy") %>%
  distinct(shared_board_group, meeting_date)
orphan <- excl %>% anti_join(kept_leads, by = c("shared_board_group", "meeting_date"))
if (nrow(orphan) > 0) {
  show(orphan %>% select(fac, filename, meeting_date, shared_board_group))
  stop("Set-aside copies with no kept lead copy in the master — do not proceed.")
}

# (b) unique minutes: within each group's window, no date left with >1 FAC,
#     except the flagged manual-review cases
still_shared <- master %>%
  filter(!is.na(shared_board_group),
         partnership_dedup_status != "shared_date_lead_absent_manual_review") %>%
  group_by(shared_board_group, meeting_date) %>%
  summarise(n_facs = n_distinct(fac), .groups = "drop") %>%
  filter(n_facs > 1)
if (nrow(still_shared) > 0) {
  show(still_shared)
  stop("Shared dates remain in the master after exclusion — logic gap, do not proceed.")
}

stopifnot(!any(duplicated(master[c("fac", "filename")])))


# --- 9. summary -------------------------------------------------------------
cat("\n=========== minutes_analytical_master ===========\n")
cat(sprintf("All documents (marked file): %d\n", n_all))
cat(sprintf("Shared-board copies set aside: %d\n", n_excluded))
cat(sprintf("Unique minutes (master):     %d   Columns: %d\n", nrow(master), ncol(master)))

cat("\nShared-board status, all documents:\n")
show(marked %>% count(partnership_dedup_status, name = "n_docs"))

cat("\nSet aside by group — now vs July 27 (old 3,386-row base):\n")
by_group <- excl %>% count(shared_board_group, name = "now")
cmp <- full_join(by_group,
                 data.frame(shared_board_group = names(PRIOR_EXCLUDED_BY_GROUP),
                            july27 = unname(PRIOR_EXCLUDED_BY_GROUP)),
                 by = "shared_board_group") %>%
  mutate(now = coalesce(now, 0L), july27 = coalesce(july27, 0L), diff = now - july27)
show(cmp)
if (any(cmp$diff != 0)) {
  cat("NOTE: counts differ from July 27 — review before writing. Expected only if\n")
  cat("documents for group FACs were added or changed since then.\n")
}

review <- marked %>% filter(partnership_dedup_status == "shared_date_lead_absent_manual_review")
cat(sprintf("\nManual review needed (shared date, lead copy absent — kept, not set aside): %d\n",
            nrow(review)))
if (nrow(review) > 0) show(review %>% select(fac, filename, meeting_date, shared_board_group, shared_board_facs))

unmatched <- master %>%
  filter(is.na(MOHMasterName)) %>%
  group_by(fac) %>%
  summarise(n_docs = n(), first = min(meeting_date), last = max(meeting_date),
            .groups = "drop")

cat(sprintf("\nRegistry entries: %d   Master FACs: %d   Coverage: %.1f%%\n",
            nrow(reg), n_distinct(master$fac),
            100 * n_distinct(master$fac) / nrow(reg)))

cat("\nUnique minutes by type_group:\n")
print(table(master$type_group, useNA = "ifany"))

cat("\nHospitals by type_group (master vs registry):\n")
show(full_join(
  master %>% distinct(fac, type_group) %>% count(type_group, name = "in_master"),
  reg %>% count(type_group, name = "in_registry"),
  by = "type_group"
))

cat(sprintf("\nUNMATCHED FAC — no registry entry (%d FACs, %d docs):\n",
            nrow(unmatched), sum(unmatched$n_docs)))
if (nrow(unmatched) > 0) show(unmatched) else cat("  none\n")
cat("=================================================\n")


# --- 10. write --------------------------------------------------------------
if (DRY_RUN) {
  cat("\nDRY_RUN = TRUE — nothing written. If the summary looks right, set DRY_RUN <- FALSE and re-run.\n")
} else {
  if (file.exists(OUT)) {
    if (file.exists(BACKUP)) stop(sprintf("Backup already exists: %s — rename it or re-run tomorrow.", BACKUP))
    if (!file.copy(OUT, BACKUP)) stop(sprintf("Backup of existing master failed: %s", BACKUP))
    cat(sprintf("Existing master backed up to: %s\n", BACKUP))
  }
  saveRDS(master, OUT)
  saveRDS(marked %>% select(-.row_id), OUT_MARKED)
  cat(sprintf("Written: %s (%d rows)\n", OUT, nrow(master)))
  cat(sprintf("Written: %s (%d rows)\n", OUT_MARKED, nrow(marked)))
  cat("minutes_analytical_master_gov_v2.rds is now SUPERSEDED — leave in place, mark deprecated in docs.\n")
}