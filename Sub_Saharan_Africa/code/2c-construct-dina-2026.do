//------------------------------------------------------------------------------
// Authors : Amory Gethin, Alix Myczkowski, Lucas Chancel, 
// Anne-Sophie Robilliard, Romaine Loubes
// Date : 16/09/2026
// Aim : Expands data to 1980-2025 and rescales to National Accounts
// Steps : 
// 1. Interpolate between years
// 2. Extrapolate to 1980-2025
// 3. Rescale to national accounts
// 4. Saves construct-dina.dta
// 5. Creates and saves wid-africa-construction.dta
//------------------------------------------------------------------------------


/*
Scenario codes
OO = original consumption series
AO = income series, benchmark income correction
AA = corrected income, benchmark scenarios
BB = corrected income, low correction scenarios
CC = corrected income, high correction scenarios
*/

// Keep main scenarios
use $work/surveys-calibrated, clear
drop if mi(p)
keep if inlist(scenario,"OO","AO","BO","CO","AA","BB","CC")
keep iso isoname year p a survey_code scenario

duplicates tag iso year p scenario, gen(dup)
assert dup==0
drop dup

// Normalize to average
bys iso year scenario: egen x=mean(a)
replace a=a/x

// Drop inconsistent figures
drop if isoname=="Nigeria" & year==1996 // NG 1996

// 1. Interpolate between years
keep iso year p a scenario
replace p=p/1000
reshape wide a, i(iso year scenario) j(p)
gen id=iso+scenario
encode id, gen(i)
xtset i year
tsfill

foreach var of varlist iso scenario{
	replace `var'=`var'[_n-1] if mi(`var')
}

gen construction="Survey" if !mi(a0)
 replace construction="Interpolation" if mi(a0)

forval p=0(1)99{
	bys iso scenario: ipolate a`p' year, gen(x)
	replace a`p'=x
	drop x
}

drop id i
reshape long a, i(iso year scenario construction) j(p)
label drop i

// 2. Extrapolate to 1980-2025
bys iso: egen max=max(year)
bys iso: egen min=min(year)

forval i=1/50{
	expand 2 if year==max, gen(new)
	replace year=year+`i' if new==1
	replace construction="Extrapolated" if new==1
	drop if year>2025                   //AS 2025
	drop new
}

forval i=1/50{
	expand 2 if year==min, gen(new)
	replace year=year-`i' if new==1
	replace construction="Extrapolated" if new==1
	drop if year<1980 & new==1          //AS 1980
	drop new
}

// Clean up
bys iso year scenario (p): replace a=(a[_n-1]+a[_n+1])/2 if !inrange(a,a[_n-1],a[_n+1]) & _n>1 & _n<_N
bys iso year scenario (p): assert a>a[_n-1] if _n>1
bys iso year scenario: egen x=mean(a)
replace a=a/x
drop x

// Generate shares
gen s=a*0.01

