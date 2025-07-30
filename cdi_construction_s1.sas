%put START DAY/TIME is %sysfunc(today(),DOWNAME.), %sysfunc(today(),mmddyy10.), %sysfunc(time(),TIMEAMPM.);

/********************************************************************************************************/
/* PROGRAM: 		cdi_construction_s1.sas 															*/
/* PROGRAMMER: 		Davia Moyse (RTI, ACO REACH) for CMMI												*/
/* CREATION DATE: 	09/23/2024																			*/
/* FINAL DATE: 		10/29/2024																			*/
/*																										*/
/* ANALYSTS:		Ryan Cogburn, Lex Frazier, John Robst, Gray Forlines (RTI, ACO REACH)				*/
/*																										*/
/* PURPOSE:			Step 1 - Using Census 5-year estimate data, construct input data from  that will   
					be used to create the CDI national ranks in Step 2									*/
/*																										*/
/* INPUT(S):
	- CSV of Census 5-year estimate data at the block group (BG) level 
	- CSV of Census 5-year estimate data at the tract (TRCT) level
	- CSV of Census 5-year estimate data at the county (CTY) level
	- CSV of Census 5-year estimate data at the state (ST) level										*/
/*																										*/
/* OUTPUT(S):
	- cdi_input_part1_&dtsuffix..csv
	- cdi_input_part1.sas7bdat																			*/
/*																										*/
/********************************************************************************************************/;

%let indt = <PATH-TO-INPUT-CENSUS-CSV-DATA>;

libname outdt "<PATH-TO-OUTPUT-DATA-DIRECTORY>";

%let csvout = <PATH-TO-OUTPUT-DATA-DIRECTORY>;

/********************************************************************************/
/* SETUP																		*/
/********************************************************************************/
/*************************/
/**** INPUT VARIABLES ****/
/*************************/
*Today's date;
%let dtsuffix = %sysfunc(today(),yymmddn8.);
%put &dtsuffix;

*Label for output SAS dataset;
%let lbl = Project: ACO REACH, Program: cdi_construction_s1.sas;

*List of input Census variables used for variable calculation - will loop through for char/num data clean up;
%let censusvar = B15003_002 B15003_003 B15003_004 B15003_005 B15003_006 B15003_007 B15003_008 B15003_009 B15003_010 B15003_011
B15003_012 B15003_013 B15003_014 B15003_015 B15003_016 B15003_001 B15003_017 B15003_018 B15003_019 B15003_020 B15003_021
B15003_022 B15003_023 B15003_024 B15003_025 C24010_003 C24010_039 C24010_027 C24010_063 C24010_001 B19013_001 B19001_002
B19001_003 B19001_004 B19001_014 B19001_015 B19001_016 B19001_017 B25077_001 B25064_001 B25088_002 B25003_002 B25003_001
B23025_005 B23025_002 B17010_002 B17010_001 C17002_002 C17002_003 C17002_004 C17002_005 C17002_001 B11003_010 B11003_016
B11003_001 B25044_003 B25044_010 B25044_001 B28002_013 B28002_001 B25016_007 B25016_016 B25016_001 B25014_005 B25014_006
B25014_007 B25014_011 B25014_012 B25014_013 B25014_001 B27010_017 B27010_033 B27010_050 B27010_066 B27010_001;
*Get number of input Census variables;
%let n_cnvar = %sysfunc(countw(&censusvar));

*List of Census variables used to identify BG suppression - will also loop through for char/num data clean up; 
%let censusvarsup = B01001_001 B25032_001 B09019_026 B09019_001; 
*Get number of input Census variables;
%let n_cnvarsup = %sysfunc(countw(&censusvarsup));

*List of calculated variables;
%let varlist = Educ_12less_perc Educ_hs_pl_perc Educ_ba_pl_perc Emp_white_col_perc Med_hhld_inc Inc_dis_upd Med_home_val Med_gross_rent Med_month_mort Own_occ_hous_perc Unemp_perc
 Fam_bel_pov_perc Pop_bel_150_pov_perc One_par_hhld_perc Hhld_no_veh_perc Hhld_no_int_perc Hous_no_plumb_perc Hhld_1pl_room_perc No_ins_perc;
