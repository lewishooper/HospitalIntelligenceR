# create simple file for LLM test
library(tidyverse)
df<- readRDS("E:/HospitalIntelligenceR/roles/minutes/outputs/minutes_analytical_master.rds")
df<-df %>%
  select("fac","MOHMasterName","meeting_date","full_text") %>%
  rename(HospitalName=MOHMasterName)%>%
  rename(FAC=fac,DateOfMeeting=meeting_date,`full text of that meeting`=full_text)
write_csv(df,"E:/HospitalIntelligenceR/roles/minutes/outputs/hospital_minutes.csv")
# Warm up embedding model
get_ollama_embedding("Warmup test string")

# Warm up 30b LLM model
verify_with_llm("Test 1", "Test 2", "Hosp A", "Hosp B", "2026-01-01")
