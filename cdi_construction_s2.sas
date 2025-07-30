%put START DAY/TIME is %sysfunc(today(),DOWNAME.), %sysfunc(today(),mmddyy10.), %sysfunc(time(),TIMEAMPM.);

/**********************************************************************************
PROGRAM: cdi_construction_s2
PROGRAMMER: Saara Walsh-Hartel (RTI, ACO REACH) for CMMI
CREATION DATE: 10/16/24
FINAL DATE: 11/1/24


ANALYST: Ryan Cogburn, Lex Frazier, John Robst, Gray Forlines (RTI, ACO REACH)	

PURPOSE: Using Step 1 output, conduct PCA and construct CDI national ranks.

INPUT (S):
- From part 1: cdi_input_part1.sas7bdat

OUTPUTS: 
- CDI_NATRANK.csv
- CDI_NATRANK.sas7bdat



**********************************************************************************/

libname input  "<PATH-TO-INPUT-PART1-DATA>" access=readonly;

%LET csvout = <PATH-TO-OUTPUT-DATA-DIRECTORY>;
libname MYDATA  "<PATH-TO-OUTPUT-DATA-DIRECTORY>";

/********************************************************************************/
/* SETUP																		*/
/********************************************************************************/
/*************************/
/**** INPUT VARIABLES ****/
/*************************/
%LET indata = cdi_input_part1;

%LET CDI_INPUT_VARS = Educ_12less_perc_shrunk Educ_ba_pl_perc_shrunk Emp_white_col_perc_shrunk Fam_bel_pov_perc_shrunk Hhld_1pl_room_perc_shrunk Hhld_no_int_perc_shrunk Hhld_no_veh_perc_shrunk Hous_no_plumb_perc_shrunk Inc_dis_upd_shrunk Med_gross_rent_shrunk Med_hhld_inc_shrunk Med_home_val_shrunk Med_month_mort_shrunk No_ins_perc_shrunk One_par_hhld_perc_shrunk Own_occ_hous_perc_shrunk Pop_bel_150_pov_perc_shrunk Unemp_perc_shrunk;


/*****************************************************************************/
/*************************/
/**** FILE IMPORT ****/
/*************************/

/* import part 1 input data sas dataset*/;

data work.ACS_DATA;
set  INPUT.&indata.;
run;


/***********************************************/
/**** FLAG SUPPRESSED BGs & REPLACE VALUES ****/
/**********************************************/

proc sql;
	create table ACS_DATA_BG as 
	select a.*, 
		/* Create flag for suppressed BGs */
		case when suppression_flag ne "" then 1 else 0 end as BG_SUPPRESSED
	from ACS_DATA as a;
quit;

/**Create two tables: one with the non-suppressed BG's and one containing only the suppressed BG's **/

data ACS_DATA_NOTSUPPRESSED ACS_DATA_SUPPRESS_BG;
   set ACS_DATA_BG;
   if  BG_SUPPRESSED = 1 then output ACS_DATA_SUPPRESS_BG;
   else output ACS_DATA_NOTSUPPRESSED;
run;

/* In suppressed, need value of SUPPRESSION_FLAG = CDI_NATRANK */
data ACS_DATA_SUPPRESS_BG;
	set ACS_DATA_SUPPRESS_BG;
		CDI_NATRANK = SUPPRESSION_FLAG;
run;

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

/* Transpose the data set so that each statistic becomes an observation. keep only score */
data factor_results;
	set factor_results (where=(_type_='SCORE'));
	drop _name_;
run;

proc transpose 
	data=factor_results 
	out=factor_weights(rename= _name_=Variable);
	id _type_;
run;

/****************************************************************/
/**** STANDARDIZE & APPLY PCA COEFFECIENTS & CALCULATE SCORE ****/
/*****************************************************************/

/* Standardize 18 input variables**/

PROC STANDARD 
 	DATA=ACS_DATA_NOTSUPPRESSED 
 	MEAN=0 
 	STD=1 
 	OUT=STANDARD_ACS_VALUES; 
    VAR &CDI_INPUT_VARS.; 
RUN; 
  
PROC MEANS 
	DATA=STANDARD_ACS_VALUES; 
RUN; 


/** coeffecient macro **/
proc sql; 
			SELECT cat( Variable, "*",  SCORE, " ", "as", " ",  cats(Variable,"_wtd")),  cat("calculated", " ",  cats(Variable,"_wtd"))
			INTO :weight SEPARATED BY "," ,                        							:score_calc SEPARATED BY "+"
			FROM  WORK.FACTOR_WEIGHTS;
quit;

%put &weight.;
%put &score_calc.;

/* Apply coeffecients and calculate score */
proc sql;
	create table weighted_ACS_values as 
	select  FIPS_CHAR, BG_SUPPRESSED,
		&weight.,
  		
  		&score_calc. as raw_score
  		
	from STANDARD_ACS_VALUES;
quit;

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
  
PROC MEANS 
	DATA=CDI_RAW;
RUN;
 
 /** PERCENTILE RANK **/
proc rank data= CDI_RAW groups=100 out=CDI;
	var  raw_score;
	ranks CDI_NATRANK_NUM;
run;

/**Above has 0-99. Change to 1-100**/
data CDI;
	set CDI;
	CDI_NATRANK_NUM = sum(CDI_NATRANK_NUM,1);
run;

/***********************************************/
/***************CREATE FINAL TABLE**************/
/**********************************************/

data CDI_NATRANK (keep=FIPS_BG CDI_NATRANK);
set CDI (keep= CDI_NATRANK_NUM FIPS_CHAR in=STD)
	ACS_DATA_SUPPRESS_BG (keep= FIPS_CHAR CDI_NATRANK  in=SUP ); /* Add back in suppressed BGS*/
	length CDI_NATRANK $5; 
	if STD=1 then CDI_NATRANK=compress(put(CDI_NATRANK_NUM,5.)); else if SUP=1 then CDI_NATRANK = CDI_NATRANK;
	
 Length FIPS_BG $12; 
 FIPS_BG = FIPS_CHAR; 
run;


/***********************************************/
/***************OUTPUTS*************************/
/**********************************************/

/**********FINAL TABLE***********/


proc export data=CDI_NATRANK 
			outfile="&csvout./CDI_NATRANK.csv"
			dbms=csv replace;
run;


data MYDATA.CDI_NATRANK;
	set CDI_NATRANK;
run;


%put END DAY/TIME is %sysfunc(today(),DOWNAME.), %sysfunc(today(),mmddyy10.), %sysfunc(time(),TIMEAMPM.);