*Get number of calculated variables;
%let n_var = %sysfunc(countw(&varlist));


/***************************/
/**** INPUT SOURCE DATA ****/
/***************************/
%let inbg = <BG-LEVEL-CENSUS-INPUT-CSV>.csv;
%let intrct = <TRCT-LEVEL-CENSUS-INPUT-CSV>.csv;
%let incty = <CTY-LEVEL-CENSUS-INPUT-CSV>.csv;
%let inst = <ST-LEVEL-CENSUS-INPUT-CSV>.csv;


/**********************/
/**** INPUT MACROS ****/
/**********************/
/*APPROACH 1 for MOE: Used when only 1 variable is the input variable*/
/*
	inmoe = name of the input MOE variable from input dataset
	outmoe = desired name of the output MOE variable
	
	ASSUMPTION!: Run within the %calcvar macro where &ID is set as BG, TRCT, CTY, or TRCT
*/
%macro moe1 (inmoe = , outmoe=);
	%if %upcase(&id.)=BG %then %do;
		&outmoe = &inmoe;
	%end;
%mend;

/*APPROACH 2 for MOE: Used when calculated variable is VAR A / VAR B (one in numerator, one in denominator)*/
/*
	num = name of numerator variable used for calculating the variable
	denom = name of denominator variable used for calculating the variable
	outmoe = desired name of the output MOE variable
	
	ASSUMPTIONS!: 
	- Run within the %calcvar macro where &ID is set as BG, TRCT, CTY, or TRCT
	- On raw CSVs the MOE variables are named the same as there measure variable + _moe suffix
		e.g., B25003_002_moe is the MOE variable for the measure B25003_002
*/
%macro moe2 (num = , denom = , outmoe = );
	/*Only run for BG files - &id is a macro parameter of the %calcvar macro*/
	%if %upcase(&id.)=BG %then %do;
		/*To avoid DIV/0 errors*/
		if &denom ne 0 then do;
			prop = &num / &denom;
			x_sub = (&num._moe**2) - ((prop**2) * (&denom._moe**2));
			x_add = (&num._moe**2) + ((prop**2) * (&denom._moe**2));	
			if x_sub > 0 then &outmoe. = sqrt(x_sub) / &denom.;
			else &outmoe. = sqrt(x_add) / &denom.;
		end;
		/*Reset intermediate variables to missing*/
		call missing(prop, x_sub, x_add);
	%end;
%mend;

/*APPROACH 3 for MOE: Used when calculated has multiple variables include in the numerator OR denominator*/
/*
	num = name of numerator variable used for calculating the variable
	denom = name of denominator variable used for calculating the variable
	outmoe = desired name of the output MOE variable
	
	ASSUMPTIONS!: 
	- Run within the %calcvar macro where &ID is set as BG, TRCT, CTY, or TRCT
	- On raw CSVs the MOE variables are named the same as there measure variable + _moe suffix
		e.g., B25003_002_moe is the MOE variable for the measure B25003_002
*/
%macro moe3 (num= , denom= , outmoe= );
	/*Only run for BG files - &id is a macro parameter of the %calcvar macro*/
	%if %upcase(&id.)=BG %then %do;
	
		/*Get count of variables in &num and &denom*/
		/** Will be used conditionally to determine what num and denom moe should be, as well as to calculate it when >1 **/
		%let n_num = %sysfunc(countw(&num));
		%let n_denom = %sysfunc(countw(&denom));
			
		/*Only calculate if denominator is not 0 - avoids DIV/0 errors*/	
		if sum(of &denom) ne 0 then do;
			
			/*Use of sum(OF...) allows input of single or multiple variables and without comma delimiter*/
			prop = sum(of &num) / sum(of &denom);
			
			/*If more than 1 variable in numerator*/
			%if %sysevalf(&n_num > 1) %then %do;
				n_moe = sqrt(sum(/*within sum function loop through each numerator variable and square it*/
								 %do i=1 %to &n_num;
									%let numi = %scan(&num.,&i.);
									&numi._moe**2
									/*Add comma delimiter needed in sum function after squared variable if not the last variable*/
									%if %sysevalf(&i < &n_num) %then ,;
								 %end;
							));
			%end;
			/*Else*/
			%else %do;
				n_moe = &num._moe;
			%end;
			
			/*If more than 1 variable in denominator*/
			%if %sysevalf(&n_denom > 1) %then %do;
				d_moe = sqrt(sum(/*within sum function loop through each numerator variable and square it*/
								 %do i=1 %to &n_denom;
									%let denomi = %scan(&denom.,&i.);
									&denomi._moe**2
									/*Add comma delimiter needed in sum function after squared variable if not the last variable*/
									%if %sysevalf(&i < &n_denom) %then ,;
								 %end;
							));
			%end;
			/*Else*/
			%else %do;
				d_moe = &denom._moe;
			%end;
			
			x_sub = (n_moe**2) - ((prop**2) * (d_moe**2));
			x_add = (n_moe**2) + ((prop**2) * (d_moe**2));	
			if x_sub > 0 then &outmoe. = sqrt(x_sub) / sum(of &denom);
			else &outmoe. = sqrt(x_add) / sum(of &denom);
	
		end;
		/*Reset intermediate variables to missing*/
		call missing(prop, x_sub, x_add, n_moe, d_moe);
	%end;
