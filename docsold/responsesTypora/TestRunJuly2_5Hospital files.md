###  661, file =2026-06-03_board_minutes.pdf

   

2. | ` # ── 7. Summary ─────────────────────────────────────────────────────────────── > cat("\n══════════════════════════════════════════════════════\n") ══════════════════════════════════════════════════════ > cat("  AGENDA_PRESCREEN EXTRACTION — SUMMARY\n")  AGENDA_PRESCREEN EXTRACTION — SUMMARY > cat("══════════════════════════════════════════════════════\n\n") ══════════════════════════════════════════════════════ > cat(sprintf("Total processed:         %d\n", nrow(results))) Total processed:         1 > cat(sprintf("  corpus_include TRUE:   %d\n", sum(results$corpus_include, na.rm = TRUE)))  corpus_include TRUE:   0 > cat(sprintf("  no_start_detected:     %d  (needs manual review)\n", +             sum(results$qa_flag == "no_start_detected", na.rm = TRUE)))  no_start_detected:     1  (needs manual review) > cat(sprintf("  no_close_detected:     %d  (needs manual review)\n", +             sum(results$qa_flag == "no_close_detected", na.rm = TRUE)))  no_close_detected:     0  (needs manual review) > cat(sprintf("  file_missing:          %d\n", sum(results$qa_flag == "file_missing", na.rm = TRUE)))  file_missing:          0 > cat(sprintf("  ocr_failed:            %d\n", sum(results$qa_flag == "ocr_failed", na.rm = TRUE)))  ocr_failed:            0 ` |
   | ------------------------------------------------------------ |
   |                                                              |
   |                                                              |

   ### failed NO TEXT

   Hmm Not sure why this failed. Here is the first half page of the correct page

   Agenda Item 1.5.1  Cambridge Memorial Hospital  BOARD OF DIRECTORS MEETING  Wednesday, May 6, 2026  OPEN Session  Minutes of the open session of the Board of Directors meeting, held via a hybrid model  (video conference and at Cambridge Memorial Hospital, C.1.229) on Wednesday, May 6,  2026.  Present:  L.Woeller, Chair Dr. W. Lee  S.Alvarado P.Brasil B.Conway M.Hempel J.Herring D.Wilkinson P.Gaskin Dr. V. Miropolsky Dr. M. McKinnon Dr. M. Patel M.Lauzon Regrets:  J. Goyal, J. Tulsani, T. Barker, S. Pearsall Staff Present: Dr. J. Legassie  Guests: L.Barefoot, K. Baldock Recorder: S.Fitzgerald 1. CALL TO ORDER The Chair called the meeting to order at 1700h
   it has the header as discussed, the attendance block is "present" and the call to order is pretty clear?

   confounding variation might be that the page starts with "agenda item"

###  935 file=2025-10-01_board_minutes.pdf

   ```
   # ── 7. Summary ───────────────────────────────────────────────────────────────
   > cat("\n══════════════════════════════════════════════════════\n")
   
   ══════════════════════════════════════════════════════
   > cat("  AGENDA_PRESCREEN EXTRACTION — SUMMARY\n")
     AGENDA_PRESCREEN EXTRACTION — SUMMARY
   > cat("══════════════════════════════════════════════════════\n\n")
   ══════════════════════════════════════════════════════
   
   > cat(sprintf("Total processed:         %d\n", nrow(results)))
   Total processed:         1
   > cat(sprintf("  corpus_include TRUE:   %d\n", sum(results$corpus_include, na.rm = TRUE)))
     corpus_include TRUE:   1
   > cat(sprintf("  no_start_detected:     %d  (needs manual review)\n",
   +             sum(results$qa_flag == "no_start_detected", na.rm = TRUE)))
     no_start_detected:     0  (needs manual review)
   > cat(sprintf("  no_close_detected:     %d  (needs manual review)\n",
   +             sum(results$qa_flag == "no_close_detected", na.rm = TRUE)))
     no_close_detected:     0  (needs manual review)
   > cat(sprintf("  file_missing:          %d\n", sum(results$qa_flag == "file_missing", na.rm = TRUE)))
     file_missing:          0
   > cat(sprintf("  ocr_failed:            %d\n", sum(results$qa_flag == "ocr_failed", na.rm = TRUE)))
     ocr_failed:            0
   > cat(results$full_text)
   os
   ao 8
   6 ee Thunder Bay Regional
   Health Sciences
   Centre
   Board of Directors — Open Action
   Wednesday, April 2, 2025 at 5:00pm
   In Person at TBRHSC and via Webex (Board Directors only)
   Present:
   Patricia Lang (Chair) Dr. Rhonda Crocker Ellacott* Christine Bates
   Charles Campbell Dr. Andrew Dean Douglas Judson
   Joy Wakefield Michael Pelletier James Peotto
   Gord Wickham Kimberly Ferris Adam Vinet*
   Dr. Armour Boake* Dr. Brad Jacobson*
   By Invitation:
   Elena Arena, Recording Secretary
   Justin Garofalo, Vice President, Facilities, Capital Planning & Support Services
   Jennifer Wintermans, Vice President, Clinical Services, Quality & Corporate Affairs
   Dr. Chris Mushquash, Vice President, Research
   Jessica Logozzo, Vice President, Regional Transformation & Integration
   Jeannine Verdenik, Vice President, People & Culture
   Dr. Adam Exley, Vice President, Medical Affairs
   Dr. Miranda Lesperance, Vice President, Indigenous Collaboration, Equity & Inclusion
   Dr. Steve Adams, Chair, Board of Directors, Thunder Bay Regional Health Sciences Foundation
   Regrets:
   Dr. Michael Green Matt Simeoni
   Barry Streib, Board Director, Thunder Bay Regional Health Sciences Foundation
   Sean Davies, Board Director, Thunder Bay Regional Health Sciences Foundation
   Glenn Craig, President & CEO, Thunder Bay Regional Health Sciences Foundation
   1.0 CALL TO ORDER - The Chair called the meeting to order at 5:06p.m.




   ```

