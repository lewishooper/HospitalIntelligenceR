library(tidytext)
library(tidyverse)
library(stringr)
Testing<-readRDS("E:/HospitalIntelligenceR/roles/minutes/outputs/minutes_analytical_master.rds")
Testing<-Testing %>%
  mutate(full_text=tolower(full_text))%>%
  mutate(AGENDACount=str_locate_all(full_text,"agenda")) %>%
  mutate(first= str_sub(full_text,1,200))%>%
  
  mutate(last=substr(full_text,nchar(full_text)-200+1,nchar(full_text)))%>%
  relocate("AGENDACount","first","last") %>%
 mutate(calltoorder=str_count(full_text,"was called")) %>%
relocate("AGENDACount","calltoorder","first","last")

testFAC<-964
Pickme<-Testing %>%
  filter(fac==964)

view(print(Pickme[1,"full_text"]))

TestingLocation<-Testing %>%
  mutate(test<-str_locate(full_text,"was called"))
         


library(dplyr)
m <- readRDS("roles/minutes/outputs/minutes_analytical_master_marked.rds")

sa <- m |>
  filter(partnership_dedup_status == "standalone_not_partnership_duplicate",
         shared_board_group != "GG_004") |>
  select(shared_board_group, fac, filename, meeting_date)

others <- m |>
  filter(!is.na(shared_board_group)) |>
  select(shared_board_group, other_fac = fac, other_file = filename, other_date = meeting_date)

near <- sa |>
  inner_join(others, by = "shared_board_group", relationship = "many-to-many") |>
  filter(other_fac != fac, abs(as.numeric(other_date - meeting_date)) <= 7) |>
  arrange(shared_board_group, meeting_date)

cat(sprintf("Standalone docs checked: %d   Near-date matches (<= 7 days): %d\n", nrow(sa), nrow(near)))
print(as.data.frame(near), row.names = FALSE)


pair <- m |>
  filter(filename == "2026-01-01_board_minutes_yearonly_v2.pdf", fac %in% c("709", "889")) |>
  arrange(fac)

cat("Identical text:", identical(pair$full_text[1], pair$full_text[2]), "\n\n")
for (i in 1:2) {
  cat(sprintf("── FAC %s  (meeting_date %s) ──\n", pair$fac[i], pair$meeting_date[i]))
  cat(substr(pair$full_text[i], 1, 600), "\n\n")
  print(regmatches(pair$full_text[i], gregexpr("March\\s+2[0-9],?\\s+2026", pair$full_text[i]))[[1]])
}