%mend;


/********************************************************************************/
/* IMPORT CSVs AND CHECK														*/
/********************************************************************************/
/* IMPCSV: Imports CSV files and does some light checking */
/*	FILE = Name of CSV file, including extension
	ID = geo level identifier, can be: ST, CTY, TRCT, BG
	
	ASSUMPTIONS!: CSV data to be imported is located in &indt stated upfront
				  Output data is work.&id._raw
*/
%macro impcsv (file= , id=);
	proc import datafile="&indt./&file" 
			    out=&id._raw
			    dbms=csv replace;
		guessingrows=max;
	run;
	title "&file Imported";
	title2 "Contents";
	proc contents data=&id._raw varnum;
	run;
	title2 "Abbrev Print";
	proc print data=&id._raw (obs=10);
	run;
%mend;
%impcsv(file=&inst., id=ST);
%impcsv(file=&incty., id=CTY);
%impcsv(file=&intrct., id=TRCT);
%impcsv(file=&inbg., id=BG);


/********************************************************************************/
/* CLEAN UP IMPORTED DATA														*/
/* SPECIFICALLY, FIND THOSE IMPORTED AS CHAR AND CONVERT TO NUM					*/
/********************************************************************************/
/* DTCLEAN: Find variables of interest that imported as char and convert to num */
/*	ID = geo level identifier, can be: ST, CTY, TRCT, BG

	ASSUMPTIONS!: Input dataset is work.&id._raw
				  Output data is work.&id._clean
				  Any char variables with alpha data will become missing upon conversion
*/
%macro dtclean (id=);
	/*First, create lookup dataset of input Census variables of interest*/
	/** For BG, also include 
		- the corresponding *_MOE variables 
		- the variables to be used for BG suppression
	**/
	data censusvars;
		length name $32;
		%do i=1 %to &n_cnvar;
			%let cnvari = %scan(&censusvar,&i);
			name = "&cnvari.";
			output;
			/*BG MOE variables*/
			%if %upcase(&id) = BG %then %do;
				name = "&cnvari._moe";
				output;
			%end;
		%end;
		/* BG suppression variables*/
		%if %upcase(&id) = BG %then %do j=1 %to &n_cnvarsup;
			%let cnvarsj = %scan(&censusvarsup,&j);
			name = "&cnvarsj.";
			output;
		%end;
	run;
	
	/*Second, find input Census variables of interest that imported as CHAR and need conversion*/
	/*Store in macro variables*/
	proc sql noprint;
		select lu.name
		into :charvar1-
		from censusvars lu
		left join dictionary.columns d
		on lu.name = d.name
		where d.libname="WORK" and d.memname=upcase("&id._raw")
			  and d.type='char';
		%let n_char=&sqlobs;
	quit;
	
	/*Lastly, do the cleaning*/
	data &id._clean;
		set &id._raw;
		
		/*If there are char variables to convert*/
		%if %sysevalf(&n_char>0) %then 
		%do i=1 %to &n_char;
			/*NAs & other alpha in the data will becoming missing*/
			if anyalpha(&&charvar&i) = 0 then tmp&i=input(&&charvar&i,8.);
			drop &&charvar&i;
			rename tmp&i = &&charvar&i;
		%end;
	run;

