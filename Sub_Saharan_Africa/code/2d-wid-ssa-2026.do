//------------------------------------------------------------------------------
// Authors : Amory Gethin, Alix Myczkowski, Lucas Chancel, 
// Anne-Sophie Robilliard, Romaine Loubes
// Date : 16/09/2026
// Aim : Format database to fit update guidelines
// Steps : 
// 1. SEND WID-AFRICA DATABASE TO GPINTER
// 2. Format and export database
// 3. Export the database
//------------------------------------------------------------------------------


// --------------------------------------------------------------------------------------------
// 1. SEND WID-AFRICA DATABASE TO GPINTER
// --------------------------------------------------------------------------------------------
*= IN : $work/construct-dina.dta

*	install.packages("haven")
*	install.packages("devtools")
*	devtools::install_github("world-inequality-database/gpinter")
*	install.packages("foreign")
*	install.packages("plyr")
*	install.packages("dplyr")
*	install.packages("plyr")
*	install.packages("gtools")
*library(foreign)
*library(plyr)
*library(dplyr)


local olddir "`c(pwd)'"
cd "$work"

rsource, terminator(END_OF_R) rpath("$Rpath") roptions(--vanilla)

library(haven)
library(gpinter)
library(gtools)

work <- getwd()        

percentiles <- c(
  seq(0, 99000, 1000), 
  seq(99100, 99900, 100),
  seq(99910, 99990, 10), 
  seq(99991, 99999, 1)
) / 1e5

data_input <- read_dta("construct-dina.dta")

unique(data_input$iso)

data_input$id <- paste(data_input$iso, data_input$year, sep="_")
					   
data_input$p <- data_input$p / 1e2

output <- data.frame()

distributions <- unique(data_input$id)
output <- list()

for (d in distributions) {

  cat(paste(d, "\n"))

  data_country_year <- subset(data_input, id == d)

  dist <- shares_fit(
    p = data_country_year$p,
    average = data_country_year$mean_p[1],
    bracketavg = data_country_year$a,
    fast = TRUE,
    top_model = "pareto"
  )
  
  tabulation <- generate_tabulation(dist, percentiles)
  result <- data.frame(tabulation[1:9], gini(dist))
  result$id <- d
  colnames(result) <- c("p","t","ts","bs","s","ta","ba","a","b","gini","id")
  
  output[[d]] <- result
}

output <- do.call(rbind, output)
rownames(output) <- NULL

current_date <- Sys.Date()
formatted_date <- format(current_date, "%d %B, %Y")
data_label <- paste("Data generated on", formatted_date)

write_dta(output, file.path(work, "dina-ssa-gpinter.dta"))

END_OF_R

cd "`olddir'"
 
*= OUT : $work/dina-africa-gpinter.dta

// -------------------------------------------------------------------------- //
// 2. Format and export database
// -------------------------------------------------------------------------- //


use $work/dina-ssa-gpinter, clear 
desc, s
codebook id p

duplicates drop id p, force
order id p a t s ts bs ta ba b gini
replace p=p*100
sort id p

// Compute average
gen x=ta if p==0
bys id: egen avg=mean(x)
drop x

// Bracket avgs, thresholds, shares
preserve
	keep id p a t s
	bys id (p): gen perc="p"+string(p)+"p"+string(p[_n+1]) if _n<_N
	bys id (p): replace perc="p"+string(p)+"p100" if _n==_N
	drop p
	renvars a t s / aptinc992j tptinc992j sptinc992j
	renvars a t s, pref(value)
	reshape long value, i(id perc) j(widcode) string
	save $work/brackets, replace
	codebook perc
restore

