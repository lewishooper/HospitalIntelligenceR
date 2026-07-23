# =============================================================================
# minutes_partner_03_governance_scaffold.R
#
# Step 3 of the cross-FAC partner identification sequence.
#
# Builds SCAFFOLD versions of the two governance files from the registry only:
#   - registry partnership markers (unified, traversed undirected)
#   - shared base_url domains
#
# Everything emitted is confidence = "suspected". This script establishes
# candidate groups and stable group IDs. It does NOT establish governance
# facts, and it does NOT supply dates. Those come from curation.
#
# Scope: FACs present in the CURRENT corpus. Legacy needs a different route.
#
# Reads   registry/hospital_registry.yaml
#         roles/minutes/outputs/minutes_partner_text_frame.rds   (optional)
# Writes  analysis/data/governance_membership.csv                (halts if exists)
#         analysis/data/governance_events.csv                    (halts if exists)
#
# Author: Skip                                  Project: HospitalIntelligenceR
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(yaml)
})

PROJECT_ROOT <- "E:/HospitalIntelligenceR"

source(file.path(PROJECT_ROOT, "core", "logger.R"))
init_logger(role = "minutes")

REGISTRY_PATH <- file.path(PROJECT_ROOT, "registry", "hospital_registry.yaml")
FRAME_PATH    <- file.path(PROJECT_ROOT, "roles", "minutes", "outputs",
                           "minutes_partner_text_frame.rds")
MEMBERSHIP_OUT <- file.path(PROJECT_ROOT, "analysis", "data", "governance_membership.csv")
EVENTS_OUT     <- file.path(PROJECT_ROOT, "analysis", "data", "governance_events.csv")

# These become hand-curated assets. Never regenerate over curation.
for (f in c(MEMBERSHIP_OUT, EVENTS_OUT)) {
  if (file.exists(f)) {
    stop("Refusing to overwrite an existing curated file:\n  ", f,
         "\nMove or rename it first if you intend to rebuild the scaffold.")
  }
}

# =============================================================================
# 1. READ REGISTRY
# =============================================================================

log_info(sprintf("Reading registry: %s", REGISTRY_PATH))
if (!file.exists(REGISTRY_PATH)) stop("Registry not found: ", REGISTRY_PATH)

reg <- yaml.load_file(REGISTRY_PATH)
hospitals <- reg$hospitals
if (is.null(hospitals)) stop("Registry has no `hospitals` key.")

reg_df <- bind_rows(lapply(hospitals, function(h) {
  data.frame(
    fac      = as.character(h$FAC),
    name     = ifelse(is.null(h$name), NA_character_, as.character(h$name)),
    base_url = ifelse(is.null(h$base_url), NA_character_, as.character(h$base_url)),
    stringsAsFactors = FALSE
  )
}))

if (any(duplicated(reg_df$fac))) stop("Registry contains duplicate FAC entries.")
log_info(sprintf("Registry: %d hospitals", nrow(reg_df)))

# =============================================================================
# 2. EXTRACT EDGES
# =============================================================================

# 2a. Registry markers — both schemas, flattened
marker_edges <- bind_rows(lapply(hospitals, function(h) {
  f <- as.character(h$FAC)
  p <- c(
    unlist(h$governance$partnership_facs),
    unlist(h$status$board$minutes_partners)
  )
  p <- as.character(p[!is.na(p)])
  if (length(p) == 0) return(NULL)
  data.frame(fac_a = f, fac_b = p, source = "registry_marker",
             stringsAsFactors = FALSE)
}))

# 2b. Shared base_url domain
domain_of <- function(u) {
  if (is.na(u) || u == "") return(NA_character_)
  d <- sub("^https?://", "", u)
  d <- sub("/.*$", "", d)
  d <- sub("^www\\.", "", tolower(d))
  d
}

reg_df$domain <- vapply(reg_df$base_url, domain_of, character(1))

domain_edges <- bind_rows(lapply(
  split(reg_df$fac[!is.na(reg_df$domain)], reg_df$domain[!is.na(reg_df$domain)]),
  function(facs) {
    if (length(facs) < 2) return(NULL)
    cb <- combn(sort(facs), 2)
    data.frame(fac_a = cb[1, ], fac_b = cb[2, ], source = "shared_domain",
               stringsAsFactors = FALSE)
  }
))

edges <- bind_rows(marker_edges, domain_edges)
if (nrow(edges) == 0) stop("No candidate edges found. Check registry structure.")

unknown_facs <- setdiff(unique(c(edges$fac_a, edges$fac_b)), reg_df$fac)
if (length(unknown_facs) > 0) {
  warning("Edges reference FACs absent from the registry: ",
          paste(unknown_facs, collapse = ", "))
}

# =============================================================================
# 3. CONNECTED COMPONENTS (undirected)
# =============================================================================

nodes <- sort(unique(c(edges$fac_a, edges$fac_b)))
comp  <- setNames(seq_along(nodes), nodes)

repeat {
  changed <- FALSE
  for (i in seq_len(nrow(edges))) {
    a <- edges$fac_a[i]; b <- edges$fac_b[i]
    if (is.na(comp[a]) || is.na(comp[b])) next
    m <- min(comp[a], comp[b])
    if (comp[a] != m || comp[b] != m) {
      old <- c(comp[a], comp[b])
      comp[comp %in% old] <- m
      changed <- TRUE
    }
  }
  if (!changed) break
}

group_ids <- sort(unique(comp))
group_map <- setNames(sprintf("GG_%03d", seq_along(group_ids)), group_ids)

members <- data.frame(
  fac      = names(comp),
  group_id = unname(group_map[as.character(comp)]),
  stringsAsFactors = FALSE
) %>%
  left_join(reg_df %>% select(fac, name, domain), by = "fac")