%mend;
options mprint;
%dtclean (id=ST);
%dtclean (id=CTY);
%dtclean (id=TRCT);
%dtclean (id=BG);


/********************************************************************************/
/* CALCULATE VARIABLES															*/
/* CREATE MARGINS OF ERROR (NOTE: PERFORMED ON BG FILE ONLY via %moe* MACROS)	*/
/********************************************************************************/
/* CALCVARS - Calculates the desired variables from the Census input variables
			  Generates MOE variables for the BG level file						
			  Flags BGs for suppression											*/
/*	ID = geo level identifier, can be: ST, CTY, TRCT, BG

	ASSUMPTIONS!: Input dataset is work.&id._clean
				  Output data is work.&id._vars
*/
%macro calcvars (id=);

	/*Create suffix for naming calculated variables*/
	%if %upcase(&id) = BG %then %let suffix=;
	%else %let suffix = _&id.;
	
	data &id._vars 
	     (keep=GEOID Educ_12less_perc&suffix. Educ_hs_pl_perc&suffix. Educ_ba_pl_perc&suffix. Emp_white_col_perc&suffix. Med_hhld_inc&suffix.
				  Inc_dis_upd&suffix. Med_home_val&suffix. Med_gross_rent&suffix. Med_month_mort&suffix. Own_occ_hous_perc&suffix. Unemp_perc&suffix.
				  Fam_bel_pov_perc&suffix. Pop_bel_150_pov_perc&suffix. One_par_hhld_perc&suffix. Hhld_no_veh_perc&suffix. Hhld_no_int_perc&suffix.
				  Hous_no_plumb_perc&suffix. Hhld_1pl_room_perc&suffix. No_ins_perc&suffix.
				  /*For different &id files, keep different geo variables*/
				  %if %upcase(&id) = ST %then FIPS_ST;
				  %if %upcase(&id) = CTY %then FIPS_CTY;
				  %if %upcase(&id) = TRCT %then FIPS_TRCT;
				  /** And for BG file, also keep MOE and suppression flagging variables **/
				  %if %upcase(&id) = BG %then 
				  	FIPS_BG Educ_12less_perc&suffix._moe Educ_hs_pl_perc&suffix._moe Educ_ba_pl_perc&suffix._moe Emp_white_col_perc&suffix._moe Med_hhld_inc&suffix._moe
					Inc_dis_upd&suffix._moe Med_home_val&suffix._moe Med_gross_rent&suffix._moe Med_month_mort&suffix._moe Own_occ_hous_perc&suffix._moe Unemp_perc&suffix._moe
					Fam_bel_pov_perc&suffix._moe Pop_bel_150_pov_perc&suffix._moe One_par_hhld_perc&suffix._moe Hhld_no_veh_perc&suffix._moe Hhld_no_int_perc&suffix._moe
					Hous_no_plumb_perc&suffix._moe Hhld_1pl_room_perc&suffix._moe No_ins_perc&suffix._moe
					&censusvarsup gq_flag ph_flag suppression_flag
				    ;
		 );
		
		set &id._clean;
		
		/*Clean up geo variable*/
		%if %upcase(&id) = ST %then %do;
			length FIPS_ST $2;
			FIPS_ST = put(GEOID,z2.);
		%end;
		%if %upcase(&id) = CTY %then %do;
			length FIPS_CTY $5;
			FIPS_CTY = put(GEOID,z5.);
		%end;
		%if %upcase(&id) = TRCT %then %do;
			length FIPS_TRCT $11;
			FIPS_TRCT = put(GEOID,z11.);
		%end;
		%if %upcase(&id) = BG %then %do;
			length FIPS_BG $12;
			FIPS_BG = put(GEOID,z12.);
		%end;
		
		***** Educ_12less_perc *****;
		if B15003_001 ne 0 then Educ_12less_perc&suffix. = (sum(B15003_002, B15003_003, B15003_004, B15003_005, B15003_006, B15003_007, B15003_008, B15003_009, B15003_010, 
																B15003_011, B15003_012, B15003_013, B15003_014, B15003_015, B15003_016)) / B15003_001;
		else if B15003_001 = 0 then Educ_12less_perc&suffix. = 0;
		%moe3 (num=B15003_002 B15003_003 B15003_004 B15003_005 B15003_006 B15003_007 B15003_008 B15003_009 B15003_010 B15003_011 B15003_012 B15003_013 B15003_014 B15003_015 B15003_016 
		       , denom=B15003_001 , outmoe=Educ_12less_perc_moe);
		
		***** Educ_hs_pl_perc *****;
		if B15003_001 ne 0 then Educ_hs_pl_perc&suffix. = (sum(B15003_017, B15003_018, B15003_019, B15003_020, B15003_021, B15003_022, B15003_023, B15003_024, B15003_025)) / B15003_001;
		else if B15003_001 = 0 then Educ_hs_pl_perc&suffix. = 0;
		%moe3 (num=B15003_017 B15003_018 B15003_019 B15003_020 B15003_021 B15003_022 B15003_023 B15003_024 B15003_025 
		       , denom=B15003_001 , outmoe= Educ_hs_pl_perc_moe);
		
		***** Educ_ba_pl_perc *****;
		if B15003_001 ne 0 then Educ_ba_pl_perc&suffix. = (sum(B15003_022, B15003_023, B15003_024, B15003_025)) / B15003_001;
		else if B15003_001 = 0 then Educ_ba_pl_perc&suffix. = 0;
		%moe3 (num=B15003_022 B15003_023 B15003_024 B15003_025 , denom=B15003_001 , outmoe= Educ_ba_pl_perc_moe);
		
		***** Emp_white_col_perc *****;
		if C24010_001 ne 0 then Emp_white_col_perc&suffix. = (sum(C24010_003, C24010_039, C24010_027, C24010_063)) / C24010_001;
		else if C24010_001 = 0 then Emp_white_col_perc&suffix. = 0;
		%moe3 (num=C24010_003 C24010_039 C24010_027 C24010_063 , denom=C24010_001 , outmoe=Emp_white_col_perc_moe);
		
		***** Med_hhld_inc *****;
		Med_hhld_inc&suffix. = B19013_001;
		%moe1(inmoe = B19013_001_moe, outmoe=Med_hhld_inc_moe);
		
		***** Inc_dis_upd *****;
		/* Denom not 0 */
		if sum(B19001_014, B19001_015, B19001_016, B19001_017) ne 0 
		/* And numerator not 0 */
		and sum(B19001_002, B19001_003, B19001_004) ne 0
		/* Then calculate - implicitly sets where either num or denom is 0 to missing*/
		then Inc_dis_upd&suffix. = 100*((sum(B19001_002, B19001_003, B19001_004)) / (sum(B19001_014, B19001_015, B19001_016, B19001_017)));
		
		%moe3 (num=B19001_002 B19001_003 B19001_004 , denom=B19001_014 B19001_015 B19001_016 B19001_017, outmoe=Inc_dis_upd_moe);
		
		/*For BG file, need to multiple Inc_dis_upd_moe by 100*/
		%if %upcase(&id) = BG %then if Inc_dis_upd_moe ne . then Inc_dis_upd_moe = Inc_dis_upd_moe * 100;;
		
		***** Med_home_val *****;
		Med_home_val&suffix. = B25077_001;
		%moe1(inmoe = B25077_001_moe, outmoe=Med_home_val_moe);
		
		***** Med_gross_rent *****;
		Med_gross_rent&suffix. = B25064_001;
		%moe1(inmoe = B25064_001_moe, outmoe=Med_gross_rent_moe);
		
		***** Med_month_mort *****;
		Med_month_mort&suffix. = B25088_002;
		%moe1(inmoe = B25088_002_moe, outmoe=Med_month_mort_moe);
		
		***** Own_occ_hous_perc *****;
		if B25003_001 ne 0 then Own_occ_hous_perc&suffix. = B25003_002 / B25003_001;
		else if B25003_001 = 0 then Own_occ_hous_perc&suffix. = 0;
		%moe2(num = B25003_002, denom = B25003_001, outmoe = Own_occ_hous_perc_moe);
		
		***** Unemp_perc *****;
		if B23025_002 ne 0 then Unemp_perc&suffix. = B23025_005 / B23025_002;
		else if B23025_002 = 0 then Unemp_perc&suffix. = 0;
		%moe2(num = B23025_005, denom = B23025_002, outmoe = Unemp_perc_moe);
		
		***** Fam_bel_pov_perc *****;
		if B17010_001 ne 0 then Fam_bel_pov_perc&suffix. = B17010_002 / B17010_001;
		else if B17010_001 = 0 then Fam_bel_pov_perc&suffix. = 0;
		%moe2(num = B17010_002, denom = B17010_001, outmoe = Fam_bel_pov_perc_moe);
		
		***** Pop_bel_150_pov_perc *****;
		if C17002_001 ne 0 then Pop_bel_150_pov_perc&suffix. = (sum(C17002_002, C17002_003, C17002_004, C17002_005)) / C17002_001;
		else if C17002_001 = 0 then Pop_bel_150_pov_perc&suffix. = 0;
		%moe3 (num=C17002_002 C17002_003 C17002_004 C17002_005 , denom=C17002_001 , outmoe=Pop_bel_150_pov_perc_moe);
		
		***** One_par_hhld_perc *****;
		if B11003_001 ne 0 then One_par_hhld_perc&suffix. = (sum(B11003_010, B11003_016)) / B11003_001;
		else if B11003_001 = 0 then One_par_hhld_perc&suffix. = 0;
		%moe3 (num=B11003_010 B11003_016 , denom=B11003_001 , outmoe= One_par_hhld_perc_moe);
		
		***** Hhld_no_veh_perc *****;
		if B25044_001 ne 0 then Hhld_no_veh_perc&suffix. = (sum(B25044_003, B25044_010)) / B25044_001;
		else if B25044_001 = 0 then Hhld_no_veh_perc&suffix. = 0;
		%moe3 (num=B25044_003 B25044_010 , denom=B25044_001 , outmoe= Hhld_no_veh_perc_moe);
		
		***** Hhld_no_int_perc *****;
		if B28002_001 ne 0 then Hhld_no_int_perc&suffix. = B28002_013 / B28002_001;
		else if B28002_001 = 0 then Hhld_no_int_perc&suffix. = 0;
		%moe2(num = B28002_013, denom = B28002_001, outmoe = Hhld_no_int_perc_moe);
		
		***** Hous_no_plumb_perc *****;
		if B25016_001 ne 0 then Hous_no_plumb_perc&suffix. = (sum(B25016_007, B25016_016)) / B25016_001;
		else if B25016_001 = 0 then Hous_no_plumb_perc&suffix. = 0;
		%moe3 (num=B25016_007 B25016_016 , denom=B25016_001 , outmoe= Hous_no_plumb_perc_moe);
		
		***** Hhld_1pl_room_perc *****;
		if B25014_001 ne 0 then Hhld_1pl_room_perc&suffix. = (sum(B25014_005, B25014_006, B25014_007, B25014_011, B25014_012, B25014_013)) / B25014_001;
		else if B25014_001 = 0 then Hhld_1pl_room_perc&suffix. = 0;
		%moe3 (num=B25014_005 B25014_006 B25014_007 B25014_011 B25014_012 B25014_013 , denom=B25014_001 , outmoe= Hhld_1pl_room_perc_moe);
		
		***** No_ins_perc *****;
		if B27010_001 ne 0 then No_ins_perc&suffix. = (sum(B27010_017, B27010_033, B27010_050, B27010_066)) / B27010_001;
		else if B27010_001 = 0 then No_ins_perc&suffix. = 0;
		%moe3 (num=B27010_017 B27010_033 B27010_050 B27010_066 , denom=B27010_001 , outmoe= No_ins_perc_moe);
		
		/************************/
		/* FLAG FOR SUPPRESSION */
		/************************/
		%if %upcase(&id) = BG %then %do;
			*Perform GQ division outside of logic to avoid /DIV0 errors and missing value notes;
			if B09019_001 > 0 and B09019_026 ne . then gqtmp = B09019_026/B09019_001;
			ph_flag = (B01001_001 < 100 or B25032_001 < 30);
			gq_flag = ((B09019_026 ne 0 or B09019_001 ne 0) and gqtmp >= .3333);
			
			length suppression_flag $5;
			if ph_flag = 1 and gq_flag =1 then suppression_flag = "GQ-PH";
			else if gq_flag = 1 then suppression_flag = "GQ";
			else if ph_flag = 1 then suppression_flag = "PH";
		%end;
	run;
	
