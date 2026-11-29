# Purpose: Derive CDISC ADaM Pharmacokinetic NCA Analysis Dataset (ADNCA)

suppressPackageStartupMessages({
  library(admiral)
  library(dplyr)
  library(lubridate)
  library(stringr)
  library(pharmaversesdtm)
})

build_adnca <- function(adsl) {
  message("[02_build_adnca] Loading SDTM PC and EX domains...")
  data("pc", package = "pharmaversesdtm", envir = environment())
  data("ex", package = "pharmaversesdtm", envir = environment())
  
  pc <- convert_blanks_to_na(pc)
  ex <- convert_blanks_to_na(ex)
  
  # Filter to Plasma matrix if PCSPEC column is present (prevents Plasma/Urine collisions)
  if ("PCSPEC" %in% names(pc)) {
    pc <- pc %>% filter(toupper(PCSPEC) == "PLASMA")
  }
  
  # 1. Prepare EX dosing records with numeric datetimes and nominal relative time
  ex_dates <- ex %>%
    derive_vars_merged(
      dataset_add = adsl,
      new_vars = exprs(TRTSDTM, TRT01P, TRT01A, PKFL),
      by_vars = exprs(STUDYID, USUBJID)
    ) %>%
    filter(PKFL == "Y", EXDOSE > 0) %>%
    derive_vars_dtm(
      dtc = EXSTDTC,
      new_vars_prefix = "EXST",
      highest_imputation = "h",
      time_imputation = "00:00:00"
    ) %>%
    mutate(
      NFRLT = (VISITDY - 1) * 24,
      AFRLT = as.numeric(difftime(EXSTDTM, TRTSDTM, units = "hours"))
    ) %>%
    select(STUDYID, USUBJID, EXTRT, EXDOSE, EXDOSU, EXROUTE, EXSTDTM, NFRLT, AFRLT)
  
  # 2. Prepare PC concentration records and derive nominal/actual relative times
  pc_dates <- pc %>%
    derive_vars_merged(
      dataset_add = adsl,
      new_vars = exprs(TRTSDT, TRTSDTM, TRT01P, TRT01A, AGE, SEX, RACE, SAFFL, PKFL),
      by_vars = exprs(STUDYID, USUBJID)
    ) %>%
    filter(PKFL == "Y") %>%
    derive_vars_dtm(
      dtc = PCDTC,
      new_vars_prefix = "A",
      highest_imputation = "n"
    ) %>%
    derive_vars_dtm_to_dt(source_vars = exprs(ADTM)) %>%
    derive_vars_dy(reference_date = TRTSDT, source_vars = exprs(ADT)) %>%
    derive_var_nfrlt(
      new_var = NFRLT,
      tpt_var = PCTPT,
      visit_day = VISITDY
    ) %>%
    mutate(
      AFRLT = as.numeric(difftime(ADTM, TRTSDTM, units = "hours"))
    )
  
  # 3. Join most recent previous dose to each PK sample for ARRLT & NRRLT
  adnca <- pc_dates %>%
    derive_vars_joined(
      dataset_add = ex_dates,
      by_vars = exprs(STUDYID, USUBJID),
      order = exprs(EXSTDTM),
      new_vars = exprs(
        ADTM_PREV = EXSTDTM,
        NFRLT_PREV = NFRLT,
        DOSEA = EXDOSE,
        DOSEU = EXDOSU,
        ROUTE = EXROUTE
      ),
      join_vars = exprs(EXSTDTM),
      join_type = "all",
      filter_join = EXSTDTM <= ADTM,
      mode = "last",
      check_type = "none"
    ) %>%
    mutate(
      ARRLT = if_else(!is.na(ADTM_PREV),
                      as.numeric(difftime(ADTM, ADTM_PREV, units = "hours")),
                      AFRLT),
      NRRLT = if_else(!is.na(NFRLT_PREV), NFRLT - NFRLT_PREV, NFRLT),
      AVISITN = floor(NFRLT / 24) + 1,
      AVISIT  = paste("Day", AVISITN),
      PARAMCD = PCTESTCD,
      PARAM   = paste0(PCTEST, " (", PCSTRESU, ")"),
      BLQFL   = if_else(str_detect(coalesce(PCORRES, ""), "<|BLQ"), "Y", "N"),
      AVAL    = case_when(
        BLQFL == "Y" & NFRLT <= 0 ~ 0,
        BLQFL == "Y" & NFRLT > 0  ~ NA_real_,
        TRUE ~ PCSTRESN
      ),
      AVALU   = PCSTRESU,
      ATPT    = PCTPT,
      ATPTN   = PCTPTNUM,
      ANL01FL = if_else(!is.na(AVAL) & ARRLT >= 0, "Y", NA_character_)
    ) %>%
    arrange(STUDYID, USUBJID, PARAMCD, ADTM, PCSEQ) %>%
    derive_var_obs_number(
      new_var = ASEQ,
      by_vars = exprs(STUDYID, USUBJID),
      order = exprs(PARAMCD, ADTM, PCSEQ),
      check_type = "warning"
    ) %>%
    select(
      STUDYID, USUBJID, ASEQ, PARAMCD, PARAM, AVAL, AVALU, BLQFL,
      AVISIT, AVISITN, ATPT, ATPTN, ADT, ADTM, ADY,
      AFRLT, NFRLT, ARRLT, NRRLT, DOSEA, DOSEU, ROUTE,
      TRT01P, TRT01A, AGE, SEX, RACE, SAFFL, PKFL, ANL01FL
    )
  
  stopifnot(
    "ADNCA row count must be > 0" = nrow(adnca) > 0,
    "No negative AFRLT for post-dose records" = all(adnca$NFRLT >= 0, na.rm = TRUE)
  )
  
  message(sprintf("[02_build_adnca] Complete: %d PK records across %d subjects.",
                  nrow(adnca), n_distinct(adnca$USUBJID)))
  return(adnca)
}