// Correct South Africa at the top using fiscal shares above p90
preserve
	use $ext/za_wid_gpinter, clear
	bys year (p): gen pop=cond(_n<_N,p[_n+1]-p,1-p)
	bys year: egen mean=sum(pop*a)
	replace a=a/mean
	replace p=0.99 if p>=0.99
	collapse (mean) a [pw=pop], by(year p)
	replace p=round(p*1e2,1)

	xtset p year
	tsfill
	bys p (year): ipolate a year, gen(x)
	replace a=x
	drop x
	
	forval y=2013/2025 { 				
		expand 2 if year==2012, gen(new)
		replace year=`y' if new==1
		drop new
	}

	gen s=a*0.01
	gsort year -p
	by year: gen ts=sum(s)
	
	keep year p s
	ren s s_fiscal

	keep if p>=90
	*tw con s year if p==99
	tempfile temp
	save `temp'
restore
merge m:1 year p using `temp', nogen

replace s=s_fiscal if iso=="ZA" & !mi(s_fiscal) & substr(scenario,-1,1)!="O"
bys iso year scenario (p): egen total=sum(s)
replace s=s+((1-total)/90) if p<90 & iso=="ZA" & substr(scenario,-1,1)!="O"
drop total s_fiscal

// Generate bracket averages and shares again
replace a=s/0.01

gsort iso year scenario -p
by iso year scenario: gen ts=sum(s)
gen bs=1-ts

*tw (con ts year if iso=="ZA" & scenario=="AA") ///
*	(con ts year if iso=="ZA" & scenario=="AO") ///
*	(con ts year if iso=="ZA" & scenario=="OO") if p==90

// Eritrea (ER): extrapolate using Ethiopian inequality
expand 2 if iso=="ET", gen(new)
replace iso="ER" if new==1
drop new

/*
// Zanzibar (ZZ): extrapolate using Tanzania inequality
expand 2 if iso=="TZ", gen(new)
replace iso="ZZ" if new==1
drop new
*/

// Merge with regions for imputations
merge m:1 iso year using "$work/wid-macro-ssa", keepusing(region2 npopa npopt) keep(master matched) nogen //ASR wid-macro-africa.dta is generated in 1a-wid-macro-africa.do
sort iso year scenario p

codebook p

ren region2 region
tab region

codebook iso
tab iso if region=="Middle Africa"

// Somalia (SO): extrapolate using Eastern Africa
preserve
keep if region=="East Africa"
collapse (mean) a s ts bs [pw=npopa], by(year scenario p)
gen iso="SO"
keep if year>=1980 //AS 1980 instead of 1990
tempfile temp
save `temp'
restore
append using `temp'

codebook iso

// Western Sahara (EH): extrapolate using Mauritania inequality // NOT in macro data
*expand 2 if iso=="MR", gen(new)
*replace iso="EH" if new==1
*drop new

drop npopa region
replace construction="Imputed" if inlist(iso,"ER","SO","ZZ")

*tw con ts year if iso=="GH" & p==90 & scenario=="AA"

codebook iso

// --------------------------------------------------------------------------------------------
// 3. Rescale to national accounts
// --------------------------------------------------------------------------------------------

// Merge with macro data and rescale to PPP national income
*drop if iso=="SS" & year<2008
*drop if iso=="ER" & year<1993
*drop if iso=="ZZ" & year<1990

merge m:1 iso year using $work/wid-macro-ssa, assert(matched using) //ASR wid-macro-ssa.dta is generated in 1a-wid-macro-ssa.do

assert year<1980 if _merge==2 //AS 1980 instead of 1990
drop if _merge==2
drop _merge
sort iso year scenario p

replace a=a*mean_p
order iso isoname year scenario p a s ts bs mean_p mean_m npopa npopt construction

compress
keep if scenario == "AA"
drop if iso == "africa-within" | iso == "africa-between"

// 4. Saves construct-dina.dta

save $work/construct-dina.dta, replace  
desc, s
codebook iso isoname year scen p


// 5. Creates and saves wid-africa-construction.dta

use $work/construct-dina.dta, replace
keep iso year construction
duplicates drop

merge 1:m iso year using $work/pip-ssa.dta, keepusing(survey_code)
duplicates drop
drop _merge

tab construction
compress
replace survey_code="" if construction!="Survey" // NG 1996, SC 2013 & SC 2018

preserve
	keep if construction=="Survey"
	gen surveys=string(year)
	bys iso (year): gen nb=sum(1)
	bys iso: egen N=max(nb)

	forvalues x = 1/10 {
		bys iso (year): replace surveys = surveys + ", " + surveys[_n+`x'] if nb==1 & `x'<N
	}

	keep if nb==1
	drop nb N

	tempfile surveys
	save `surveys'
restore

merge m:1 iso using `surveys'

drop _merge
save $africa26/wid-ssa-construction, replace