%mend;
options mprint;
%calcvars(id=ST);
%calcvars(id=CTY);
%calcvars(id=TRCT);
%calcvars(id=BG);


/********************************************************************************/
/* APPLY SHRINKAGE																*/
/********************************************************************************/
/* SHRINK - Applies shrinkage formula. No arguments needed - macro used to be able
  to %do loop across the variable list 
  
  ASSUMPTIONS!: Input datasets are work.bg_vars and work.trct_vars
  				Output datasets are work.shrink1 and work.shrink2
 */
%macro shrink;
	proc sql;
		create table shrink1 as
		select bg.*, tagg.* 
			   /*select the tract variables, loop through varlist (index=j) to add the _trct suffix*/	
		       %do j=1 %to &n_var;
		       	%let varj = %scan(&varlist,&j);
		       	, trct.&varj._trct
		       %end;
		from bg_vars bg

		left join
		( /*TAGG - TRCT aggregationg - get sum of square differences*/
			select
			   t.FIPS_TRCT
			 , count(*) as bg_count
			 /*loop through varlist (index=i) to get the summed sqdiff for each*/
			 %do i=1 %to &n_var;
				%let vari = %scan(&varlist,&i);
				, sum(case when b.&vari is not null and t.&vari._trct is not null then (b.&vari - t.&vari._trct)**2
				           else .
					  end
				     ) as &vari._sqdiff
			%end;
			from bg_vars b
			left join trct_vars t
			on substr(b.FIPS_BG,1,11) = t.FIPS_TRCT
			group by t.FIPS_TRCT
		) tagg
		on substr(bg.FIPS_BG,1,11) = tagg.FIPS_TRCT

		left join trct_vars trct
		on substr(bg.FIPS_BG,1,11) = trct.FIPS_TRCT;
	quit;
	
	data shrink2;
		set shrink1;
		
		/*Loop through each variable in varlist (index=i) to do calculate t2, s2, w, and v_shrunk*/
		%do i=1 %to &n_var;
			%let vari = %scan(&varlist,&i);
			
			/*Only if have both BG and tract data*/
			if &vari. ne . and &vari._trct ne . then do;
			
				/*Initialize a flag var = 0 as not shrunk*/
				shrunkflg_&vari. = 0;
			
				/*If missing MOE, then v_shrunk = v*/
				if &vari._moe = . then &vari._shrunk = &vari.;
				
				/*Else if only 1 BG in a given tract, then  v_shrunk = v*/
				else if bg_count = 1 then &vari._shrunk = &vari.;
				
				/*Else proceed to shrinkage formula*/
				else do;
					t2_&vari. = &vari._sqdiff / (bg_count - 1);
					s2_&vari. = (&vari._moe / 1.645)**2;
					
					/*If will not have DIV/0 in calculation of W, proceed to creating v_shrunk*/
					if s2_&vari. > 0 and t2_&vari. > 0 then do;
						w_&vari. = (1 / s2_&vari.) / ((1 / s2_&vari.) + (1 / t2_&vari.));
						&vari._shrunk = w_&vari.*&vari. + (1 - w_&vari.)*&vari._trct;
						*Flip shrunk flag to 1;
						shrunkflg_&vari. = 1;
					end; *end no DIV/0;
					
					/*Else if have DIV/O in calculation of W, then v_shrunk = v*/
					else &vari._shrunk = &vari.;
					
				end; *end proceed to shrinkage formula;
								
			end; *end having BG and tract data;
			
			/*Else if missing either BG or tract data, then v_shrunk = v*/
			else &vari._shrunk = &vari.;
			
		%end;

	run;
		
