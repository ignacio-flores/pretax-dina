//------------------------------------------------------------------------------
// Authors : Amory Gethin, Alix Myczkowski, Lucas Chancel, 
// Anne-Sophie Robilliard, Romaine Loubes
// Date : 16/09/2026
// Aim : Imports macro data from WID to create the wid-macro-ssa.dta
// Steps : 
// 1. Imports macro data from WID using wid command
// 2. Merges with import-country-codes-output.dta
// 3. Keeps obs from region1 = Africa & region5 = SSA
// 4. Drop obs from Saint Helena
// 5. Saves wid-macro-africa.dta
//------------------------------------------------------------------------------

clear

*== pour obtenir la liste des iso des pays d'ASS
*use "C:\Users\robilliard\Dropbox\WIL\W2ID\Country-Updates\National_Accounts\Update_2025\import-country-codes-output.dta", clear
*keep if region2=="East Africa"|region2=="Middle Africa"|region2=="South Africa"|region2=="West Africa"
*levelsof(iso), local(isocodes) clean

// Import macro data from WID for SSA countries

wid, ind(anninc npopul xlceup xlceux inyixx) ages(999 992) years(1980(1)2025) areas(AO BF BI BJ BW CD CF CG CI CM CV DJ ER ET GA GH GM GN GQ GW /*
*/ KE KM LR LS MG ML MR MU MW MZ NA NE NG RE RW SC SD SH SL SN SO SS ST SZ TD TG TZ UG YT ZA ZM ZW ZZ)

*= anninc999i = national income per capita
*= npopul999i = population
*= npopul992i = adult population
*= xlceup999i = ppp exchange rate
*= xlceux999i = market exchange rate
*= inyixx999i = price index
**All monetary amounts are in local currency at 2023 constant prices (cf Gaston's email of 22 May 2024 "WID Macro Update 2024")

desc, s
drop if year<1980
rename variable widcode
rename country iso
keep if strlen(iso)==2
codebook iso widcode year age pop
duplicates drop
desc, s

levelsof widcode, local(wc)
foreach x in `wc' {
 preserve
 keep if widcode=="`x'"
 rename value `x'
 drop widcode
 tempfile temp_`x'
 save `temp_`x'', replace
 restore
 }
 
use `temp_anninc999i', clear
 merge 1:1 iso year using `temp_npopul992i', nogen
 merge 1:1 iso year using `temp_npopul999i', nogen
 merge 1:1 iso year using `temp_xlceup999i', nogen
 merge 1:1 iso year using `temp_xlceux999i', nogen
 merge 1:1 iso year using `temp_inyixx999i', nogen

renvars anninc999i npopul992i npopul999i xlceup999i xlceux999i inyixx999i / mean_l npopa npopt ppp mer defl

// Convert to constant International euros (PPP) and constant euros (MER) - base year is 2023
/* Gaston's email of 22 May 2024 "WID Macro Update 2024"
    1. To get real PPP: divide ALL the series by the PPP exchange of 2022
    2. To get nominal PPP: multiply ALL the series by series of price index, then divide by series of PPP
    3. To get real market: divide ALL the series by the market exchange of 2022
    4. To get nominal market: multiply ALL the series by series of price index, then divide by series of market
*/

gen mer_y2025=mer if year==2025
bys iso: egen mer_2025=min(mer_y2025)

gen ppp_y2025=ppp if year==2025
bys iso: egen ppp_2025=min(ppp_y2025)

gen mean_m=mean_l/mer_2025 // Real market
gen mean_p=mean_l/ppp_2025 // Real PPP

drop mer_2025 ppp_2025

// Merge with country names and regions
merge m:1 iso using $up2026/import-country-codes-output.dta

keep if region5=="Sub-Saharan Africa" // keeps SSA countries
drop if iso=="SH"         // drops Saint Helena (Territoire britannique d'outre-mer)
drop if iso=="ZZ"         // drops Zanzibar (part of Tanzania)
tab iso _m

keep if strlen(iso)==2
sort iso year
keep if inrange(year,1980,2025)

drop _merge

// Clean up
tab shortname if mi(npopa)
tab shortname if mi(npopt)
tab shortname if mi(mean_m)

drop if mi(npopa)|mi(npopt)|mi(mean_m)

ren shortname isoname
order iso isoname year mean_l mean_p mean_m npopa npopt ppp mer defl region*
compress
save $work/wid-macro-ssa.dta, replace

