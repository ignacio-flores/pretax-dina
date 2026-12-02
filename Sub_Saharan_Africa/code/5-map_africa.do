//------------------------------------------------------------------------------
// Title : 5-map_africa.do
// Author : Anne-Sophie Robilliard
// Date : 16/09/2026
// Aim : créer une carte de l'Afrique 
//  1. converti le shapefile Africa en 2 fichiers Stata : africa.dta et africa_shp.dta
//  2. extrait les données pour le Sahara Occidental => westsahara.dta et westsahara_shp.dta
//  3. converti le shapefile monde de la WB en 2 fichiers Stata : world_ss_wa.dta et world_ss_wa_shp.dta
//  4. append les données du Sahara Occidental aux deux fichiers => world.dta et world_shp.dta
//  5. extrait l'Afrique de world.dta en utilisant la région (REGION_UN) => africa.dta
//  6. merge une base de top10 avec africa.dta
//  7. execute la commande : spmap top10 using world_shp
//------------------------------------------------------------------------------

*ssc install spmap, replace     
*ssc install geo2xy, replace     
*ssc install palettes, replace        
*ssc install colrspace, replace
*ssc install schemepack, replace
*set scheme white_tableau


*= 1. Shapefile Afrique : pour récupérer le Sahara Occidental
cd $shp
spshape2dta Africa, replace saving(africa)
// spshape2dta : translates a shapefile into 2 dta files filename.dta & filename_shp.dta
// creates two date bases : africa.dta & africa_shp.dta


*= 2. Extracts Western Sahara data from africa.dta & africa_shp.dta
use $shp/africa.dta, clear
 keep if _ID==760 // Western Sahara
 gen OBJECTID=760
 gen featurecla="Admin-0 country"
 gen LEVEL=2
 gen TYPE="Disputed"
 gen POP_EST=603253
 gen POP_YEAR=2017
 gen LASTCENSUS=-99
 gen ECONOMY="7. Least developed region"
 gen ISO_A2="EH" 
 gen ISO_A3="ESH" 
 gen ISO_A3_EH="" 
 gen ISO_N3="732" 
 gen UN_A3="732" 
 gen WB_A2="" 
 gen WB_A3=""
 gen CONTINENT="Africa" 
 gen REGION_UN="Africa"
 gen SUBREGION="Western Africa"
 gen REGION_WB="Sub-Saharan Africa"
 gen WB_NAME=COUNTRY
 gen WB_RULES="None" 
 gen WB_REGION="AFR"
save $shp/westsah.dta, replace

use $shp/africa_shp.dta, clear
 keep if _ID==760 // Western Sahara
save $shp/westsah_shp.dta, replace


*= 3. Shapefile Monde de la World Bank
* (voir https://blogs.worldbank.org/en/impactevaluations/making-visually-appealing-maps-stata-guest-post-asjad-naqvi)

cd $shp
spshape2dta WB_countries_Admin0_10m, replace saving(world_ss_ws)
// creates two date bases : world_ss_ws.dta & world_ss_ws.dta


*= 4. Appends Western Sahara data to world_ss_ws.dta & world_ss_ws_shp.dta
use $shp/world_ss_ws_shp.dta, clear // ajoute le shapefile pour le Sahara Occidental
 append using $shp/westsah_shp.dta
 drop if _ID==206|_ID==205|_ID==204|_ID==203|_ID==202|_ID==181 // drops Cabo Verde (206), Sao Tome (205), Comoros (204), Mauritius (203), Saint Helena (202), and Seychelles (181)
 sort _ID
save $shp/world_shp.dta, replace

use $shp/world_ss_ws.dta, clear // ajoute les données pour le Sahara Occidental
 drop NAME*
 append using $shp/westsah.dta
 drop if _ID==206|_ID==205|_ID==204|_ID==203|_ID==202|_ID==181 // drops Cabo Verde (206), Sao Tome (205), Comoros (204), Mauritius (203), Saint Helena (202), and Seychelles (181)
 sort _ID
save $shp/world.dta, replace


*= 5. Extracts africa.dta from world.dta
use $shp/world.dta, clear
keep if REGION_UN=="Africa"

// creates isoname and corrects a few country names
gen isoname=WB_NAME
 replace isoname="DR Congo" if isoname=="Congo, Democratic Republic of"
 replace isoname="Congo" if isoname=="Congo, Rep. of"
 replace isoname="Cote d'Ivoire" if isoname=="Côte d'Ivoire"
 replace isoname="Gambia" if isoname=="Gambia, The"
 replace isoname="Swaziland" if isoname=="eSwatini"
 replace isoname="Egypt" if isoname=="Egypt, Arab Republic of"
 replace isoname="Swaziland" if isoname=="eSwatini"
 replace isoname="Sao Tome and Principe" if isoname=="São Tomé and Príncipe"
tab isoname

save $shp/africa.dta, replace


*= 6. Generates a database of top10 shares for Africa using wid-ssa-2026.dta
use $africa26/wid-ssa-2026.dta, replace
 keep if widcode=="sptinc992j" & (p=="p90p100"|p=="p99p100")
 gen top10=100*value if p=="p90p100"
 gen top1=100*value if p=="p99p100"
 collapse (mean) top10 top1, by(iso year)
 
 rename iso ISO_A2
 merge m:m ISO_A2 using $shp/africa.dta
 
 tab isoname _merge if _m!=3
 gen id=_ID
 sort id
 
*= 7. Draws a map for Africa Brief 
forvalues y=1995(10)2025 {
#delimit ;
           spmap top10 using $shp/world_shp if year==`y', id(id) 
		   ocolor(white ..)    // couleur du contour des polygones
           fcolor(Blues)       // chlorométrie de remplissage de la carte = nuances de bleu
           ndocolor(none)      // couleur du contour des polygones avec données manquantes
           ndfcolor(dimgray)   // couleur de l'intérieur des polygones avec données manquantes 
           clmethod(custom)    // je choisis les différentes classes ou intervalles à représenter
           clbreaks(35 40 45 50 55 60 65 70) // les limites des classes d'intervalles 
           legend(on)          // je veux montrer la légende
           legend( title("{bf: Top 10 shares (%)}" "{bf: Africa, `y'}", size(small)) // titre de la légende 
                   position(7) // pour mettre la légende dans le coin gauche de la carte (les chiffres représentent la position des heures sur le cadran d'une horloge)
                   rowgap(0.5) // espace entre les blocs de couleur dans la légende
                   order(1 "[35 ; 40[" 2 "[40 ; 45[" 3 "[45 ; 50[" 4 "[50 ; 55[" 5 "[55 ; 60[" 6 "[60 ; 65[" 7 "[65 ; 70[") ) // étiquettes des classes d'intervalles  
		   caption("{it:Source: World Inequality Database}", height(2) size(2.0) color(black)) // note de bas de graphique
           label(data(africa) xcoord(_CX) ycoord(_CY) label(ISO_A3) size(*0.5 ..) pos(0) ) // j'ajoute des labels pour les pays

		   ;		  
#delimit cr
graph export "$res\map_top10_africa_`y'.png", as(png) replace
}