%mend;
%shrink;

/********************************************************************************/
/* JOIN IN STATE AND COUNTY - IMPUTE											*/
/********************************************************************************/
/* IMPUTE - Joins up ST and CTY data and imputes. No arguments needed - macro used 
  to be able to %do loop across the variable list 
  
  ASSUMPTIONS!: Input datasets are work.shrink2, work.cty_vars and work.st_vars
  				Output datasets are work.impute and work.cdi_input_part1
*/
%macro impute;

	proc sql;
		create table impute as
		select
		    sk.geoid
		  , st.FIPS_ST
		  , c.FIPS_CTY
		  , sk.FIPS_TRCT
		  , sk.FIPS_BG
		  , sk.suppression_flag
		  , sk.bg_count
		    /*select the desired variables for each var in the varlist (index=i)*/	
		    %do i=1 %to &n_var;
		    	%let vari = %scan(&varlist,&i);
		    	, sk.&vari.
		    	, sk.&vari._moe
		    	, sk.s2_&vari.
		    	, sk.&vari._TRCT
		    	, sk.&vari._sqdiff
		    	, sk.t2_&vari.
		    	, sk.w_&vari.
		    	, c.&vari._CTY
		    	, st.&vari._ST
		    	/*Separate logic for Inc_dis_upd - as will take natural log and need to impute if undefined*/
		    	%if %upcase(&vari.) = INC_DIS_UPD %then %do;
		    		, case when sk.&vari._shrunk not in(.,0) then log(sk.&vari._shrunk)
			    		   when sk.&vari._TRCT not in(.,0) then log(sk.&vari._TRCT)
			    		   when c.&vari._CTY not in(.,0) then log(c.&vari._CTY)
			    		   when st.&vari._ST not in(.,0) then log(st.&vari._ST)
			    		   else .
			    	  end as &vari._shrunk
		    	%end;
		    	/*All other variables*/
		    	%else %do;
			    	, case when sk.&vari._shrunk ne . then sk.&vari._shrunk
			    		   when sk.&vari._TRCT ne . then sk.&vari._TRCT
			    		   when c.&vari._CTY ne . then c.&vari._CTY
			    		   when st.&vari._ST ne . then st.&vari._ST
			    		   else .
			    	  end as &vari._shrunk
			    %end;
		    %end;
		    
		from shrink2 sk
		left join cty_vars c
		on substr(sk.FIPS_BG,1,5) = c.FIPS_CTY
		left join st_vars st
		on substr(sk.FIPS_BG,1,2) = st.FIPS_ST;
	quit;

	/*Desired output*/
	data cdi_input_part1 (keep=FIPS_CHAR %do i=1 %to &n_var;
	     				 					%let vari = %scan(&varlist,&i);
	     				 					&vari._shrunk
	     				 				 %end;
	     				 	   suppression_flag
	     				 );
	
		set impute (rename=(FIPS_BG = FIPS_CHAR));	
	run;
%mend;
%impute;



title "cdi_input_part1";
title2 "Contents";
proc contents data=cdi_input_part1 varnum;
run;
title2 "Abbrev Print";
proc print data=cdi_input_part1 (obs=10);
run;
title2 "Suppression Flags";
proc freq data=cdi_input_part1;
	table suppression_flag;
run;
title;

/********************************************************************************/
/* OUTPUTS																		*/
/********************************************************************************/
proc export data=cdi_input_part1
			outfile="&csvout./cdi_input_part1_&dtsuffix..csv"
			dbms=csv replace;
run;

data outdt.cdi_input_part1 (label="&lbl");
	set cdi_input_part1;
run;



%put END DAY/TIME is %sysfunc(today(),DOWNAME.), %sysfunc(today(),mmddyy10.), %sysfunc(time(),TIMEAMPM.);