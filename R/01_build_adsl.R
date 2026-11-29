# Purpose: Derive CDISC ADaM Subject-Level Analysis Dataset (ADSL) from SDTM domains

suppressPackageStartupMessages({
  library(admiral)
  library(dplyr)
  library(lubridate)
  library(stringr)
  library(pharmaversesdtm)
})

build_adsl <- function() {
  message("[01_build_adsl] Loading SDTM domains (dm, ex, ds)...")
  data("dm", package = "pharmaversesdtm", envir = environment())
  data("ex", package = "pharmaversesdtm", envir = environment())
  data("ds", package = "pharmaversesdtm", envir = environment())
  
  dm <- convert_blanks_to_na(dm)
  ex <- convert_blanks_to_na(ex)
  ds <- convert_blanks_to_na(ds)
  
  # 1. Derive numeric exposure start/end datetimes in EX
  ex_ext <- ex %>%
    derive_vars_dtm(
      dtc = EXSTDTC,
      new_vars_prefix = "EXST",
      highest_imputation = "h",
      time_imputation = "00:00:00"
    ) %>%
    derive_vars_dtm(
      dtc = EXENDTC,
      new_vars_prefix = "EXEN",
      highest_imputation = "h",
      time_imputation = "23:59:59"
    )
  
  # 2. Build base ADSL from DM + planned/actual treatments
  adsl <- dm %>%
    filter(ARMCD != "SCRNFAIL") %>%
    mutate(
      TRT01P = ARM,
      TRT01A = ACTARM,
      AGEGR1 = case_when(
        AGE < 65 ~ "<65",
        AGE >= 65 & AGE < 75 ~ "65-74",
        AGE >= 75 ~ ">=75",
        TRUE ~ NA_character_
      ),
      AGEGR1N = case_when(
        AGE < 65 ~ 1L,
        AGE >= 65 & AGE < 75 ~ 2L,
        AGE >= 75 ~ 3L,
        TRUE ~ NA_integer_
      )
    ) %>%
    # First dose datetime (TRTSDTM) & last dose datetime (TRTEDTM)
    derive_vars_merged(
      dataset_add = ex_ext,
      filter_add = (EXDOSE > 0 | (EXDOSE == 0 & str_detect(EXTRT, "PLACEBO"))) & !is.na(EXSTDTM),
      new_vars = exprs(TRTSDTM = EXSTDTM, TRTSTMF = EXSTTMF),
      order = exprs(EXSTDTM, EXSEQ),
      mode = "first",
      by_vars = exprs(STUDYID, USUBJID)
    ) %>%
    derive_vars_merged(
      dataset_add = ex_ext,
      filter_add = (EXDOSE > 0 | (EXDOSE == 0 & str_detect(EXTRT, "PLACEBO"))) & !is.na(EXENDTM),
      new_vars = exprs(TRTEDTM = EXENDTM, TRTETMF = EXENTMF),
      order = exprs(EXENDTM, EXSEQ),
      mode = "last",
      by_vars = exprs(STUDYID, USUBJID)
    ) %>%
    derive_vars_dtm_to_dt(source_vars = exprs(TRTSDTM, TRTEDTM)) %>%
    derive_var_trtdurd() %>%
    # Population flags: Safety (SAFFL) and PK (PKFL)
    mutate(
      SAFFL = if_else(!is.na(TRTSDT), "Y", "N"),
      PKFL  = if_else(SAFFL == "Y" & !str_detect(TRT01A, "Placebo"), "Y", "N")
    ) %>%
    select(
      STUDYID, USUBJID, SUBJID, SITEID, AGE, AGEU, AGEGR1, AGEGR1N,
      SEX, RACE, ETHNIC, ARMCD, ARM, ACTARMCD, ACTARM,
      TRT01P, TRT01A, TRTSDTM, TRTSDT, TRTEDTM, TRTEDT, TRTDURD,
      SAFFL, PKFL
    )
  
  stopifnot(
    "ADSL row count must be > 0" = nrow(adsl) > 0,
    "USUBJID must be unique in ADSL" = n_distinct(adsl$USUBJID) == nrow(adsl)
  )
  
  message(sprintf("[01_build_adsl] Complete: %d subjects (%d PK-evaluable).",
                  nrow(adsl), sum(adsl$PKFL == "Y")))
  return(adsl)
}