# Which detectors fired for each FAC
det <- bind_rows(
  edges %>% select(fac = fac_a, source),
  edges %>% select(fac = fac_b, source)
) %>%
  distinct() %>%
  group_by(fac) %>%
  summarise(detected_by = paste(sort(unique(source)), collapse = "+"),
            .groups = "drop")

members <- members %>% left_join(det, by = "fac")

# Human-readable group label — first member's name, curator may edit
labels <- members %>%
  group_by(group_id) %>%
  summarise(group_label = paste0(substr(first(na.omit(name)), 1, 30), " group"),
            .groups = "drop")

members <- members %>% left_join(labels, by = "group_id")

# =============================================================================
# 4. CORPUS PRESENCE (optional — confirms the double-ingest theory)
# =============================================================================

members$n_docs_current <- NA_integer_
members$in_corpus      <- NA

if (file.exists(FRAME_PATH)) {
  tf <- readRDS(FRAME_PATH)
  cur <- tf %>% filter(corpus == "current")
  counts <- cur %>% count(fac, name = "n_docs_current")
  members <- members %>%
    select(-n_docs_current, -in_corpus) %>%
    left_join(counts, by = "fac") %>%
    mutate(
      n_docs_current = ifelse(is.na(n_docs_current), 0L, n_docs_current),
      in_corpus      = n_docs_current > 0
    )
  log_info("Text frame found; current-corpus document counts attached.")
} else {
  log_info("Text frame absent; corpus counts left NA.")
}

# =============================================================================
# 5. WRITE SCAFFOLDS
# =============================================================================

membership_scaffold <- members %>%
  transmute(
    fac,
    group_id,
    group_label,
    registry_name       = name,
    domain,
    detected_by,
    n_docs_current,
    role                = NA_character_,   # primary / member / successor / retired
    valid_from          = NA_character_,
    valid_to            = NA_character_,
    minutes_filed_under = NA_character_,
    confidence          = "suspected",
    note                = NA_character_
  ) %>%
  arrange(group_id, fac)

events_scaffold <- members %>%
  group_by(group_id, group_label) %>%
  summarise(facs = paste(sort(fac), collapse = ";"), .groups = "drop") %>%
  transmute(
    group_id,
    group_label,
    event_type     = NA_character_,   # joint_board / amalgamation / fac_consolidation / site_consolidation
    level          = NA_character_,   # board / corporation / site / reporting
    event_date     = NA_character_,
    date_precision = NA_character_,
    facs_before    = facs,
    facs_after     = NA_character_,
    evidence       = NA_character_,
    source_url     = NA_character_,
    confidence     = "suspected"
  )

dir.create(dirname(MEMBERSHIP_OUT), showWarnings = FALSE, recursive = TRUE)
write.csv(membership_scaffold, MEMBERSHIP_OUT, row.names = FALSE, na = "")
write.csv(events_scaffold,     EVENTS_OUT,     row.names = FALSE, na = "")

log_info(sprintf("Wrote %s (%d rows)", MEMBERSHIP_OUT, nrow(membership_scaffold)))
log_info(sprintf("Wrote %s (%d rows)", EVENTS_OUT, nrow(events_scaffold)))

# =============================================================================
# 6. RUN SUMMARY
# =============================================================================

cat("\n")
cat("==============================================================\n")
cat("  STEP 3 — GOVERNANCE SCAFFOLD (SUSPECTED, NOT CONFIRMED)\n")
cat("==============================================================\n\n")

cat(sprintf("Registry hospitals        : %d\n", nrow(reg_df)))
cat(sprintf("Marker edges              : %d\n", nrow(marker_edges)))
cat(sprintf("Shared-domain edges       : %d\n", nrow(domain_edges)))
cat(sprintf("Candidate groups          : %d\n", n_distinct(members$group_id)))
cat(sprintf("FACs in a candidate group : %d\n\n", nrow(members)))

cat("--- GROUP SIZE DISTRIBUTION ---\n\n")
print(as.data.frame(
  members %>% count(group_id) %>% count(n, name = "n_groups") %>%
    rename(group_size = n)
), row.names = FALSE)

cat("\n--- DETECTOR AGREEMENT ---\n\n")
print(as.data.frame(members %>% count(detected_by, name = "n_facs")), row.names = FALSE)

cat("\n--- GROUPS ---\n\n")
print(as.data.frame(
  members %>%
    group_by(group_id) %>%
    summarise(
      facs        = paste(sort(fac), collapse = ";"),
      domains     = paste(sort(unique(na.omit(domain))), collapse = ";"),
      detected    = paste(sort(unique(detected_by)), collapse = "|"),
      docs_current = ifelse(all(is.na(n_docs_current)), NA_integer_,
                            sum(n_docs_current, na.rm = TRUE)),
      .groups = "drop"
    )
), row.names = FALSE)

cat("\n--- DOMAIN-ONLY GROUPS (highest risk of registry error) ---\n\n")
domain_only <- members %>%
  group_by(group_id) %>%
  filter(all(detected_by == "shared_domain")) %>%
  ungroup()
if (nrow(domain_only) > 0) {
  print(as.data.frame(domain_only %>% select(group_id, fac, registry_name, domain)),
        row.names = FALSE)
  cat("\n  These have no partnership marker. A shared domain may be a wrong\n")
  cat("  base_url rather than a joint board. Confirm each by hand.\n")
} else {
  cat("  None.\n")
}

cat("\n==============================================================\n")
cat("  Both files are SCAFFOLDS. Every row is confidence='suspected'.\n")
cat("  Dates, roles and event types are blank by design — curate them.\n")
cat("  Re-running will HALT rather than overwrite your curation.\n")
cat("==============================================================\n\n")