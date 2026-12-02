//------------------------------------------------------------------------------
// Authors : Anne-Sophie Robilliard & Romaine Loubes
// Date : 16/09/2026
// Aim : Define paths
//------------------------------------------------------------------------------

// Install pip-ssa
// net install github, from("https://haghish.github.io/github/")
// github install worldbank/pip


*Set local paths
global inputs "C:/Users/Lenovo/Dropbox/W2ID/Replication_Packages/Pre_Tax_Income_Series/Sub_Saharan_Africa/2026/data"
    global pip      "$inputs/pip"
	global ext  	"$inputs/ext"
	global shp		"$inputs/shp" // NEW (needed for 5-map_africa.do)
global GitHub "C:/Users/Lenovo/Documents/GitHub"
global Rpath   "C:\Program Files\R\R-4.5.1\bin\R.exe"

* Define further directories
global dir      "$GitHub/pretax-dina/Sub_Saharan_Africa"
global do       "$dir/code"
global work     "$dir/intermediate"
global output   "$dir/outputs"
global res      "$dir/outputs/Figures"

global up2026   "$inputs"
global africa26 "$output"

*= Flow of do files for 2026 WID SSA update

do $do/1a-wid-macro-ssa-2026.do      // Imports macro data from WID to create the wid-ssa-africa.dta
do $do/1b-pip-ssa-2026.do            // Imports inequality data PIP to create pip-ssa.dta
do $do/2a-surveys-corrected-2026.do  // Transforms consumption distributions into income distributions
do $do/2b-surveys-calibrated-2026.do // Corrects for under-sampling and misreporting at the top of the distribution by applying BFM 
do $do/2c-construct-dina-2026.do     // Expands data to 1980-2025 and rescales to National Accounts
do $do/2d-wid-ssa-2026.do            // Format database to fit update guidelines

exit

do $do/5-map_africa.do               // Maps Top 10 shares

clear

use $work/pip-ssa.dta, clear  
codebook iso year
gen iso_year = iso + "_" + string(year)
codebook iso_year

use $work/surveys-corrected.dta, clear    
codebook iso year
gen iso_year = iso + "_" + string(year)
codebook iso_year

use $work/surveys-calibrated.dta, clear  
codebook iso year
gen iso_year = iso + "_" + string(year)
codebook iso_year

use $work/construct-dina.dta, clear  
codebook iso year
gen iso_year = iso + "_" + string(year)
codebook iso_year

use $africa26/wid-ssa-2026.dta, clear  
codebook iso year
gen iso_year = iso + "_" + string(year)
codebook iso_year


cd $work

local files : dir "." files "*.dta"

foreach f of local files {
	display " "
	display "*== `f'"
	use "`f'", clear
	desc
	codebook iso year
}

