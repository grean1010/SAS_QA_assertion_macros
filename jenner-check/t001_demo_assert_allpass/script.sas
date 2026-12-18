/* Mock of states.sas7bdat (state_code, state_total_obs); US row is the sum of the states. */
libname testdata ".";
data testdata.states;
  input state_code $ state_total_obs;
  datalines;
AL 120
AK 45
AZ 210
CA 980
CO 175
NY 640
TX 870
WA 230
US 3270
;
run;

/* ---- qa_assert_tracker.sas: the macro definitions, with the comment statements left out ---- */
/***************************************************************
PROGRAM: qa_assert_tracker.sas
PURPOSE: To perform and tabulate QA check results throughout 
         a program or process
AUTHOR : Maria Hudson
INPUTS : Various datasets and checks
OUTPUTS: macro variables, helpful printouts and log messages
***************************************************************
MODIFICATION:

**************************************************************/

%macro qa_setup;

  %global cnum checknum anum anum_previous prev_assertion;

  %let cnum = 0;
  %let checknum = 0;
  %let anum = 0;
  %let anum_previous = 0;
  %let prev_assertion = ;

%mend qa_setup;

%macro qa_finish(withinds=Y,failmsg=);

  %if &withinds = N %then %do;

    data _null_;
      file print;

  %end;

  %if %eval(&cnum) > 0 %then %do;

    put "*********************************************************************************************";
    put "***                      Results of Dataset Contents Checks Performed                     ***";
    put "***                        There were &cnum such checks performed                  " @91 "***";
    put "*********************************************************************************************";
    put ;
    put @1 "Check " @9 "Dataset"  @47 "Assertion Check ";
    put @1 "Number" @9 " Name"    @47 "Results (if any)";
    put @1 "------" @9 "-------"  @47 "----------------";

    %do cc = 1 %to &cnum;

      put @1 "&cc" @9 "&&dsname&cc" @47 "&&cresults&cc";
      put ;
      put @5 "Additional Dataset Information:";
      put @5 "# Obs: "                @47 "&&obscount&cc"  ;;
      put @5 "# Vars: "               @47 "&&varcount&cc";
      put @5 "Creation Date/Times:"   @47 "&&dtime&cc";
      %if %eval(&cc)>1 %then %do;
        put @5 "Elapsed time since last dataset check: " @47 "&&elapsed_min_&cc minutes" ;
        put                                              @47 "&&elapsed_hrs_&cc hours";
      %end;
      put @5 "Dataset Notes: &&note&cc";
      put /;

    %end;

    put ;
    put "*********************************************************************************************";
    put ;
    
  %end;

  %if %eval(&checknum) > 0 %then %do;

    put "*********************************************************************************************";
    put "***                    Results of Stand-alone Assertion Checks Performed                  ***";
    put "***                        There were &checknum such checks performed              " @91 "***";
    put "*********************************************************************************************";
    put ;
    put @1 "Check Number" @20 "Check Performed and Result" ;
    put @1 "------------" @20 "--------------------------" ;

    %do cc = 1 %to &checknum;

      put @1 "&cc" @20 "&&checkresult&cc";

    %end;

    put ;
    put "*********************************************************************************************";
    put ;
    
  %end;

  %if %eval(&anum) > 0 %then %do;

    put "*********************************************************************************************";
    put "***                Results of Within-Data_Step Assertion Checks Performed                 ***";
    put "***                        There were &anum such checks performed                  " @91 "***";
    put "***  Check below this print to make sure there are no failures masked by the fact that a  ***";
    put "***  data step did not complete due to the assertion failure.  The fail message will be   ***";
    put "***  printed both above and below this section.                                           ***";
    put "*********************************************************************************************";
    put ;
    put @1 "Check Number" @20 "Check Performed" @75 "Result";
    put @1 "------------" @20 "---------------" @75 "------";

    %do cc = 1 %to &anum;

      put @1 "&cc" @20 "&&assertion&cc" @75 "&&aresult&cc";

    %end;

    put ;
    put "*********************************************************************************************";
    put ;

  %end;

  put "*********************************************************************************************";
  put ;
  put " &failmsg ";
  put " &failmsg ";
  put " &failmsg ";
  put " &failmsg ";
  put ;
  put "*********************************************************************************************";

  %if &withinds = N %then %do;
    run;
  %end;

%mend qa_finish;

%macro qa_failprint(failmsg=);

  put "*********************************************************************************************";
  put "***    ASSERTION FAILURE!  ASSERTION FAILURE!  ASSERTION FAILURE!  ASSERTION FAILURE!     ***";
  put "*** Previously run successful checks (if any) will print below. Must fix and rerun!" @91 "***";
  put "*********************************************************************************************";
  put ;
  put "&failmsg";
  put "&failmsg";
  put "&failmsg";
  put "&failmsg";
  put ;
  put "*********************************************************************************************";

  %qa_finish(failmsg=&failmsg);

%mend qa_failprint;

