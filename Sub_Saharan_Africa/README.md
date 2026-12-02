# Example region

* Input Folder:

"Dropbox\\W2ID\\Replication\_Packages\\Pre\_Tax\_Income\_Series\\Sub\_Saharan\_Africa\\2026\\data\\"



Software and Dependencies:

* Stata with wid, pip, 
* R with gpinter



Define paths in 0-master.do 

* set path to R
* set path to Dropbox



Scripts and final outputs

* Run in numerical order 1a-wid-macro.do to 2d-wid-ssa-2026.do
* 5-map\_africa not necessary to reproduce the final output
* Final WID DINA series for Sub-Saharan Africa in outputs/wid-ssa-2026.dta



Verify the output:

* All shares in outputs/wid-ssa-2026.dta are identical to the SSA 2026 pre-tax sumbission saved in "...\\Dropbox\\W2ID\\Country-Updates\\Africa\\2026\_11\\wid-ssa-2026.dta"
* Small differences in averages and thresholds (up to 2%), this is due to changes in macro variables donwloaded with the WID command

