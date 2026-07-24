library(tidyverse)
library(igraph)

# ==========================================
# 1. LOAD DUPLICATE PAIRS
# ==========================================
# Force FAC columns as 3-character strings
dups <- read_csv(
  "E:/HospitalIntelligenceR/roles/minutes/outputs/confirmed_sustained_partnerships.csv",
  col_types = cols(
    FAC_1 = col_character(),
    Hospital_1 = col_character(),
    FAC_2 = col_character(),
    Hospital_2 = col_character(),
    Date = col_character()
  )
)

if (nrow(dups) == 0) {
  stop("No duplicate records found to aggregate.")
}

# Combine hospital names into a single lookup dictionary for quick mapping
fac_to_name <- bind_rows(
  dups %>% select(FAC = FAC_1, Name = Hospital_1),
  dups %>% select(FAC = FAC_2, Name = Hospital_2)
) %>% 
  distinct(FAC, .keep_all = TRUE)

# ==========================================
# 2. GRAPH CLUSTERING BY MEETING DATE
# ==========================================
partnership_clusters <- dups %>%
  group_by(Date) %>%
  group_modify(~ {
    # Create an undirected graph from the pairwise connections
    g <- graph_from_data_frame(.x %>% select(FAC_1, FAC_2), directed = FALSE)
    
    # Extract connected components (subgraphs of linked hospitals)
    comps <- components(g)
    
    # Map each FAC to its component membership ID
    tibble(
      FAC = names(comps$membership),
      Cluster_Num = as.numeric(comps$membership)
    )
  }) %>%
  ungroup() %>%
  # Assign a unique, readable Group ID (e.g., G_2025-06-15_01)
  mutate(
    Group_ID = sprintf("G_%s_%02d", Date, Cluster_Num)
  ) %>%
  # Attach hospital names back
  left_join(fac_to_name, by = "FAC")

# ==========================================
# 3. CONSOLIDATE INTO MASTER PARTNERSHIP SUMMARY
# ==========================================
master_partnership_summary <- partnership_clusters %>%
  group_by(Date, Group_ID) %>%
  summarise(
    Total_Partner_Hospitals = n(),
    Partner_FACs = paste(sort(unique(FAC)), collapse = ", "),
    Partner_Hospital_Names = paste(sort(unique(Name)), collapse = " | "),
    .groups = "drop"
  ) %>%
  arrange(Date, Group_ID)

# Print preview to RStudio console
print(master_partnership_summary)

# Export Summary to CSV
write_csv(master_partnership_summary, "E:/HospitalIntelligenceR/roles/minutes/outputs/master_hospital_partnerships.csv")
cat("Successfully exported master partnership summary to 'master_hospital_partnerships.csv'!\n")






# Find hospitals that consistently share minutes across multiple dates
long_term_partnerships <- master_partnership_summary %>%
  group_by(Partner_FACs, Partner_Hospital_Names) %>%
  summarise(
    Shared_Meeting_Count = n(),
    Dates_Shared = paste(Date, collapse = "; "),
    .groups = "drop"
  ) %>%
  arrange(desc(Shared_Meeting_Count))

write_csv(long_term_partnerships, "E:/HospitalIntelligenceR/roles/minutes/outputs/long_term_hospital_partnerships.csv")


The1000<-read.csv("E:/HospitalIntelligenceR/identified_duplicate_minutes1000.csv")
The500<-read.csv("E:/HospitalIntelligenceR/identified_duplicate_minutes500.csv")
anti_join(The1000,the500)
library(tidyverse)

# 1. Read in both datasets (ensuring FACs stay as 3-character strings)
#the_1000 <- read_csv("The1000.csv", col_types = cols(FAC_1 = col_character(), FAC_2 = col_character(), Date = col_character()))
#the_500  <- read_csv("The500.csv",  col_types = cols(FAC_1 = col_character(), FAC_2 = col_character(), Date = col_character()))
the_1000<-read.csv("E:/HospitalIntelligenceR/identified_duplicate_minutes1000.csv")
the_500<-read.csv("E:/HospitalIntelligenceR/identified_duplicate_minutes500.csv")
the_750<-read.csv("E:/HospitalIntelligenceR/identified_duplicate_minutes750.csv")
# 2. Find the pairs present in The1000 but excluded in The500
dropped_pairs <- anti_join(
  the_750, 
  the_500, 
  by = c("Date", "FAC_1", "FAC_2")
)

# 3. View summary of dropped pairs
cat("Number of dropped pairs:", nrow(dropped_pairs), "\n\n")

# Preview key details in RStudio
dropped_pairs %>% 
  select(Date, FAC_1, Hospital_1, FAC_2, Hospital_2, Match_Type, Similarity_Score, LLM_Reason) %>% 
  print(n = 20)

# 4. Optional: Export dropped pairs to CSV for detailed review
write_csv(dropped_pairs, "dropped_pairs_1000_to_500.csv")
