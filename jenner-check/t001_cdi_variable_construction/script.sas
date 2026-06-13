/********************************************************************************/
/* CDI variable construction + block-group suppression flagging                 */
/*                                                                              */
/* Derived from cdi_construction_s1.sas (CMSgov/community-deprivation-index):   */
/*   - the calculated-variable arithmetic from %calcvars (Educ_12less_perc,     */
/*     Unemp_perc, Fam_bel_pov_perc, Pop_bel_150_pov_perc)                      */
/*   - the FIPS_BG geography formatting put(GEOID, z12.)                         */
/*   - the GQ / PH / GQ-PH suppression flagging block                           */
/*   - the PROC CONTENTS / PROC PRINT / PROC FREQ checks                         */
/*                                                                              */
/* The sample carries the repo's own Census variable names (B15003_*,           */
/* B23025_*, B17010_*, C17002_*, B01001_001, B25032_001, B09019_*) so the        */
/* original calculation logic runs unchanged against a 10-block-group sample.   */
/* The block-group Census 5-year-estimate file is inlined as DATALINES so the    */
/* bundle is self-contained (replacing the %impcsv PROC IMPORT of an external    */
/* <PATH-TO-INPUT-CENSUS-CSV-DATA> file).                                        */
/********************************************************************************/

data BG_raw;
    input GEOID B15003_001 B15003_002 B15003_003 B15003_004 B23025_002 B23025_005
          B17010_001 B17010_002 C17002_001 C17002_002 C17002_003 C17002_004 C17002_005
          B01001_001 B25032_001 B09019_001 B09019_026;
    datalines;
10010201001 520 18 7 5 410 38 260 21 1840 40 55 70 80 1850 760 1850 12
10010201002 480 6 3 3 360 15 240 9 1610 12 18 24 30 1620 690 1620 640
10010201003 95 1 0 1 60 4 48 6 90 8 10 12 14 80 22 80 5
10010202001 640 22 11 8 500 46 320 28 2010 55 72 88 95 2050 840 2050 18
10010202002 310 28 16 9 250 40 150 30 980 60 75 90 110 990 410 990 360
10010202003 720 9 4 3 560 18 360 12 2240 18 25 33 40 2260 930 2260 22
10010203001 455 16 8 6 355 33 228 19 1420 42 52 63 73 1430 590 1430 15
10010203002 280 24 14 8 220 34 140 26 880 53 66 79 92 890 370 890 310
10010203003 510 11 5 4 400 21 255 14 1590 22 30 38 46 1600 660 1600 16
10010204001 88 2 1 0 55 5 44 7 82 7 9 11 13 75 20 75 4
;
run;

title "block-group Census sample";
title2 "Contents";
proc contents data=BG_raw varnum;
run;

/********************************************************************************/
/* CALCULATE VARIABLES (from %calcvars) + FLAG FOR SUPPRESSION                   */
/********************************************************************************/
data BG_vars;
    set BG_raw;

    /* Clean up geo variable (BG level) */
    length FIPS_BG $12;
    FIPS_BG = put(GEOID, z12.);

    ***** Educ_12less_perc *****;
    if B15003_001 ne 0 then Educ_12less_perc = (sum(B15003_002, B15003_003, B15003_004)) / B15003_001;
    else if B15003_001 = 0 then Educ_12less_perc = 0;

    ***** Unemp_perc *****;
    if B23025_002 ne 0 then Unemp_perc = B23025_005 / B23025_002;
    else if B23025_002 = 0 then Unemp_perc = 0;

    ***** Fam_bel_pov_perc *****;
    if B17010_001 ne 0 then Fam_bel_pov_perc = B17010_002 / B17010_001;
    else if B17010_001 = 0 then Fam_bel_pov_perc = 0;

    ***** Pop_bel_150_pov_perc *****;
    if C17002_001 ne 0 then Pop_bel_150_pov_perc = (sum(C17002_002, C17002_003, C17002_004, C17002_005)) / C17002_001;
    else if C17002_001 = 0 then Pop_bel_150_pov_perc = 0;

    /************************/
    /* FLAG FOR SUPPRESSION */
    /************************/
    *Perform GQ division outside of logic to avoid /DIV0 errors and missing value notes;
    if B09019_001 > 0 and B09019_026 ne . then gqtmp = B09019_026/B09019_001;
    ph_flag = (B01001_001 < 100 or B25032_001 < 30);
    gq_flag = ((B09019_026 ne 0 or B09019_001 ne 0) and gqtmp >= .3333);

    length suppression_flag $5;
    if ph_flag = 1 and gq_flag = 1 then suppression_flag = "GQ-PH";
    else if gq_flag = 1 then suppression_flag = "GQ";
    else if ph_flag = 1 then suppression_flag = "PH";
run;

title "cdi block-group variables";
title2 "Abbrev Print";
proc print data=BG_vars (obs=10);
    var FIPS_BG Educ_12less_perc Unemp_perc Fam_bel_pov_perc Pop_bel_150_pov_perc
        ph_flag gq_flag suppression_flag;
run;

title2 "Suppression Flags";
proc freq data=BG_vars;
    table suppression_flag;
run;
title;
