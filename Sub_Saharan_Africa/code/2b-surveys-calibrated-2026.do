//------------------------------------------------------------------------------
// Authors : Amory Gethin, Alix Myczkowski, Lucas Chancel, 
// Anne-Sophie Robilliard, Romaine Loubes
// Date : 16/09/2026
// Aim : Corrects for under-sampling and misreporting at the top of the distribution by applying BFM 
// Steps : 
// 1. Generate theoretical profiles
// 2. Correct surveys using profiles
// 3. Saves surveys-calibrated.dta 
//------------------------------------------------------------------------------


// --------------------------------------------------------------------------------------------
// MODEL CORRECTION PROFILES USING A PARETO DISTRIBUTION TYPE II (Lomax distribution)
// --------------------------------------------------------------------------------------------

/*
The CDF of Lomax is p = (1 + (x-mu)/sigma) ^ (-gamma)
The quantile function is therefore x = mu + sigma * (p^(1/gamma)-1)
Mu, sigma and alpha can be estimated using non-linear least squares
*/

// --------------------------------------------------------------------------------------------
// 1. Generate theoretical profiles
// --------------------------------------------------------------------------------------------

clear
set obs 100
gen p=_n-1

gen coefB = 1 + 0.6*(p/100)^(1/0.05)
gen coefA = 1 + 0.9*(p/100)^(1/0.05)
gen coefC = 1 + 1.2*(p/100)^(1/0.05)

tw con coefA coefB coefC p if p>=80

replace p=p*1000

save $work/coef-survey-fiscal-model, replace


// --------------------------------------------------------------------------------------------
// 2. Correct surveys using profiles
// --------------------------------------------------------------------------------------------


// Merge with surveys
use $work/surveys-corrected, clear // 100 percentiles
keep if type=="cons"

duplicates tag iso year scen p, gen(dup)
assert dup==0
drop dup

keep id db iso isoname year scen p a survey_code
keep if inlist(scen,"A","B","C")
bys id (p): assert a<=a[_n+1] if _n<_N

gen scen2="Original"

// Aggregate upper percentiles
replace p=p/1e5
bys id (p): gen popshare=cond(_n<_N,(p[_n+1]-p),1-p)
replace p=.99 if p>.99
collapse a [pw=popshare], by(id db iso isoname year scen* survey_code p)
replace p=round(p*1e5,1)

merge m:1 p using $work/coef-survey-fiscal-model, nogen assert(matched)
sort id p

