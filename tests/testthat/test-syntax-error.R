## Runs one parse with fresh R-side state; returns what it printed and the
## error it raised (NULL when it raised none).
.syntaxErrorReport <- function(record, entry, args) {
  .clearNonmem2rx()
  .Call(`_nonmem2rx_setRecord`, record)
  .out <- utils::capture.output(
    .res <- tryCatch(do.call(.Call, c(list(get(entry)), args)),
                     error = function(e) e),
    type = "output"
  )
  .clearNonmem2rx()
  list(out = .out, err = if (inherits(.res, "error")) .res)
}

.pkReport <- function(code) {
  .syntaxErrorReport("$PK", "_nonmem2rx_trans_abbrev",
                     list(code, "$PK", 0L, 0L))
}

## A .lst parse that fails with a syntax error.
.lstFailure <- function() {
  .syntaxErrorReport("NONMEM output (.lst)", "_nonmem2rx_trans_lst",
                     list("+", TRUE))
}

## Parses .lst text with nmlst()'s state reset and one theta named, so that
## a one-value covariance block would fit; returns the covariance stored.
.lstCov <- function(txt, cov) {
  .resetLst(FALSE)
  .nmlst$theta <- c(theta1 = 1)
  utils::capture.output(
    tryCatch(.Call(`_nonmem2rx_trans_lst`, txt, cov), error = function(e) NULL)
  )
  .nmlst$cov
}

## The registered trans_*() entry points, one per grammar.
.transEntries <- function() {
  grep("^_nonmem2rx_trans_",
       names(getDLLRegisteredRoutines("nonmem2rx")$.Call),
       value = TRUE)
}

## Each pinned error is the first token on its line.  dparser 1.3.1-15
## reports an error that follows other tokens on its line at a later column
## than 1.3.1-14 does, so only these reports are the same with both.

test_that("a record syntax error prints its whole report", {
  .rep <- .pkReport(") CL = 1")
  expect_s3_class(.rep$err, "error")
  expect_identical(conditionMessage(.rep$err), paste0(
    "$PK syntax error:\n",
    "\n:001: ) CL = 1\n      ^\n",
    "more errors could be listed above"
  ))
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
  expect_identical(conditionMessage(.first$err), paste0(
    "$PK syntax error:\n",
    "\n:003: ) KA = 3\n      ^\n",
    "more errors could be listed above"
  ))
  expect_identical(.second$out, .first$out)
  expect_identical(conditionMessage(.second$err), conditionMessage(.first$err))
})

test_that("the error message carries the first syntax error's highlight", {
  ## both errors are reported, and the message carries only the first one's
  ## highlight
  .rep <- .pkReport("CL = THETA(1)\n) V = 1\n) KA = 3")
  expect_identical(sum(trimws(.rep$out) == "^"), 2L)
  expect_identical(conditionMessage(.rep$err), paste0(
    "$PK syntax error:\n",
    "\n:002: ) V = 1\n      ^\n",
    "more errors could be listed above"
  ))
})

test_that("every grammar's failed parse prints its own header", {
  ## one failing parse per entry point, each after a report that reached
  ## line 3, so a missing reset in any of them drops the header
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
    ## .lst names its own record
    list("NONMEM output (.lst)", "_nonmem2rx_trans_lst", list("+", TRUE))
  )
  expect_setequal(vapply(.cases, `[[`, character(1), 2L), .transEntries())
  for (.case in .cases) {
    .pkReport("CL = THETA(1)\nV = THETA(2)\n) KA = 3")
    .rep <- do.call(.syntaxErrorReport, .case)
    expect_identical(
      .rep$out[1:2],
      c(paste(.case[[1]], "record syntax error:"), strrep("=", 80)),
      info = .case[[2]]
    )
  }
})

test_that("a good parse after a failed .lst parse raises nothing", {
  ## one minimal record per entry point, each after a failed .lst parse,
  ## whose error must not be raised again by the next parse
  .cases <- list(
    list("$THETA", "_nonmem2rx_trans_theta", list("1", 0L)),
    list("$OMEGA", "_nonmem2rx_trans_omega", list("0.1", "eta", 0L)),
    list("$MODEL", "_nonmem2rx_trans_model", list("COMP=(CENTRAL)")),
    list("$INPUT", "_nonmem2rx_trans_input", list("ID TIME DV")),
    list("$TABLE", "_nonmem2rx_trans_tab", list("ID TIME")),
    list("$SUBROUTINES", "_nonmem2rx_trans_sub", list("ADVAN2 TRANS2")),
    list("$DATA", "_nonmem2rx_trans_data", list("data.csv")),
    list("$ABBR", "_nonmem2rx_trans_abbrec", list("")),
    list("$PK", "_nonmem2rx_trans_abbrev", list("CL = 1", "$PK", 0L, 0L)),
    list("NONMEM output (.lst)", "_nonmem2rx_trans_lst",
         list("+     3.0000E+00  4.0000E+00", TRUE))
  )
  expect_setequal(vapply(.cases, `[[`, character(1), 2L), .transEntries())
  for (.case in .cases) {
    expect_s3_class(.lstFailure()$err, "error")
    .rep <- do.call(.syntaxErrorReport, .case)
    expect_null(.rep$err, info = .case[[2]])
    expect_identical(.rep$out, character(0), info = .case[[2]])
  }
})

