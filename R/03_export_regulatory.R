# Purpose: Export CDISC-compliant SAS XPT (.xpt) and Dataset-JSON (.json) files

suppressPackageStartupMessages({
  library(xportr)
  library(datasetjson)
  library(dplyr)
  library(readr)
  library(digest)
})

`%||%` <- function(a, b) if (is.null(a)) b else a

export_regulatory_datasets <- function(adsl, adnca, out_dir = "outputs/adam") {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  message("[03_export_regulatory] Applying CDISC labels/lengths and exporting XPT + Dataset-JSON...")
  
  # 1. Variable & dataset metadata definitions
  adsl_dataset_spec <- tibble::tribble(
    ~dataset, ~label,
    "ADSL",   "Subject-Level Analysis Dataset"
  )
  
  adnca_dataset_spec <- tibble::tribble(
    ~dataset, ~label,
    "ADNCA",  "PK NCA Analysis Dataset"
  )
  
  adsl_var_spec <- tibble::tribble(
    ~dataset, ~variable, ~label, ~length,
    "ADSL", "STUDYID",  "Study Identifier", 20L,
    "ADSL", "USUBJID",  "Unique Subject Identifier", 30L,
    "ADSL", "SUBJID",   "Subject Identifier for the Study", 20L,
    "ADSL", "SITEID",   "Study Site Identifier", 20L,
    "ADSL", "AGE",      "Age", 8L,
    "ADSL", "AGEU",     "Age Units", 10L,
    "ADSL", "AGEGR1",   "Pooled Age Group 1", 15L,
    "ADSL", "AGEGR1N",  "Pooled Age Group 1 (N)", 8L,
    "ADSL", "SEX",      "Sex", 10L,
    "ADSL", "RACE",     "Race", 50L,
    "ADSL", "ETHNIC",   "Ethnicity", 50L,
    "ADSL", "ARMCD",    "Planned Arm Code", 20L,
    "ADSL", "ARM",      "Description of Planned Arm", 50L,
    "ADSL", "ACTARMCD", "Actual Arm Code", 20L,
    "ADSL", "ACTARM",   "Description of Actual Arm", 50L,
    "ADSL", "TRT01P",   "Planned Treatment for Period 01", 50L,
    "ADSL", "TRT01A",   "Actual Treatment for Period 01", 50L,
    "ADSL", "TRTSDTM",  "Datetime of First Exposure to Treatment", 8L,
    "ADSL", "TRTSDT",   "Date of First Exposure to Treatment", 8L,
    "ADSL", "TRTEDTM",  "Datetime of Last Exposure to Treatment", 8L,
    "ADSL", "TRTEDT",   "Date of Last Exposure to Treatment", 8L,
    "ADSL", "TRTDURD",  "Total Treatment Duration (Days)", 8L,
    "ADSL", "SAFFL",    "Safety Population Flag", 5L,
    "ADSL", "PKFL",     "Pharmacokinetic Population Flag", 5L
  )
  
  adnca_var_spec <- tibble::tribble(
    ~dataset, ~variable, ~label, ~length,
    "ADNCA", "STUDYID", "Study Identifier", 20L,
    "ADNCA", "USUBJID", "Unique Subject Identifier", 30L,
    "ADNCA", "ASEQ",    "Analysis Sequence Number", 8L,
    "ADNCA", "PARAMCD", "Parameter Code", 15L,
    "ADNCA", "PARAM",   "Parameter", 60L,
    "ADNCA", "AVAL",    "Analysis Value", 8L,
    "ADNCA", "AVALU",   "Analysis Value Unit", 20L,
    "ADNCA", "BLQFL",   "Below Limit of Quantitation Flag", 5L,
    "ADNCA", "AVISIT",  "Analysis Visit", 25L,
    "ADNCA", "AVISITN", "Analysis Visit (N)", 8L,
    "ADNCA", "ATPT",    "Analysis Timepoint", 40L,
    "ADNCA", "ATPTN",   "Analysis Timepoint (N)", 8L,
    "ADNCA", "ADT",     "Analysis Date", 8L,
    "ADNCA", "ADTM",    "Analysis Datetime", 8L,
    "ADNCA", "ADY",     "Analysis Relative Day", 8L,
    "ADNCA", "AFRLT",   "Actual Rel Time from First Dose (h)", 8L,
    "ADNCA", "NFRLT",   "Nominal Rel Time from First Dose (h)", 8L,
    "ADNCA", "ARRLT",   "Actual Rel Time from Ref Dose (h)", 8L,
    "ADNCA", "NRRLT",   "Nominal Rel Time from Ref Dose (h)", 8L,
    "ADNCA", "DOSEA",   "Actual Treatment Dose", 8L,
    "ADNCA", "DOSEU",   "Treatment Dose Units", 20L,
    "ADNCA", "ROUTE",   "Route of Administration", 30L,
    "ADNCA", "TRT01P",  "Planned Treatment for Period 01", 50L,
    "ADNCA", "TRT01A",  "Actual Treatment for Period 01", 50L,
    "ADNCA", "AGE",     "Age", 8L,
    "ADNCA", "SEX",     "Sex", 10L,
    "ADNCA", "RACE",    "Race", 50L,
    "ADNCA", "SAFFL",   "Safety Population Flag", 5L,
    "ADNCA", "PKFL",    "Pharmacokinetic Population Flag", 5L,
    "ADNCA", "ANL01FL", "Analysis Flag 01", 5L
  )
  
  # 2. Label variables, attach dataset labels, apply lengths, and export SAS XPT V5 files
  adsl_labeled <- adsl %>%
    xportr_label(adsl_var_spec, domain = "ADSL") %>%
    xportr_length(adsl_var_spec, domain = "ADSL") %>%
    xportr_df_label(adsl_dataset_spec, domain = "ADSL")
  
  adnca_labeled <- adnca %>%
    xportr_label(adnca_var_spec, domain = "ADNCA") %>%
    xportr_length(adnca_var_spec, domain = "ADNCA") %>%
    xportr_df_label(adnca_dataset_spec, domain = "ADNCA")
  
  adsl_xpt_path  <- file.path(out_dir, "adsl.xpt")
  adnca_xpt_path <- file.path(out_dir, "adnca.xpt")
  
  xportr_write(adsl_labeled, path = adsl_xpt_path)
  xportr_write(adnca_labeled, path = adnca_xpt_path)
  
  # 3. Export CDISC Dataset-JSON v1.1 files
  adsl_json_path  <- file.path(out_dir, "adsl.json")
  adnca_json_path <- file.path(out_dir, "adnca.json")
  
  ds_adsl <- dataset_json(
    adsl_labeled,
    item_oid = "IG.ADSL",
    name = "ADSL",
    dataset_label = "Subject-Level Analysis Dataset",
    columns = tibble(
      itemOID = paste0("IT.ADSL.", names(adsl_labeled)),
      name = names(adsl_labeled),
      label = sapply(adsl_labeled, function(x) attr(x, "label") %||% ""),
      dataType = ifelse(sapply(adsl_labeled, is.numeric), "double", "string")
    )
  )
  write_dataset_json(ds_adsl, file = adsl_json_path)
  
  ds_adnca <- dataset_json(
    adnca_labeled,
    item_oid = "IG.ADNCA",
    name = "ADNCA",
    dataset_label = "PK NCA Analysis Dataset",
    columns = tibble(
      itemOID = paste0("IT.ADNCA.", names(adnca_labeled)),
      name = names(adnca_labeled),
      label = sapply(adnca_labeled, function(x) attr(x, "label") %||% ""),
      dataType = ifelse(sapply(adnca_labeled, is.numeric), "double", "string")
    )
  )
  write_dataset_json(ds_adnca, file = adnca_json_path)
  
  # 4. Generate SHA-256 checksum manifest for FDA CSA auditability
  artifacts <- c(adsl_xpt_path, adnca_xpt_path, adsl_json_path, adnca_json_path)
  manifest <- tibble(
    file = basename(artifacts),
    rows = c(nrow(adsl_labeled), nrow(adnca_labeled), nrow(adsl_labeled), nrow(adnca_labeled)),
    cols = c(ncol(adsl_labeled), ncol(adnca_labeled), ncol(adsl_labeled), ncol(adnca_labeled)),
    sha256 = sapply(artifacts, digest, algo = "sha256", file = TRUE),
    generated_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  )
  write_csv(manifest, file.path(out_dir, "audit_manifest.csv"))
  
  message("[03_export_regulatory] All regulatory files and SHA-256 manifest written to ", out_dir)
  return(manifest)
}