//------------------------------------------------------------------------------
// Authors : Amory Gethin, Alix Myczkowski, Lucas Chancel, 
// Anne-Sophie Robilliard, Romaine Loubes
// Date : 16/09/2024
// Aim : Imports inequality data PIP to create pip-africa.dta
// Steps : 
// 1. Imports SSA PIP data from PIP using pip command 				 => pip_ssa.dta
// 2. Merges with world_100bin.dta 									 => pip_ssa_raw.dta
// 3. Executes Gpinter R code to generate 127 g-percentiles (or not) => pip_world_gp.dta
// 4. Makes some corrections                                         => pip-africa.dta
//------------------------------------------------------------------------------

// --------------------------------------------------------------------------------------------
// IMPORT PIP INEQUALITY DATA
// --------------------------------------------------------------------------------------------

clear

// 1. Imports PIP data from PIP using pip command
// --------------------------------------------------------------------------------------------

pip, povline(3.0) country(AGO BDI BEN BFA BWA CAF CIV CMR COD COG COM CPV DJI ETH GAB GHA GIN GMB GNB GNQ KEN LBR LSO MDG MLI MOZ MRT MUS MWI NAM NER NGA RWA SDN SEN SLE SSD STP SWZ SYC TCD TGO TZA UGA ZAF ZMB ZWE) year(all)        
// povline(3.0) is needed to ensure that the unit is consistent with the variable label (poverty line in 2021 PPP US$ per capita per day)
	keep if reporting_level=="national"   // 2 observations deleted
	sort country_code year poverty_line
	duplicates drop                       // 0 observations are duplicates
	decode welfare_type, gen(v1)          // Numeric variable to string variable
	drop welfare_type
	rename v1 welfare_type
	keep country_code year survey_acronym welfare_type ppp cpi mean gini
save $work\pip_api_ssa.dta, replace

// 2. Merges with world_100bin.dta (downloaded from https://datacatalog.worldbank.org/search/dataset/0063646)
// --------------------------------------------------------------------------------------------
use $pip\world_100bin, clear 
desc, s
// downloaded from https://datacatalog.worldbank.org/search/dataset/0063646 on 15-10-25

keep if reporting_level==1                // national, 10,600 observations deleted
drop reporting_level

kountry country_code, from(iso3c) to(iso2c)
rename _ISO2C_ iso

merge m:1 iso using $up2026/import-country-codes-output.dta
keep if region5=="Sub-Saharan Africa" // keeps SSA countries
drop if iso=="SH"         // drops Saint Helena (Territoire britannique d'outre-mer)
drop if iso=="ZZ"         // drops Zanzibar (part of Tanzania)
codebook country_code
drop _merge

merge m:1 country_code year welfare_type using $work\pip_api_ssa.dta

duplicates tag country_code year welfare_type percentile, gen(dup)  // 0 observations deleted
tab dup
drop if dup!=0

gen p = percentile - 1
replace p = p/100
sum p

rename mean mean_USD

gen threshold  = quantile*ppp*cpi                         // upper threshold in LCU
gen bracketavg = avg_welfare*ppp*cpi                      // bracket average in LCU
bys country_code year: egen mean_LCU = mean(bracketavg)   // average income in LCU ASR-16-10-25
*gen bracketavg = mean_LCU*welfare_share/pop_share        // bracket average in LCU => generates inconcistencies

gen iso_year = country_code +"_"+string(year)

keep iso_year country_code year welfare_type survey_acronym mean* gini p percentile threshold bracketavg quantile welfare_share
order country_code year p threshold bracketavg 
sort country_code year p

replace bracketavg = threshold/2 if percentile==1 & threshold==bracketavg
 
gen lower_threshold = threshold[_n-1] if iso_year==iso_year[_n-1]
 replace lower_threshold = 0 if p==0 // sinon missing par construction ASR-16-10-25
drop threshold
rename lower_threshold threshold

order country_code year p threshold bracketavg 
sort country_code year p

gen avg_eq_thr = string(bracketavg)==string(threshold)  // ASR-16-10-25
tab iso_year if avg_eq_thr
tab percentile if avg_eq_thr

duplicates tag iso_year threshold, gen(dup_thr)
tab iso_year if dup_thr
tab percentile if dup_thr

duplicates tag iso_year bracketavg, gen(dup_avg)
tab iso_year if dup_avg
tab percentile if dup_avg

codebook iso_year

sort iso_year percentile

replace bracketavg = threshold*1.0001 if avg_eq_thr //(99 real changes made) ASR-16-10-25

drop if threshold==threshold[_n-1]    //(98 observations deleted) ASR-16-10-25
drop if bracketavg==bracketavg[_n-1]  //(0 observations deleted) ASR-16-10-25

gen avg_eq_upp = string(threshold[_n+1])==string(bracketavg)
replace bracketavg = (threshold + threshold[_n+1])/2 if avg_eq_upp & iso_year==iso_year[_n+1]  //(0 real changes made) ASR-16-10-25

save $work\pip_ssa_raw.dta, replace


// 3. Executes Gpinter R code to generate 127 g-percentiles (or not) => pip_ssa_gp.dta
// --------------------------------------------------------------------------------------------

