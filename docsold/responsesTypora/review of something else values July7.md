Some interesting things here.



holland bloorview 939 is actually a subfolder of E:\HospitalIntelligenceR\roles\minutes\outputs\extracted\938_HALIBURTON_HIGHLANDS_HEALTH_SERVICES\939_TORONTO_HOLLAND_BLOORVIEW_KIDS. That particular 938 haliburton folder is otherwise empty. 

There is another 938 Dysart Haliburton which has minutes in it.

E:\HospitalIntelligenceR\roles\minutes\outputs\extracted\938_DYSART_ET_AL_HALIBURTON_HEALTH_SER



the 2028-01-01_board_minutes_yearonly.pdf is actually a schedule of meeting dates from sept 2025 to june 2028 so not sure but i suspect the extraction script picked up that june 2028 name



UNKNOWN_DATE_035_board_minutes.pdf

is a report Board Director Profile so definitely not minutes

2025-01-01_board_minutes_yearonly_v3.pdf

is a template for board skillls.  Not minutes

There are several file-naming issues coming out of the extraction process. My belief is that the extraction script attempted to use file names to date the document. But this seems to fail and often represents the date filed or approved. by the board, so not as accurate.  
We have determined that the normal process for dating a file will be from the date in the header inside the text of the minutes. All genuine board minutes carry the date of the meeting, as do all of the summary documents. 



Questions

1. Is it safe to move the 939 Holland Bloorview out of 938 Dysart? That will empty that 938 Dysart file.
2. We still need to clean up the file structure in extracted as we have folders that are duplicated, The FAC part of the name, the 3 digits that we named folders with is unique, however some hospitals have changed their names, so we get duplicate folder for hospital 938.  This is not an urgent adustment but we need a placeholder for resolution of this issue. I suspect its in the website extraction of minutes.
3. Not sure what you meant by placeholder files. I think the "somethingElse," although inelegant, is probably more accurate. It's clear that some hospitals put board-related files in the same area as minutes.
4. all three 939 files we identified Are NOT minutes or summaries 