### THE OPENING OF THISEONE WORKED. (BUT i FAILED TO CHECK THE END POINT)



 ### 661, file=2024-03-06_board_minutes.pdf

```
# ── 7. Summary ───────────────────────────────────────────────────────────────
> cat("\n══════════════════════════════════════════════════════\n")

══════════════════════════════════════════════════════
> cat("  AGENDA_PRESCREEN EXTRACTION — SUMMARY\n")
  AGENDA_PRESCREEN EXTRACTION — SUMMARY
> cat("══════════════════════════════════════════════════════\n\n")
══════════════════════════════════════════════════════

> cat(sprintf("Total processed:         %d\n", nrow(results)))
Total processed:         1
> cat(sprintf("  corpus_include TRUE:   %d\n", sum(results$corpus_include, na.rm = TRUE)))
  corpus_include TRUE:   0
> cat(sprintf("  no_start_detected:     %d  (needs manual review)\n",
+             sum(results$qa_flag == "no_start_detected", na.rm = TRUE)))
  no_start_detected:     1  (needs manual review)
> cat(sprintf("  no_close_detected:     %d  (needs manual review)\n",
+             sum(results$qa_flag == "no_close_detected", na.rm = TRUE)))
  no_close_detected:     0  (needs manual review)
> cat(sprintf("  file_missing:          %d\n", sum(results$qa_flag == "file_missing", na.rm = TRUE)))
  file_missing:          0
> cat(sprintf("  ocr_failed:            %d\n", sum(results$qa_flag == "ocr_failed", na.rm = TRUE)))
  ocr_failed:            0
```

### Failed again.  

1. is there a potential problem with how pdfTools reports the text, e.g if there is columns does it potentially mess up the order of things.
2.  Does the use of initials in the name sequence, cause a problem..  e.g. names are N.Melchers, chair and S. Alvarado, b. Conway,  



### 935  file=2024-10-02_board_minutes.pdf

