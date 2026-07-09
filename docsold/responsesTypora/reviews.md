June 19 2026

### reviews 

Before we make any changes to the code in minutes classify. R lets us understand what we are trying to do here with the Minutes_Classify.r

There appear to be numerous misclassifications in the data

London 936 unknown_date-001Board minutes are listed as summary when they're actually minutes. 
the issue with this one is that how they write motions is different

"The Board of Directors APPROVED by GENERAL CONSENT the Consent Agenda found in section 6  of the package for the 31 January 2024 Board Meeting. "

Is an acceptable motion

for FAC 888 New liskard UNKNOWN_DATE_012_board_minutes.pdf is listed as summary minutes because has motions=false

but uses the following format

"That the meeting move in-camera at 1913 hours. That the meeting move in-camera at 1913 hours. Decision Date:  Mover:  Seconder:  Outcome:  May 28, 2024 Walter  Humeniuk Derrick Wardell Approved"

858 Michale geron or Toronto East General all appear to carry the title as summary in the header, but clearly contain a great deal of detail.  These documents, even though they seem to follow an identical format, are being assigned different doc_class "mixed, minutes, summaries"

### request

Before we go any further. Please create for me a little R script. ReviewFile.R.

That will, when given the FAC of a hospital, pick a random number of files from the extraction folder and give me the following data,

FAC, Hospital name, fileName, suggested doc_Type, and the first 500 words from the random PDF

keep it simple but let me adjust both the Random Number of files being picked and the number of words to be extracted from the file. 