test_that("a .lst syntax error raises its own report", {
  ## the report is raised before pushList(), which cannot read the list a
  ## failed parse never built
  .rep <- .syntaxErrorReport("NONMEM output (.lst)", "_nonmem2rx_trans_lst",
                             list(") 1.0", TRUE))
  expect_identical(conditionMessage(.rep$err), paste0(
    "NONMEM output (.lst) syntax error:\n",
    "\n:001: ) 1.0\n      ^\n",
    "more errors could be listed above"
  ))
  expect_identical(.rep$out, c(
    "NONMEM output (.lst) record syntax error:",
    strrep("=", 80),
    "",
    "NONMEM output (.lst) syntax error:",
    ":001: ) 1.0",
    "      ^",
    strrep("=", 80)
  ))
})

test_that("nmlst() drops a covariance block it cannot parse, quietly", {
  ## strictLst = FALSE drops the block without its report; strict mode
  ## raises the report
  .res <- system.file("mods/cpt/runODE032.res", package = "nonmem2rx")
  expect_false(is.null(nmlst(.res)$cov))
  .lst <- readLines(.res)
  .i <- which(.lst == "+        8.88E-04")
  expect_length(.i, 1L)
  .lst[.i] <- ")        8.88E-04"
  .file <- withr::local_tempfile(fileext = ".res")
  writeLines(.lst, .file)
  .out <- utils::capture.output(.quiet <- nmlst(.file, strictLst = FALSE))
  expect_identical(.out, character(0))
  expect_null(.quiet$cov)
  .out <- utils::capture.output(
    .err <- tryCatch(nmlst(.file, strictLst = TRUE), error = function(e) e)
  )
  expect_match(conditionMessage(.err), "NONMEM output (.lst) syntax error:",
               fixed = TRUE)
  expect_identical(.out[1], "NONMEM output (.lst) record syntax error:")
})

test_that("a report shows each source line once, with its own number", {
  ## the first error's line is not printed again before the second error,
  ## and the lines after the last error, an empty one included, are numbered
  ## from the line below it
  .rep <- .pkReport("CL = THETA(1)\n) V = 1\n) KA = 3\nKE = 4\n\nKM = 5")
  expect_s3_class(.rep$err, "error")
  expect_identical(.rep$out, c(
    "$PK record syntax error:",
    strrep("=", 80),
    ":001: CL = THETA(1)",
    "",
    "$PK syntax error:",
    ":002: ) V = 1",
    "      ^",
    "",
    "$PK syntax error:",
    ":003: ) KA = 3",
    "      ^",
    ":004: KE = 4",
    ":005: ",
    ":006: KM = 5",
    strrep("=", 80)
  ))
})

test_that("an error on a one-character line keeps its caret", {
  ## the highlighted character is clamped to the line's last one, so the
  ## line's terminating NUL never enters the report or the message
  .rep <- .pkReport("CL = 1\n+")
  expect_identical(conditionMessage(.rep$err), paste0(
    "$PK syntax error:\n",
    "\n:002: +\n      ^\n",
    "more errors could be listed above"
  ))
  expect_identical(.rep$out, c(
    "$PK record syntax error:",
    strrep("=", 80),
    ":001: CL = 1",
    "",
    "$PK syntax error:",
    ":002: +",
    "      ^",
    strrep("=", 80)
  ))
})

test_that("a translation error report has its header and the whole record", {
  .rep <- .pkReport("CL = THETA(1)\nV = COMACT\nKA = 3")
  expect_identical(conditionMessage(.rep$err),
                   "'COMACT' NONMEM reserved variable is not translated")
  expect_identical(.rep$out, c(
    "$PK record syntax error:",
    strrep("=", 80),
    ":ERR: 'COMACT' NONMEM reserved variable is not translated:",
    "",
    ":001: CL = THETA(1)",
    ":002: V = COMACT",
    ":003: KA = 3",
    strrep("=", 80)
  ))
})

test_that("a .lst parse after a failed covariance parse reads no covariance", {
  ## every parse starts reading no block (lstType 0, or the covariance with
  ## cov = TRUE), so a bare value with no section line is not stored as a
  ## covariance matrix, even after a failed cov = TRUE parse
  expect_null(.lstCov("1.0000E+00", FALSE))
  expect_null(.lstCov("+", TRUE))
  expect_null(.lstCov("1.0000E+00", FALSE))
  .resetLst(FALSE)
})
