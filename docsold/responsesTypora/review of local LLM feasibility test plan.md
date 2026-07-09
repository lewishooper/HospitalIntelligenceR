## review of local LLM feasibility test plan

I have read the plan and note the following:

Under section 2, Benefits and Risks and specifically Risks. Because the GPU is somewhat limited, would we be better off using it only to distinguish which files are MinutesOnly, and which are something else?  We might be able to do this without OCR. If they are minutes only, there is no need for the LLM to attempt extraction, or define where extraction should begin and end; that can be done in R.

Then we could do a second run, with different paramters/prompts on the Somethingelse files. Here there is a deeper analysis. Looking for the beginning and ending of a Board Minute file. 



In both cases, the prompt may need to emphasize that this is a meeting of the full board, and not a committee of the board.

Otherwise, this looks like a well-documented and testable plan



