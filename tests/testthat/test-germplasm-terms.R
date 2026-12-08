test_that("every identifier gets a row that says what kind it is", {
  local_cache()
  terms <- t3_germplasm_terms("T3/Test", fake_germ_conn())
  expect_named(terms, c("germplasm_db_id", "germplasm_name", "term", "term_type"))
  expect_equal(sort(unique(terms$term_type)),
               c("accession_number", "name", "synonym"))
  # 3 names + 2 accession numbers + 3 synonyms
  expect_equal(nrow(terms), 8)
  expect_equal(sort(terms$term[terms$term_type == "synonym"]),
               c("OLD_ONE", "PRELIM_1", "PRELIM_2"))
  # Every term is traceable to its accession.
  expect_equal(terms$germplasm_name[terms$term == "PRELIM_2"], "ACC_TWO")
  expect_equal(terms$germplasm_db_id[terms$term == "PRELIM_2"], "2")
})

test_that("a caller can ask for only the kinds it matches on", {
  local_cache()
  conn <- fake_germ_conn()
  terms <- t3_germplasm_terms("T3/Test", conn, term_types = c("name", "synonym"))
  expect_equal(sort(unique(terms$term_type)), c("name", "synonym"))
  expect_false(any(terms$term == "PI 111"))
  expect_equal(nrow(t3_germplasm_terms("T3/Test", conn, term_types = "name")), 3)
})

test_that("blank and missing identifiers never become terms", {
  local_cache()
  recs <- list(
    list(germplasmDbId = "1", germplasmName = "A", accessionNumber = "",
         synonyms = list("", NA, "REAL")),
    list(germplasmDbId = "2", germplasmName = "B", accessionNumber = NULL,
         synonyms = NULL))
  terms <- t3_germplasm_terms("T3/Test", fake_germ_conn(recs))
  expect_equal(sort(terms$term), c("A", "B", "REAL"))
})