// Key percentile groups: 127 gpercentiles + bottom 50% (p0p50), middle 40% (p50p90), top 10% (p90p100), top 1% (p99p100)
preserve
	replace p=round(p*1e3,1)
	keep id p avg ts t

	gen aa=1-ts if p==50000 //  bottom 50
	bys id: egen p0p50share=mean(aa)
	drop aa
	gen long p0p50Y=p0p50share*avg/(0.5)

	gen aa=1-ts if p==90000 // middle 40
	bys id: egen p50p90share=mean(aa)
	replace p50p90share=p50p90share-p0p50share
	drop aa
	gen long p50p90Y=p50p90share*avg/(0.4)

	gen aa=ts if p==90000 // top 10
	bys id: egen p90p100share=mean(aa)
	drop aa
	gen long p90p100Y=p90p100share*avg/(0.1)

	gen aa=ts if p==99000 // top 1
	bys id: egen p99p100share=mean(aa)
	drop aa
	gen long p99p100Y=p99p100share*avg/(0.01)

	keep id p0p50* p50p90* p90p100* p99p100*
	bys id: keep if _n==1
	reshape long p0p50 p50p90 p90p100 p99p100, i(id) j(Y) string
	foreach var in p0p50* p50p90* p90p100* p99p100* {
		rename `var' x`var'
	}
	reshape long x, i(Y id) j(new) string
	replace Y="aptinc992j" if Y=="Y"
	replace Y="sptinc992j" if Y=="share"
	rename Y widcode
	rename new perc
	rename x value

	save $work/key, replace
	codebook perc
restore

use $work/brackets, clear
 append using $work/key
codebook perc

// Identifiers
split id, parse(_)
renvars id1-id2 / iso year
destring year, replace

drop id
keep iso year perc widcode value
sort iso year perc widcode value
order iso year perc widcode value
ren perc p

// Merge with metadata
merge m:1 iso year using $africa26/wid-ssa-construction, assert(matched using) keep(matched) nogen

gen method = "Figures are obtained by correcting survey tabulations provided by the World Bank (PIP) " + ///
	"to account for conceptual discrepancies and the underrepresentation of top incomes."
replace method = "Figures are obtained by combining survey tabulations provided by the World Bank (PIP) " + ///
	"with top fiscal income shares available from WID.world." if iso == "ZA"

replace method = method + " Surveys are available for the following years: " + surveys + "." if !mi(surveys)
replace method = method + " Income shares are interpolated linearly when surveys are available at the beginning " ///
	+ "and at the end of a given period. Inequality series are extrapolated backwards to 1980 and forwards to 2025 " ///
	+ "by keeping income shares constant when no data is available for these years." if !mi(surveys)

replace method = "Inequality series are imputed by assuming that income shares are the same as in Ethiopia." if iso == "ER"
replace method = "Inequality series are imputed by taking the average income shares of Eastern African countries." if iso == "SO"
replace method = "Inequality series are imputed by assuming that income shares are the same as in Tanzania." if iso == "ZZ"


// 3. Export the database
gen source = `"[URL][URL_LINK]https://doi-org.proxy.bu.dauphine.fr/10.1016/j.worlddev.2022.106162"'
gen currency = ""
gen author = "CCGMR_2026"

order method, after(source)

keep iso year p widcode value source method currency author

*drop if iso=="ZZ" // drops Zanzibar

compress
*save "$wid_export/Africa/2019_06/africa-cgm2019.dta", replace
*save "$wid_export/Africa/2020_10/africa-robi2020.dta", replace
*save "$wid_export/Africa/2021_08/africa-robi2021.dta", replace
*save "$wid_export/Africa/2022_09/africa-robi2022.dta", replace
*save "$africa24/wid-africa-2024.dta", replace
save $africa26/wid-ssa-2026.dta, replace

/*
tw con value year if iso == "CI" & p == "p90p100" & widcode == "sptinc992j", yla(0.4(0.02)0.6)
tw con value year if iso == "ZA" & p == "p90p100" & widcode == "sptinc992j", yla(0.4(0.02)0.7)
tw con value year if iso == "DZ" & p == "p90p100" & widcode == "sptinc992j", yla(0.4(0.02)0.7)
*/
