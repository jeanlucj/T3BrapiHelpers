test_that("the lookup maps primaries to themselves and synonyms to primaries", {
  local_cache()
  lk <- t3_alias_lookup("T3/Test", fake_germ_conn())
  expect_equal(unname(lk[c("ACC_ONE", "ACC_TWO", "ACC_THREE")]),
               c("ACC_ONE", "ACC_TWO", "ACC_THREE"))
  expect_equal(unname(lk[c("PRELIM_1", "OLD_ONE", "PRELIM_2")]),
               c("ACC_ONE", "ACC_ONE", "ACC_TWO"))
  # Which is the whole point: a VCF sample carrying a demoted preliminary name
  # is relabelled to the accession downstream analysis keys on.
  expect_equal(unname(canonicalize_to_primary(c("PRELIM_1", "ACC_TWO", "UNKNOWN"), lk)),
               c("ACC_ONE", "ACC_TWO", "UNKNOWN"))
})

test_that("restricting to a caller's accessions keeps the old contract", {
  local_cache()
  conn <- fake_germ_conn()
  lk <- t3_alias_lookup("T3/Test", conn, germplasm_names = c("ACC_ONE", "NOBODY"))
  expect_equal(sort(names(lk)), c("ACC_ONE", "NOBODY", "OLD_ONE", "PRELIM_1"))
  # A requested name the database does not have maps to itself, not to NA: the
  # lookup relabels data, and an unknown name is left alone.
  expect_equal(unname(lk["NOBODY"]), "NOBODY")
  # Another accession's synonym is not in it.
  expect_false("PRELIM_2" %in% names(lk))
})

test_that("a primary name beats a synonym of the same string", {
  local_cache()
  recs <- list(
    list(germplasmDbId = "1", germplasmName = "SHARED", synonyms = list()),
    list(germplasmDbId = "2", germplasmName = "OTHER", synonyms = list("SHARED")))
  # The string is reported as ambiguous -- it is -- and the primary wins, which
  # is what build_synonym_lookup() has always done.
  expect_warning(lk <- t3_alias_lookup("T3/Test", fake_germ_conn(recs)),
                 "multiple primaries")
  expect_equal(unname(lk["SHARED"]), "SHARED")
})

test_that("one string standing for two accessions is warned about", {
  local_cache()
  recs <- list(
    list(germplasmDbId = "1", germplasmName = "A", synonyms = list("AMBIG")),
    list(germplasmDbId = "2", germplasmName = "B", synonyms = list("AMBIG")))
  expect_warning(lk <- t3_alias_lookup("T3/Test", fake_germ_conn(recs)),
                 "multiple primaries")
  expect_equal(unname(lk["AMBIG"]), "A")
})

test_that("an empty restriction gives an empty lookup, not the database", {
  local_cache()
  conn <- fake_germ_conn()
  lk <- t3_alias_lookup("T3/Test", conn, germplasm_names = character(0))
  expect_length(lk, 0)
  expect_equal(canonicalize_to_primary(c("PRELIM_1"), lk), "PRELIM_1")
})
