res <- testthat::test_dir("tests/testthat", stop_on_failure = TRUE)
cat("\n[PASS] All unit verification tests passed at:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), "\n")