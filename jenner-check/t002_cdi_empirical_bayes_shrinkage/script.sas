/********************************************************************************/
/* CDI Empirical-Bayes shrinkage of block-group estimates toward tract means    */
/*                                                                              */
/* Derived from the %shrink macro in cdi_construction_s1.sas                     */
/* (CMSgov/community-deprivation-index):                                        */
/*   - the PROC SQL tract aggregation: count of block groups per tract and the  */
/*     sum of squared block-group-vs-tract differences, joined on the leading   */
/*     11 characters of FIPS_BG (substr(FIPS_BG,1,11) = FIPS_TRCT)              */
/*   - the DATA-step shrinkage formula: t2 (between-tract variance), s2          */
/*     (sampling variance from the MOE / 1.645), shrinkage weight w, and the     */
/*     shrunk value w*v + (1 - w)*v_trct, with the shrunk flag                   */
/*                                                                              */
/* The samples carry the repo's own variable and FIPS columns, so the shrinkage  */
/* runs unchanged against a one-variable (Unemp_perc) sample. The block-group    */
/* and tract inputs are inlined as DATALINES so the bundle is self-contained.    */
/* (The inline end-of-line comments around the if/else block use block-comment   */
/*  style so they sit cleanly between END and ELSE.)                            */
/********************************************************************************/

data bg_vars;
    length FIPS_BG $12;
    input FIPS_BG $ Unemp_perc Unemp_perc_moe;
    datalines;
010010201001 0.093 0.021
010010201002 0.042 0.012
010010201003 0.121 0.048
010010202001 0.072 0.018
010010202002 0.155 0.061
010010202003 0.038 0.011
010010203001 0.088 0.024
010010203002 0.146 0.057
;
run;

data trct_vars;
    length FIPS_TRCT $11;
    input FIPS_TRCT $ Unemp_perc_trct;
    datalines;
01001020100 0.082
01001020200 0.111
01001020300 0.110
;
run;

/********************************************************************************/
/* SHRINK (from %shrink): tract aggregation + shrinkage formula                  */
/********************************************************************************/
proc sql;
    create table shrink1 as
    select bg.*, tagg.bg_count, tagg.Unemp_perc_sqdiff, trct.Unemp_perc_trct
    from bg_vars bg

    left join
    ( /*TAGG - TRCT aggregation - get sum of square differences*/
        select t.FIPS_TRCT,
               count(*) as bg_count,
               sum(case when b.Unemp_perc is not null and t.Unemp_perc_trct is not null
                        then (b.Unemp_perc - t.Unemp_perc_trct)**2
                        else . end) as Unemp_perc_sqdiff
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

    /*Only if have both BG and tract data*/
    if Unemp_perc ne . and Unemp_perc_trct ne . then do;

        /*Initialize a flag var = 0 as not shrunk*/
        shrunkflg_Unemp_perc = 0;

        /*If missing MOE, then v_shrunk = v*/
        if Unemp_perc_moe = . then Unemp_perc_shrunk = Unemp_perc;

        /*Else if only 1 BG in a given tract, then v_shrunk = v*/
        else if bg_count = 1 then Unemp_perc_shrunk = Unemp_perc;

        /*Else proceed to shrinkage formula*/
        else do;
            t2_Unemp_perc = Unemp_perc_sqdiff / (bg_count - 1);
            s2_Unemp_perc = (Unemp_perc_moe / 1.645)**2;

            /*If will not have DIV/0 in calculation of W, proceed to creating v_shrunk*/
            if s2_Unemp_perc > 0 and t2_Unemp_perc > 0 then do;
                w_Unemp_perc = (1 / s2_Unemp_perc) / ((1 / s2_Unemp_perc) + (1 / t2_Unemp_perc));
                Unemp_perc_shrunk = w_Unemp_perc*Unemp_perc + (1 - w_Unemp_perc)*Unemp_perc_trct;
                /* Flip shrunk flag to 1 */
                shrunkflg_Unemp_perc = 1;
            end; /* end no DIV/0 */

            /*Else if have DIV/O in calculation of W, then v_shrunk = v*/
            else Unemp_perc_shrunk = Unemp_perc;

        end; /* end proceed to shrinkage formula */

    end; /* end having BG and tract data */

    /*Else if missing either BG or tract data, then v_shrunk = v*/
    else Unemp_perc_shrunk = Unemp_perc;
run;

title "Empirical-Bayes shrinkage of Unemp_perc toward tract means";
proc print data=shrink2;
    var FIPS_BG Unemp_perc Unemp_perc_trct bg_count t2_Unemp_perc s2_Unemp_perc
        w_Unemp_perc Unemp_perc_shrunk shrunkflg_Unemp_perc;
run;
title;
