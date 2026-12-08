test_that("the whole database comes back as one tidy table", {
  local_cache()
  conn <- fake_germ_conn()
  germ <- t3_germplasm_table("T3/Test", conn)
  expect_named(germ, c("germplasm_db_id", "germplasm_name", "accession_number",
                       "synonyms", "species", "pedigree"))
  # The record with no germplasmName is not a searchable accession.
  expect_equal(nrow(germ), 3)
  expect_equal(germ$germplasm_name, c("ACC_ONE", "ACC_THREE", "ACC_TWO"))
  expect_equal(germ$accession_number, c("PI 111", NA, "PI 222"))
  # v1 bare strings and v2 {synonym, type} objects both read.
  expect_equal(germ$synonyms[[1]], c("PRELIM_1", "OLD_ONE"))
  expect_equal(germ$synonyms[[3]], "PRELIM_2")
  expect_equal(germ$synonyms[[2]], character(0))
  expect_equal(germ$pedigree, c("A/B", "C/D", NA))
})

test_that("one pull serves every later caller", {
  local_cache()
  conn <- fake_germ_conn()
  t3_germplasm_table("T3/Test", conn)
  n <- conn$calls$n
  expect_gt(n, 0)
  t3_germplasm_table("T3/Test", conn)
  t3_germplasm_terms("T3/Test", conn)
  t3_alias_lookup("T3/Test", conn)
  expect_equal(conn$calls$n, n)        # nothing asked the server again
})

test_that("the entry is keyed by the database, not by an accession list", {
  root <- local_cache()
  conn <- fake_germ_conn()
  t3_alias_lookup("T3/Test", conn, germplasm_names = "ACC_ONE")
  t3_alias_lookup("T3/Test", conn, germplasm_names = c("ACC_TWO", "ACC_THREE"))
  dir <- file.path(root, "v1", "T3_Test", "germplasm")
  expect_length(list.files(dir, pattern = "^germplasm_[0-9a-f]+\\.rds$"), 1)
  expect_equal(conn$calls$n, 1)
})

test_that("two spellings of one database share one entry", {
  local_cache()
  conn <- fake_germ_conn()
  t3_germplasm_table("T3/Barley", conn)
  n <- conn$calls$n
  t3_germplasm_table("barley.triticeaetoolbox.org", conn)
  t3_germplasm_table("T3_Barley", conn)
  expect_equal(conn$calls$n, n)
})

test_that("pagination is followed", {
  local_cache()
  conn <- fake_germ_conn()
  germ <- t3_germplasm_table("T3/Test", conn, page_size = 2L)
  expect_equal(nrow(germ), 3)         # 4 records over 2 pages, one unnamed
  expect_equal(conn$calls$n, 2)
})

test_that("reading a cached table needs neither a connection nor credentials", {
  local_cache()
  conn <- fake_germ_conn()
  t3_germplasm_table("T3/Test", conn)
  expect_equal(nrow(t3_germplasm_table("T3/Test")), 3)
})

test_that("no cache and no connection is an error that says what to do", {
  local_cache()
  expect_error(t3_germplasm_table("T3/Test"), "BrAPI connection")
  expect_error(t3_germplasm_table("T3/Test", list(get = "not a function")),
               "BrAPI connection")
})

test_that("refresh and the TTL both force a new pull", {
  local_cache()
  conn <- fake_germ_conn()
  t3_germplasm_table("T3/Test", conn)
  t3_germplasm_table("T3/Test", conn, refresh = TRUE)
  expect_equal(conn$calls$n, 2)

  f <- list.files(T3Cache::t3_cache_dir("T3/Test", "germplasm"),
                  pattern = "^germplasm_[0-9a-f]+\\.rds$", full.names = TRUE)
  Sys.setFileTime(f, Sys.time() - 40 * 86400)
  suppressMessages(t3_germplasm_table("T3/Test", conn, max_age_days = 30))
  expect_equal(conn$calls$n, 3)
  t3_germplasm_table("T3/Test", conn, max_age_days = 30)
  expect_equal(conn$calls$n, 3)       # fresh again
})

test_that("an empty answer is not cached as if it were the database", {
  local_cache()
  expect_error(t3_germplasm_table("T3/Test", fake_germ_conn(list())),
               "no records")
  expect_length(list.files(T3Cache::t3_cache_dir("T3/Test", "germplasm"),
                           pattern = "^germplasm_"), 0)
})