*= IN  : pip_ssa_raw.dta
*= OUT : pip_ssa_gp.dta
cap erase $work\pip_ssa_gp.dta


cd "$work"
*	install.packages("haven")
*	install.packages("devtools")
*	devtools::install_github("world-inequality-database/gpinter")

rsource, terminator(END_OF_R) rpath("$Rpath") roptions(--vanilla)

library(haven)
library(gpinter)

user <- Sys.getenv("USERNAME")

file <- "pip_ssa_raw.dta"
output <- "pip_ssa_gp.dta"

data <- read_dta(file)

percentiles_output <- c(
  seq(0, 0.99, 0.01), 
  seq(0.991, 0.999, 0.001), 
  seq(0.9991, 0.9999, 0.0001), 
  seq(0.99991, 0.99999, 0.00001) 
)

allcount = data.frame()

data$combi = paste(data$country_code, data$year, data$welfare_type)

for (combi in unique(data$combi)){

  cat(sprintf("Processing %s\n", combi))  
  
  data_combi = data[data$combi==combi,]

  distribution <- tabulation_fit(
    p = data_combi$p,
    thr = data_combi$threshold,
    bracketavg = data_combi$bracketavg,
    average = data_combi$mean_LCU[1]
  )
  
  tabulation <- generate_tabulation(distribution, percentiles_output)
  
  tabulation1 <- data.frame(tabulation[1:9])
  colnames(tabulation1) <- c("p","t","ts","bs","s","ta","ba","a","b")
  tabulation1$country         = data_combi$country_code[1]
  tabulation1$year            = data_combi$year[1]
  tabulation1$survey_code     = data_combi$survey_acronym[1]
  tabulation1$mean_LCU        = data_combi$mean_LCU[1]
  tabulation1$gini            = data_combi$gini[1]
  tabulation1$type            = data_combi$welfare_type[1]
  
  allcount = rbind(allcount, tabulation1)
}

write_dta(allcount, output)

END_OF_R
cd "$do"


*=============================================================================


// 4. Makes some corrections                                         => pip-ssa.dta
// --------------------------------------------------------------------------------------------

use $work\pip_ssa_gp.dta, clear
desc, s
codebook p 

label variable p  "percentile"
label variable t  "threshold"
label variable ts "top share"
label variable bs "bottom share"
label variable s  "bracket share"
label variable a  "bracket average"
label variable ta "top_average"
label variable ba "bottom_average"
label variable b  "invpareto"

kountry country, from(iso3c) to(iso2c)
drop country
rename _ISO2C_ iso

kountry iso, from (iso2c) geo(un)
rename NAMES_STD isoname
rename GEO region1

kountry iso, from (iso2c) geo(undet)
drop NAMES_STD
rename GEO region2

order isoname year region1 p a t s ts bs ta ba b gini
replace p = round(p*100000,1)

gen db="PIP"
gen iso_year=iso+"_"+string(year)

gen id=db+"_"+iso+"_"+string(year)
gen scale="capi" if db=="PIP"

desc, s
keep if region1=="Africa" & year>=1980
sort iso year id

codebook iso id
tab db

// Corrections (see PIP & Povcal economy-years added for Africa) TO BE CHECKED
replace year=2017 if year==2018 & iso=="TZ" & db=="PIP"
 gen removed_and_doc=(iso_year=="CF_2003")|(iso_year=="LS_2010")|(iso_year=="NG_2009")|(iso_year=="ZA_1996")                       // Removal documented in Update
*gen removed_no_doc=(iso_year=="SO_2017")|(iso_year=="SS_2016")|(iso_year=="ZW_2019")                                              // Undocumented removal
 gen removed_too_old=(iso_year=="ET_1981")|(iso_year=="GW_1991")|(iso_year=="NA_1993")|(iso_year=="RW_1984")|(iso_year=="SL_1989") // In Povcal but not in PIP
 gen removed_in_pip=removed_and_doc+removed_too_old


// Filter welfare concepts
tab type
replace type="ninc" if type=="income"
replace type="cons" if type=="consumption"
tab type

// Filter population types // ASR-30-08-24 no pop variable
*drop if pop=="All, excl. nomadic (30%) of pop"

// Filter scales // ASR-30-08-24 not necessary since all data from PIP => all capi
/*
tab1 unit_analysis unit_sharing scale
 replace scale="hous" if unit_analysis=="Household"
 replace scale="capi" if unit_sharing=="Person"
 replace scale="capi" if scale=="Per capita"
 replace scale="adul" if scale=="Household adult eq"
 replace scale="sqrt" if scale=="Household eq, sqrt (not adult eq)"
 */
tab scale

// Filter data sources WYD duplicated sources
gen distrib=isoname+string(year)+type+scale

gen x=1 if db=="Povcal"
bys distrib: egen povcal=mean(x)

duplicates tag distrib p, gen(dup)
drop if povcal==1 & db=="LM-WPID"

drop distrib

// Clean up
keep id db iso isoname year p a s t ta ba ts bs type scale survey_code mean_LCU
sort iso year id p
compress

compress
save $work/pip-ssa.dta, replace 
desc, s
codebook isoname year p
