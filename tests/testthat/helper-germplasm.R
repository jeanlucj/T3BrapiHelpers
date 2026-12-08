# Every test that touches the cache gets its own throwaway root, so the suite can
# never read or write the real shared cache.
local_cache <- function(env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  withr::local_options(T3Cache.cache_root = root, T3GenoTools.cache_root = NULL,
                       .local_envir = env)
  withr::local_envvar(T3_CACHE = "", T3GENOTOOLS_CACHE = "", .local_envir = env)
  root
}

# BrAPI germplasm records as the two T3 generations return them: v1 gives
# synonyms as bare strings, v2 as objects with a $synonym field.
germ_records <- function() {
  list(
    list(germplasmDbId = "1", germplasmName = "ACC_ONE",
         accessionNumber = "PI 111", synonyms = list("PRELIM_1", "OLD_ONE"),
         species = "Avena sativa", pedigree = "A/B"),
    list(germplasmDbId = "2", germplasmName = "ACC_TWO",
         accessionNumber = "PI 222",
         synonyms = list(list(synonym = "PRELIM_2", type = "accession_name")),
         species = "Avena sativa", pedigree = NULL),
    list(germplasmDbId = "3", germplasmName = "ACC_THREE",
         accessionNumber = NULL, synonyms = list(),
         species = "Avena sativa", pedigree = "C/D"),
    # No name at all: not a searchable accession, and must not become a row.
    list(germplasmDbId = "4", germplasmName = NULL, accessionNumber = "PI 444",
         synonyms = list(), species = NULL, pedigree = NULL)
  )
}

# A connection that pages like BrAPI.R's $get() and counts its requests, so a
# test can prove the cache was used.
fake_germ_conn <- function(records = germ_records()) {
  calls <- new.env(); calls$n <- 0L
  list(
    calls = calls,
    get = function(call, query = list(), ...) {
      calls$n <- calls$n + 1L
      if (!identical(call, "germplasm")) stop("unexpected call: ", call)
      page <- as.integer(query$page %||% 0L)
      size <- as.integer(query$pageSize %||% 1000L)
      total <- length(records)
      from <- page * size + 1L
      to   <- min(total, (page + 1L) * size)
      list(metadata = list(pagination = list(
             currentPage = page, pageSize = size, totalCount = total,
             totalPages = max(1L, ceiling(total / size)))),
           data = if (from > total) list() else records[from:to])
    })
}