```
══════════════════════════════════════════════════════
> cat("  AGENDA_PRESCREEN EXTRACTION — SUMMARY\n")
  AGENDA_PRESCREEN EXTRACTION — SUMMARY
> cat("══════════════════════════════════════════════════════\n\n")
══════════════════════════════════════════════════════

> cat(sprintf("Total processed:         %d\n", nrow(results)))
Total processed:         1
> cat(sprintf("  corpus_include TRUE:   %d\n", sum(results$corpus_include, na.rm = TRUE)))
  corpus_include TRUE:   1
> cat(sprintf("  no_start_detected:     %d  (needs manual review)\n",
+             sum(results$qa_flag == "no_start_detected", na.rm = TRUE)))
  no_start_detected:     0  (needs manual review)
> cat(sprintf("  no_close_detected:     %d  (needs manual review)\n",
+             sum(results$qa_flag == "no_close_detected", na.rm = TRUE)))
  no_close_detected:     0  (needs manual review)
> cat(sprintf("  file_missing:          %d\n", sum(results$qa_flag == "file_missing", na.rm = TRUE)))
  file_missing:          0
> cat(sprintf("  ocr_failed:            %d\n", sum(results$qa_flag == "ocr_failed", na.rm = TRUE)))
  ocr_failed:            0
> cat(results$full)
os
ao 8
6 ee Thunder Bay Regional
Health Sciences
Centre
Board of Directors — Open Action
Wednesday, June 5, 2024 at 5:00pm
In Person at TBRHSC and via Webex (Board Directors only)
Present:
Gord Wickham (Chair) Dr. Rhonda Crocker Ellacott* Patricia Lang
Charles Campbell Dr. Andrew Dean Douglas Judson
Christine Bates Matt Simeoni Kimberly Ferris
Joy Wakefield Dr. Sarita Verma Adam Vinet*
Dr. Brad Jacobson*
By Invitation:
Elena Arena, Recording Secretary
Peter Myllymaa, Vice President, Operations, Clinical & Support Services
Jennifer Wintermans, Vice President Quality & Corporate Affairs
Dr. Chris Mushquash, Vice President, Research
Jessica Logozzo, Vice President, Regional Transformation & Integration
Jeannine Verdenik, Vice President, People & Culture
Dr. Miranda Lesperance, Vice President, Indigenous Collaboration, Equity & Inclusion
Katy Commisso, Thunder Bay Regional Health Sciences Foundation Board of Directors Observer
Regrets:
Dr. Elrasheed Osman* James Peotto Michael Pelletier
1.0 CALL TO ORDER - The Chair called the meeting to order at 5:07p.m.
```

#### Worked and closure was correct

### 939   2023-06-01_board_minutes.pdf

| `[ 1/1] FAC 939   2023-06-01_board_minutes.pdf        doc_class=NA              corpus_include=FALSE attendance_nearby=NA    qa_flag=no_start_detected >  > results <- bind_rows(results_list) > saveRDS(results, OUTPUT_FILE_ACTUAL) > log_info(sprintf("Extraction complete — %d documents written to %s", nrow(results), OUTPUT_FILE_ACTUAL)) [2026-07-03 11:34:46] [INFO] Extraction complete — 1 documents written to roles/minutes/outputs/minutes_extract_prescreen_TEST.rds >  > # ── 7. Summary ─────────────────────────────────────────────────────────────── > cat("\n══════════════════════════════════════════════════════\n") ══════════════════════════════════════════════════════ > cat("  AGENDA_PRESCREEN EXTRACTION — SUMMARY\n")  AGENDA_PRESCREEN EXTRACTION — SUMMARY > cat("══════════════════════════════════════════════════════\n\n") ══════════════════════════════════════════════════════ > cat(sprintf("Total processed:         %d\n", nrow(results))) Total processed:         1 > cat(sprintf("  corpus_include TRUE:   %d\n", sum(results$corpus_include, na.rm = TRUE)))  corpus_include TRUE:   0 > cat(sprintf("  no_start_detected:     %d  (needs manual review)\n", +             sum(results$qa_flag == "no_start_detected", na.rm = TRUE)))  no_start_detected:     1  (needs manual review) > cat(sprintf("  no_close_detected:     %d  (needs manual review)\n", +             sum(results$qa_flag == "no_close_detected", na.rm = TRUE)))  no_close_detected:     0  (needs manual review) > cat(sprintf("  file_missing:          %d\n", sum(results$qa_flag == "file_missing", na.rm = TRUE)))  file_missing:          0 > cat(sprintf("  ocr_failed:            %d\n", sum(results$qa_flag == "ocr_failed", na.rm = TRUE)))  ocr_failed:            0 ` |
| ------------------------------------------------------------ |
|                                                              |
|                                                              |

### this one looks correct





## new session of tests with revised script

### 661 2026-06-03_board_minutes.pdf

failed Session summary follows

