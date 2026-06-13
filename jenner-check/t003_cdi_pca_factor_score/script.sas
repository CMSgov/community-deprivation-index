/********************************************************************************/
/* CDI principal-components analysis and variable standardization               */
/*                                                                              */
/* Derived from cdi_construction_s2.sas (CMSgov/community-deprivation-index):   */
/*   - PROC FACTOR with the repo's exact options                                */
/*       score outstat=factor_results method=principal rotate=none              */
/*       residuals ALL NFACTORS=1                                               */
/*   - keeping the SCORE row of the outstat dataset and PROC TRANSPOSE to lay    */
/*     the factor-score coefficients out one per variable                       */
/*   - PROC STANDARD (mean 0, std 1) of the input variables and PROC MEANS to    */
/*     confirm standardization                                                  */
/*                                                                              */
/* The sample carries the repo's own *_shrunk variable names, so the PCA runs    */
/* against a 10-block-group sample exactly as written. The Step-1 shrunk inputs  */
/* are inlined as DATALINES so the bundle is self-contained (replacing the       */
/* libname read of cdi_input_part1).                                            */
/********************************************************************************/

data ACS_DATA_NOTSUPPRESSED;
    length FIPS_CHAR $12;
    input FIPS_CHAR $ Educ_12less_perc_shrunk Unemp_perc_shrunk Fam_bel_pov_perc_shrunk
          No_ins_perc_shrunk Pop_bel_150_pov_perc_shrunk One_par_hhld_perc_shrunk;
    datalines;
010010201001 0.106 0.093 0.081 0.082 0.157 0.118
010010201002 0.044 0.042 0.038 0.054 0.084 0.061
010010201003 0.316 0.121 0.275 0.191 0.488 0.392
010010202001 0.068 0.072 0.088 0.064 0.161 0.099
010010202002 0.214 0.155 0.221 0.142 0.330 0.246
010010202003 0.039 0.038 0.055 0.044 0.086 0.052
010010203001 0.066 0.088 0.083 0.121 0.162 0.139
010010203002 0.164 0.146 0.186 0.165 0.295 0.211
010010203003 0.092 0.053 0.077 0.071 0.143 0.108
010010204001 0.281 0.134 0.249 0.176 0.452 0.367
;
run;

%LET CDI_INPUT_VARS = Educ_12less_perc_shrunk Unemp_perc_shrunk Fam_bel_pov_perc_shrunk
                      No_ins_perc_shrunk Pop_bel_150_pov_perc_shrunk One_par_hhld_perc_shrunk;

/***********************************************/
/**** PRINCIPAL COMPONENTS ANALYSIS ****/
/**********************************************/
proc factor data=ACS_DATA_NOTSUPPRESSED
    score
    outstat=factor_results
    method=principal
    rotate=none
    residuals ALL
    NFACTORS=1;
    var &CDI_INPUT_VARS.;
run;

/* Keep only the SCORE row, then transpose so each variable is one observation */
data factor_results;
    set factor_results (where=(_type_='SCORE'));
    drop _name_;
run;

proc transpose
    data=factor_results
    out=factor_weights(rename=(_name_=Variable));
    id _type_;
run;

title "CDI factor-score coefficients (one factor)";
proc print data=factor_weights;
run;

/****************************************************************/
/**** STANDARDIZE INPUT VARIABLES ****/
/****************************************************************/
PROC STANDARD
    DATA=ACS_DATA_NOTSUPPRESSED
    MEAN=0
    STD=1
    OUT=STANDARD_ACS_VALUES;
    VAR &CDI_INPUT_VARS.;
RUN;

title "Standardized CDI inputs (mean 0, std 1)";
PROC MEANS
    DATA=STANDARD_ACS_VALUES;
    VAR &CDI_INPUT_VARS.;
RUN;
title;
