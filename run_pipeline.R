# Master Orchestrator: SDTM -> ADaM (ADSL + ADNCA) -> Regulatory XPT & Dataset-JSON

source("R/01_build_adsl.R")
source("R/02_build_adnca.R")
source("R/03_export_regulatory.R")

run_all <- function() {
  start_time <- Sys.time()
  message("=== Starting CDISC SDTM-to-ADaM (ADSL + ADNCA) Pipeline ===")
  
  adsl     <- build_adsl()
  adnca    <- build_adnca(adsl)
  manifest <- export_regulatory_datasets(adsl, adnca, out_dir = "outputs/adam")
  
  elapsed <- round(as.numeric(difftime(Sys.time(), start_time, units = "secs")), 2)
  message(sprintf("=== Pipeline Succeeded in %s seconds ===", elapsed))
  print(manifest)
}

run_all()