// Correct distributions with multiple scenarios
foreach var of varlist coef*{
preserve
	keep if scen2=="Original"
	replace a=a*`var'
	replace scen2=substr("`var'",-1,1)  //A,B,C
	tempfile `var'
	save ``var'', replace
restore
append using ``var''
}

drop coef*
sort id scen2 p

bys id scen2 (p): replace a=a[_n-1]+0.0001 if a<=a[_n-1] & _n>1

bys id scen2 (p): gen popshare=cond(_n<_N,(p[_n+1]-p)/1e5,1-p/1e5)
bys id scen2: egen mean_a=sum(popshare*a)
replace a=a/mean_a

gen s=a*pop

// Consistency checks
bys id scen2: egen x=sum(s)
ta x
drop x

gen type="cons"
gen scale="capi"

gsort id scen2 -p
by id scen2: gen ts=sum(s)
gen bs=1-ts
sort iso year id scen2 p

ren mean_a mean_LCU

// Add original consumption series
gen tokeep=1
append using $work/surveys-corrected 
drop if tokeep==. & scen!="Original"
drop if tokeep==. & type!="cons"
drop tokeep
replace scen2="Original" if mi(scen2) & scen=="Original"

// Combine scenarios into one variable
gen corr="Survey" if scen=="Original" & scen2=="Original"
replace corr=scen+"_"+scen2 if corr!="Survey"

replace id=db+"_"+iso+"_"+string(year)+"_"+type+"_"+survey_code+"_"+corr

keep id db iso isoname year corr p a s ts bs scale type survey_code mean_LCU scen scen2
order id db iso isoname year corr p a s ts bs scale type survey_code mean_LCU scen scen2

replace scen="O" if scen=="Original"
replace scen2="O" if scen2=="Original"

gen scenario=scen+scen2

save $work/surveys-calibrated, replace
desc, s
codebook iso year scen p

exit

// --------------------------------------------------------------------------------------------
// LOOK AT THE RESULTS
// --------------------------------------------------------------------------------------------

use $work/surveys-calibrated, clear

gen tokeep=0
replace tokeep=1 if iso=="UG"
replace tokeep=1 if iso=="GH"
replace tokeep=1 if iso=="ZA"
replace tokeep=1 if iso=="MG"
keep if tokeep==1

replace p=0 if p<=49000
replace p=1 if inrange(p,50000,90000)
replace p=2 if inrange(p,90000,100000)
collapse (sum) s, by(iso year p scenario)
replace s=s*100
reshape wide s, i(iso year p) j(scenario) string

tw	(line sAA sBB sCC year if iso=="UG", lw(medthick) lcol(navy gs8 gs8) lpat(solid shortdash shortdash)) ///
	(line sAA sBB sCC year if iso=="MG", lw(medthick) lcol(cranberry gs8 gs8) lpat(solid shortdash shortdash)) ///
	(line sAA sBB sCC year if iso=="ZA", lw(medthick) lcol(dkgreen gs8 gs8) lpat(solid shortdash shortdash)) ///
	if p==0, xla(1980(5)2015) yla(0(5)30) xt("") legend(pos(6) col(4)) t("`c'") legend(off)

tw	(line sAA sBB sCC year if iso=="UG", lw(medthick) lcol(navy gs8 gs8) lpat(solid shortdash shortdash)) ///
	(line sAA sBB sCC year if iso=="CI", lw(medthick) lcol(cranberry gs8 gs8) lpat(solid shortdash shortdash)) ///
	(line sAA sBB sCC year if iso=="ZA", lw(medthick) lcol(dkgreen gs8 gs8) lpat(solid shortdash shortdash)) ///
	if p==1, xla(1980(5)2015) yla(20(5)60) xt("") legend(pos(6) col(4)) t("`c'") legend(off)

tw	(line sAA sBB sCC year if iso=="UG", lw(medthick) lcol(navy gs8 gs8) lpat(solid shortdash shortdash)) ///
	(line sAA sBB sCC year if iso=="CI", lw(medthick) lcol(cranberry gs8 gs8) lpat(solid shortdash shortdash)) ///
	(line sAA sBB sCC year if iso=="ZA", lw(medthick) lcol(dkgreen gs8 gs8) lpat(solid shortdash shortdash)) ///
	if p==2, xla(1980(5)2015) yla(30(5)70) xt("") legend(pos(6) col(4)) t("`c'") legend(off)

keep if iso=="UG"
tw	(con sOO year) ///
	(line sAA sBB sCC year, lw(medthick) lcol(cranberry gs8 gs8) lpat(solid shortdash shortdash)) ///
	if p==0, xla(1980(5)2015) yla(0(5)30) xt("") legend(pos(6) col(4)) t("`c'") legend(off)

tw	(con sOO year ) ///
	(line sAA sBB sCC year, lw(medthick) lcol(cranberry gs8 gs8) lpat(solid shortdash shortdash)) ///
	if p==1, xla(1980(5)2015) yla(20(5)60) xt("") legend(pos(6) col(4)) t("`c'") legend(off)

tw	(con sOO year ) ///
	(line sAA sBB sCC year, lw(medthick) lcol(cranberry gs8 gs8) lpat(solid shortdash shortdash)) ///
	if p==2, xla(1980(5)2015) xt("") legend(pos(6) col(4)) t("`c'") legend(off)