%macro qa_cont(dsname=,obsyesnona=,note=);

  %let cnum = %eval(&cnum + 1);

  %let obsyesnona = %upcase(&obsyesnona);

  %global dsname&cnum note&cnum obscount&cnum varcount&cnum dtime&cnum 
          cresults&cnum elapsed_min_&cnum elapsed_hrs_&cnum;
  %let dsname&cnum = &dsname;
  %let note&cnum = &note;

  proc datasets lib=work nolist;
    delete contents_temp;
  run;

  proc contents data=&dsname noprint 
                 out=contents_temp (keep=nobs libname memname varnum crdate);
  run;

  proc sort data=contents_temp; 
    by descending varnum;
  run;

  data testcr;
    set contents_temp(obs=1);

    call symput("obscount&cnum",left(trim(nobs)));
    call symput("varcount&cnum",left(trim(varnum)));
    call symput("dtime&cnum",put(crdate,datetime16.));

    obsyesnona = "&obsyesnona";
    obsyesnona = upcase(compress(obsyesnona));
    if obsyesnona = "YES" then do;
      if nobs > 0 then call symput("cresults&cnum","PASSED-- Dataset &dsname Has Observations, as expected");
      else call symput("cresults&cnum","FAILED-- &dsname Has No Observation but should");
    end;
    else if obsyesnona = "NO" then do;
      if nobs = 0 then call symput("cresults&cnum","PASSED-- &dsname Has No Observations, as expected");
      else call symput("cresults&cnum","FAILED-- Dataset &dsname Has Observation but should not");
    end;
    else if obsyesnona = "NA" then do;
      call symput("cresults&cnum","N/A-- No Contents Assertion Performed for Dataset &dsname");
    end;

    %if %eval(&cnum) > 1 %then %do;
      %let tempnum = %eval(&cnum - 1);
      format prevdate datetime16.;
      prevdate = input("&&dtime&tempnum",datetime16.);
      elapsed_time_minutes = (crdate - prevdate) / 60;
      elapsed_time_hours = elapsed_time_minutes / 60;
      call symput("elapsed_min_&cnum",left(trim(round(elapsed_time_minutes,.001))));
      call symput("elapsed_hrs_&cnum",left(trim(round(elapsed_time_hours,.001))));
    %end;

  run;

  %if %qsubstr(%nrbquote(&&cresults&cnum),1,4)=FAIL %then %do;
    data _null_;
      %qa_failprint(failmsg=&&cresults&cnum);
      abort cancel;
    run;
  %end;

%mend qa_cont;

%macro qa_check_results(checkdesc);

  %let checknum = %eval(&checknum + 1);

  %global checkresult&checknum;

  proc datasets lib=work nolist;
    delete check_temp;
  run;

  %let checkresult&checknum = PASSED-- &checkdesc -- TRUE;

  data _null_;
    set check (where=(result=0) obs=1);

    if result = 0 then do;
      %qa_failprint(failmsg=STAND-ALONE ASSERTION CHECK &checknum FAILED-- &checkdesc -- NOT TRUE);
      abort cancel;
    end;

  run;

%mend qa_check_results;

%macro qa_assert(assertion);

    %if %upcase("&assertion.") ne %upcase("&prev_assertion.") %then %do;

      %let anum = %eval(&anum + 1);

      %global assertion&anum. aresult&anum;
      %let assertion&anum = &assertion;

      %let aresult&anum = PASSED;

      %let prev_assertion = &assertion;

    %end;

    if &assertion. = 0 then do;
      %qa_failprint(failmsg=(WITHIN DATASET ASSERTION CHECK FAILED-- &assertion -- NOT TRUE));
      abort cancel;
    end;

%mend qa_assert;


/* ---- Demo_assert.sas; the steps the author marks as designed to fail are left out ---- */
%qa_setup;


data states us (keep=state_code state_total_obs) probs;
  set testdata.states;
  if state_code = 'US' then output us;
  else if state_code = "XX" then output probs;
  else output states;
run;

* Check the contents of these datasets;
%qa_cont(dsname=states,obsyesnona=YES,note=States data without total);
%qa_cont(dsname=us,obsyesnona=YES,note=Total Only);
%qa_cont(dsname=probs,obsyesnona=NO,note=Total Only);


data check;
  set states;
  if state_code = "US" then result = 0;
  else result = 1;
run;

%qa_check_results(No US Total included in states dataset);



proc sort data=states nodupkey;  by state_code; run;

%qa_cont(dsname=states,obsyesnona=YES,note=States data de-duplicated);
%qa_cont(dsname=states,obsyesnona=NA,note=States data de-duplicated);

data total_comp (keep=state_code total);
  set states end=lastobs;
  if _n_ = 1 then total = 0;
  retain total;
  total = total + state_total_obs;
  if lastobs then do;
    state_code = "US";
    output;
  end;
run;

%qa_cont(dsname=total_comp,obsyesnona=YES,note=States collapsed to total only);

data compare_them;
  merge total_comp us;
  by state_code;
  %qa_assert(1);
  %qa_assert((1=1));
  %qa_assert((round(total,.01) = round(state_total_obs,.01)));



run;

%qa_cont(dsname=compare_them,obsyesnona=YES,note=Comparison dataset);

%qa_finish(withinds=N);
