## Runs one parse with fresh R-side state; returns what it printed and the
## error it raised.
.syntaxErrorReport <- function(record, entry, args) {
  .clearNonmem2rx()
  .Call(`_nonmem2rx_setRecord`, record)
  .out <- utils::capture.output(
    .err <- tryCatch(do.call(.Call, c(list(get(entry)), args)),
                     error = function(e) e),
    type = "output"
  )
  .clearNonmem2rx()
  list(out = .out, err = .err)
}

.pkReport <- function(code) {
  .syntaxErrorReport("$PK", "_nonmem2rx_trans_abbrev",
                     list(code, "$PK", 0L, 0L))
}

## Each pinned error is the first token on its line.  dparser 1.3.1-15
## reports an error that follows other tokens on its line at a later column
## than 1.3.1-14 does, so only these reports are the same with both.

test_that("a record syntax error prints its whole report", {
  .rep <- .pkReport(") CL = 1")
  expect_s3_class(.rep$err, "error")
  expect_identical(conditionMessage(.rep$err), "$PK syntax error:\n")
  expect_identical(.rep$out, c(
    "$PK record syntax error:",
    strrep("=", 80),
    "",
    "$PK syntax error:",
    ":001: ) CL = 1",
    "      ^",
    strrep("=", 80)
  ))
})

test_that("a failed parse prints the header and earlier lines again", {
  ## lastSyntaxErrorLine is the source line a report has reached; a parse
  ## that kept the previous report's value printed no header and fewer lines
  .code <- "CL = THETA(1)\nV = THETA(2)\n) KA = 3"
  .first <- .pkReport(.code)
  .second <- .pkReport(.code)
  expect_identical(.first$out, c(
    "$PK record syntax error:",
    strrep("=", 80),
    ":001: CL = THETA(1)",
    ":002: V = THETA(2)",
    "",
    "$PK syntax error:",
    ":003: ) KA = 3",
    "      ^",
    strrep("=", 80)
  ))
  expect_identical(.second$out, .first$out)
})

test_that("every grammar's parse starts its own report", {
  ## one failing parse per registered trans_*() entry point, each after a
  ## report that reached line 3, so a missing reset in any of them drops the
  ## header
  .cases <- list(
    list("$THETA", "_nonmem2rx_trans_theta", list(") 1", 0L)),
    list("$OMEGA", "_nonmem2rx_trans_omega", list(") 0.1", "eta", 0L)),
    list("$MODEL", "_nonmem2rx_trans_model", list(") COMP=(CENTRAL)")),
    list("$INPUT", "_nonmem2rx_trans_input", list(") ID TIME DV")),
    list("$TABLE", "_nonmem2rx_trans_tab", list(") ID TIME")),
    list("$SUBROUTINES", "_nonmem2rx_trans_sub", list(") ADVAN2 TRANS2")),
    list("$DATA", "_nonmem2rx_trans_data", list("data.csv IGNORE=((")),
    list("$ABBR", "_nonmem2rx_trans_abbrec", list(") REPLACE")),
    list("$PK", "_nonmem2rx_trans_abbrev", list(") CL = 1", "$PK", 0L, 0L)),
    ## .lst names its own record, and its failed parse ends in an R error
    ## before finalizeSyntaxError(), so it runs last
    list("NONMEM output (.lst)", "_nonmem2rx_trans_lst", list("+", TRUE))
  )
  .entries <- grep("^_nonmem2rx_trans_",
                   names(getDLLRegisteredRoutines("nonmem2rx")$.Call),
                   value = TRUE)
  expect_setequal(vapply(.cases, `[[`, character(1), 2L), .entries)
  for (.case in .cases) {
    .pkReport("CL = THETA(1)\nV = THETA(2)\n) KA = 3")
    .rep <- do.call(.syntaxErrorReport, .case)
    expect_identical(
      .rep$out[1:2],
      c(paste(.case[[1]], "record syntax error:"), strrep("=", 80)),
      info = .case[[2]]
    )
  }
  ## the .lst parse leaves its message in firstErr, and the next parse raises
  ## it; take that here so later tests start clean
  .pkReport("CL = 1")
})
