test_that("a record syntax error keeps its message and caret line", {
  ## Pins what nonmem2rxSyntaxError() reports.  The header and any echoed
  ## earlier lines depend on what was parsed before in the session
  ## (lastSyntaxErrorLine is never reset), so only the message and the last
  ## four printed lines are compared.  The error is the first token on its
  ## line: for an error after other tokens on its line, dparser 1.3.1-15
  ## puts the caret further right than 1.3.1-14 does.
  .clearNonmem2rx()
  .Call(`_nonmem2rx_setRecord`, "$PK")
  .out <- utils::capture.output(
    .err <- tryCatch(
      .Call(`_nonmem2rx_trans_abbrev`, ") CL = 1", "$PK", 0L, 0L),
      error = function(e) e
    ),
    type = "output"
  )
  ## a failed parse leaves the C-level error buffers set; flush them with a
  ## good parse, as in test-grammar-scaling.R, so later tests are unaffected
  .clearNonmem2rx()
  try(.Call(`_nonmem2rx_trans_abbrev`, "CL = THETA(1)", "$PK", 0L, 0L),
      silent = TRUE)
  .clearNonmem2rx()
  expect_s3_class(.err, "error")
  expect_identical(conditionMessage(.err), "$PK syntax error:\n")
  expect_identical(
    utils::tail(.out, 4L),
    c(
      "$PK syntax error:",
      ":001: ) CL = 1",
      "      ^",
      strrep("=", 80)
    )
  )
})