```
 # ── 7. Summary ───────────────────────────────────────────────────────────────
> cat("\n══════════════════════════════════════════════════════\n")

══════════════════════════════════════════════════════
> cat("  AGENDA_PRESCREEN EXTRACTION — SUMMARY\n")
  AGENDA_PRESCREEN EXTRACTION — SUMMARY
> cat("══════════════════════════════════════════════════════\n\n")
══════════════════════════════════════════════════════

> cat(sprintf("Total processed:         %d\n", nrow(results)))
Total processed:         1
> cat(sprintf("  corpus_include TRUE:   %d\n", sum(results$corpus_include, na.rm = TRUE)))
  corpus_include TRUE:   0
> cat(sprintf("  no_start_detected:     %d  (needs manual review)\n",
+             sum(results$qa_flag == "no_start_detected", na.rm = TRUE)))
  no_start_detected:     1  (needs manual review)
> cat(sprintf("  no_close_detected:     %d  (needs manual review)\n",
+             sum(results$qa_flag == "no_close_detected", na.rm = TRUE)))
  no_close_detected:     0  (needs manual review)
> cat(sprintf("  file_missing:          %d\n", sum(results$qa_flag == "file_missing", na.rm = TRUE)))
  file_missing:          0
> cat(sprintf("  ocr_failed:            %d\n", sum(results$qa_flag == "ocr_failed", na.rm = TRUE)))
  ocr_failed:            0
> cat(results$full_text)
NA
```

first half page of text previously sourcedHmm Not sure why this failed. Here is the first half page of the correct page

Agenda Item 1.5.1  Cambridge Memorial Hospital  BOARD OF DIRECTORS MEETING  Wednesday, May 6, 2026  OPEN Session  Minutes of the open session of the Board of Directors meeting, held via a hybrid model  (video conference and at Cambridge Memorial Hospital, C.1.229) on Wednesday, May 6,  2026.  Present:  L.Woeller, Chair Dr. W. Lee  S.Alvarado P.Brasil B.Conway M.Hempel J.Herring D.Wilkinson P.Gaskin Dr. V. Miropolsky Dr. M. McKinnon Dr. M. Patel M.Lauzon Regrets:  J. Goyal, J. Tulsani, T. Barker, S. Pearsall Staff Present: Dr. J. Legassie  Guests: L.Barefoot, K. Baldock Recorder: S.Fitzgerald 1. CALL TO ORDER The Chair called the meeting to order at 1700h





### 661 2024-03-06_board_minutes.pdf

worked. Captured both the start and conclusion. 





```
cat("\n══════════════════════════════════════════════════════\n")

══════════════════════════════════════════════════════
> cat("  AGENDA_PRESCREEN EXTRACTION — SUMMARY\n")
  AGENDA_PRESCREEN EXTRACTION — SUMMARY
> cat("══════════════════════════════════════════════════════\n\n")
══════════════════════════════════════════════════════

> cat(sprintf("Total processed:         %d\n", nrow(results)))
Total processed:         1
> cat(sprintf("  corpus_include TRUE:   %d\n", sum(results$corpus_include, na.rm = TRUE)))
  corpus_include TRUE:   1
> cat(sprintf("  no_start_detected:     %d  (needs manual review)\n",
+             sum(results$qa_flag == "no_start_detected", na.rm = TRUE)))
  no_start_detected:     0  (needs manual review)
> cat(sprintf("  no_close_detected:     %d  (needs manual review)\n",
+             sum(results$qa_flag == "no_close_detected", na.rm = TRUE)))
  no_close_detected:     0  (needs manual review)
> cat(sprintf("  file_missing:          %d\n", sum(results$qa_flag == "file_missing", na.rm = TRUE)))
  file_missing:          0
> cat(sprintf("  ocr_failed:            %d\n", sum(results$qa_flag == "ocr_failed", na.rm = TRUE)))
  ocr_failed:            0
> cat(results$full_text)
_ AGENDA 3
Agenda Item 1.5.1
Cambridge Memorial Hospital
C BOARD OF DIRECTORS MEETING
Wednesday, February 7, 2024
OPEN SESSION
Minutes of the open session of the Board of Directors meeting, held via hybrid model (video
conference and within Cambridge Memorial Hospital, C.1.229) on February 7, 2024 at 1700h.
Present:
N. Melchers, Chair W. Lee
8. Alvarado M. McKinnon
B. Conway |. Morgan
T. Dean (virtual) S. Pearsall
P. Gaskin D. Wilkinson
J. Goyal L. Woeller
M. Lauzon P. Brasil
M. Hempel J. Tulsani
Regrets: V. Miropolsky
Staff Present: S. Beckhoff, M. iromoto
Guests:
Recorder: S. Fitzgerald
( 1. CALL TO ORDER
N. Melchers, called the meeting to order at 1700 hours.
```

### 935 file= 2025-10-01_board_minutes.pdf

Previously run but didn't check for end.

On the second run the script found both the beginning and the end successfully





test of 3

935 f