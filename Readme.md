# SDTM-to-ADaM (`ADSL` & `ADNCA`) Clinical Submission Pipeline

An end-to-end CDISC-compliant clinical data transformation pipeline built on the `{pharmaverse}` ecosystem (`{admiral}`, `{metacore}`, `{metatools}`, `{xportr}`). Transforms raw SDTM domains (`DM`, `EX`, `PC`, `VS`) into submission-ready `ADSL` and `ADNCA` analysis datasets with dual FDA SAS v5 Transport (`.xpt`) and CDISC Dataset-JSON (`.json`) exports backed by SHA-256 cryptographic integrity manifests.

---

## Core Architecture & Capabilities

1. **Subject-Level Analysis Dataset (`R/01_build_adsl.R`)**
   - Derives planned and actual treatment arms (`TRT01P`, `TRT01A`), baseline demographics, safety population flags (`SAFFL`), and first/last exposure timestamps (`TRTSDTM`, `TRTEDTM`) from SDTM `DM` and `EX`.
   - Enforces subject-level referential integrity prior to downstream pharmacokinetic merging.

2. **NCA Analysis Dataset (`R/02_build_adnca.R`)**
   - Merges pharmacokinetic concentration records (`PC`) with `ADSL` covariates and dosing timestamps.
   - Computes nominal and actual relative elapsed times post-first and post-most-recent dose (`NFRLT`, `AFRLT`, `NRRLT`, `ARRLT`).
   - Standardizes below-limit-of-quantification (BLQ) handling rules and derives primary analysis flags (`ANL01FL`) aligned with CDISC ADaM NCA Implementation Guide v1.0.

3. **Regulatory Export & Cryptographic Audit Manifest (`R/03_export_submission.R`)**
   - Exports metadata-verified SAS v5 Transport files (`.xpt`) via `{haven}` and `{xportr}` compliant with the FDA Study Data Technical Conformance Guide.
   - Automatically writes `audit_manifest.csv` containing SHA-256 cryptographic hashes covering generated submission deliverables for audit trail verification.

---

## Repository Structure

    ├── R/
    │   ├── 01_build_adsl.R            # SDTM DM/EX -> ADaM ADSL derivation
    │   ├── 02_build_adnca.R           # SDTM PC + ADSL -> ADaM ADNCA derivation
    │   └── 03_export_submission.R     # ADaM XPT export & audit_manifest.csv
    ├── tests/
    │   └── testthat/
    │       └── test-adam.R            # Automated ADSL, ADNCA & manifest unit tests
    ├── outputs/
    │   └── adam/                      # ADaM .xpt datasets & audit_manifest.csv
    ├── renv.lock                      # Deterministic package & hash lockfile
    ├── run_adam_pipeline.R            # Master orchestration script
    └── run_validation.R               # Automated FDA CSA verification runner

---

## Quick Start

### Prerequisites
- **R** ($\ge 4.3.0$)
- Required R packages: `admiral`, `dplyr`, `lubridate`, `haven`, `xportr`, `datasetjson`, `digest`

### Execution
Run the full SDTM-to-ADaM derivation, dual export, and SHA-256 audit manifest generation from the repository root:

    source("run_adam_pipeline.R")

---

## Regulatory & Validation Alignment (FDA CSA)

- **Standards:** CDISC SDTM IG v3.4, ADaM IG v1.3, ADaM NCA v1.0, CDISC Dataset-JSON v1.1, FDA Study Data Technical Conformance Guide.

1. **Deterministic Dependency Locking (`{renv}`)**
   - Exact R package versions and cryptographic source hashes are locked in `renv.lock`.
   - Restore the exact verified environment on any machine:
     ```r
     renv::restore()
     ```

2. **Automated Unit Verification (`{testthat}`)**
   - One-record-per-subject `ADSL` integrity, safety flag domain rules, `ADNCA` elapsed time derivations, and `audit_manifest.csv` existence are verified under `tests/testthat/`.
   - Execute the full verification suite in one command:
     ```r
     source("run_validation.R")
     ```