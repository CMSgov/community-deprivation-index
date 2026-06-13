/********************************************************************************/
/* CDI national percentile ranking and final-table assembly                     */
/*                                                                              */
/* Derived from cdi_construction_s2.sas (CMSgov/community-deprivation-index):   */
/*   - PROC STANDARD of the raw PCA score to mean 100, std 20 (the CDI scaling) */
/*   - PROC MEANS to confirm the scaling                                        */
/*   - PROC RANK groups=100 to produce a 0-99 percentile, then the +1 shift to   */
/*     1-100                                                                     */
/*   - the final SET that re-inserts suppressed block groups (carrying GQ / PH / */
/*     GQ-PH as their CDI_NATRANK) using IN= dataset flags, and builds the       */
/*     12-character FIPS_BG and the final CDI_NATRANK character column           */
/*                                                                              */
/* The CDI_NATRANK.csv shipped in the repo is the output of exactly this step.   */
/* A 10-block-group score sample and a 3-block-group suppressed sample are        */
/* inlined as DATALINES so the bundle is self-contained.                         */
/********************************************************************************/

data WEIGHTED_ACS_VALUES;
    length FIPS_CHAR $12;
    input FIPS_CHAR $ BG_SUPPRESSED raw_score;
    datalines;
010010201001 0 0.42
010010201002 0 -0.85
010010201003 0 1.93
010010202001 0 -0.31
010010202002 0 1.12
010010202003 0 -1.04
010010203001 0 0.55
010010203002 0 1.48
010010203003 0 -0.18
010010203004 0 0.07
;
run;

data ACS_DATA_SUPPRESS_BG;
    length FIPS_CHAR $12 CDI_NATRANK $5;
    input FIPS_CHAR $ CDI_NATRANK $;
    datalines;
010010204001 GQ
010010204002 PH
010010204003 GQ-PH
;
run;

/***********************************************/
/**** STANDARDIZE SCORE & PERCENTILE RANK ****/
/**********************************************/
PROC STANDARD
    DATA=WEIGHTED_ACS_VALUES
    MEAN=100
    STD=20
    OUT=CDI_RAW;
    VAR raw_score;
RUN;

title "CDI raw score scaled to mean 100, std 20";
PROC MEANS
    DATA=CDI_RAW;
    VAR raw_score;
RUN;

/** PERCENTILE RANK **/
proc rank data=CDI_RAW groups=100 out=CDI;
    var raw_score;
    ranks CDI_NATRANK_NUM;
run;

/**Above has 0-99. Change to 1-100**/
data CDI;
    set CDI;
    CDI_NATRANK_NUM = sum(CDI_NATRANK_NUM, 1);
run;

/***********************************************/
/***************CREATE FINAL TABLE**************/
/**********************************************/
data CDI_NATRANK (keep=FIPS_BG CDI_NATRANK);
    set CDI (keep=CDI_NATRANK_NUM FIPS_CHAR in=STD)
        ACS_DATA_SUPPRESS_BG (keep=FIPS_CHAR CDI_NATRANK in=SUP); /* Add back in suppressed BGS */
    length CDI_NATRANK $5;
    if STD=1 then CDI_NATRANK=compress(put(CDI_NATRANK_NUM,5.));
    else if SUP=1 then CDI_NATRANK = CDI_NATRANK;

    Length FIPS_BG $12;
    FIPS_BG = FIPS_CHAR;
run;

title "Final CDI national ranks (with suppressed block groups re-inserted)";
proc print data=CDI_NATRANK;
run;
title;
