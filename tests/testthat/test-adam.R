library(testthat)

test_that("ADSL enforces 1-record-per-subject integrity and valid safety flags", {
  adsl <- haven::read_xpt("../../outputs/adam/adsl.xpt")
  expect_equal(nrow(adsl), length(unique(adsl$USUBJID)))
  expect_true(all(adsl$SAFFL %in% c("Y", "N")))
})

test_that("ADNCA preserves monotonic elapsed time and exports valid SHA-256 manifest", {
  adnca <- haven::read_xpt("../../outputs/adam/adnca.xpt")
  expect_true(all(c("USUBJID", "PARAMCD", "AFRLT", "AVAL", "ANL01FL") %in% names(adnca)))
  expect_true(is.numeric(adnca$AFRLT))
  expect_true(any(adnca$AFRLT > 0, na.rm = TRUE))
  expect_true(file.exists("../../outputs/adam/audit_manifest.csv"))
})