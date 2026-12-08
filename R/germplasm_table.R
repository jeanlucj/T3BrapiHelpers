# The germplasm/ tier of the shared cache: one whole-database table.
#
# The same whole-database pull of names, synonyms and accession numbers used to
# exist in seven forms across the sibling repositories -- two raw dumps, three
# variants per crop in one repo, one file per accession in another, two standalone
# synonym maps, and a request-keyed `synonyms` cache keyed by one caller's
# accession list. Two of them were full downloads of the same database differing
# by one column. This is the one copy.
#
# Whole-database, not keyed by accession list, on purpose. It is 2-8 MB per crop;
# five of the seven copies already were whole-database; and a request-keyed
# synonym map is the thing that made a synonym fix invalidate everything derived
# from it, one repository at a time. One pull, one place to fix.

# In the cache key, so that adding a column is a miss rather than a silently
# short table.
.GERMPLASM_FIELDS <- c("germplasm_db_id", "germplasm_name", "accession_number",
                       "synonyms", "species", "pedigree")

.first_chr <- function(x) {
  if (is.null(x) || length(x) == 0L) return(NA_character_)
  x <- as.character(x[[1]])
  if (is.na(x) || !nzchar(x)) NA_character_ else x
}

# BrAPI v1 returns synonyms as bare strings; v2 as objects with a $synonym
# field. Both shapes turn up on T3, so both are handled.
.synonym_strings <- function(x) {
  if (is.null(x) || length(x) == 0L) return(character(0))
  out <- vapply(x, function(s) {
    if (is.list(s)) .first_chr(s[["synonym"]] %||% s[[1]]) else .first_chr(s)
  }, character(1))
  unique(out[!is.na(out) & nzchar(out)])
}

.germplasm_records_to_tibble <- function(records) {
  tibble::tibble(
    germplasm_db_id  = vapply(records, function(r) .first_chr(r$germplasmDbId), character(1)),
    germplasm_name   = vapply(records, function(r)
      .first_chr(r$germplasmName %||% r$defaultDisplayName), character(1)),
    accession_number = vapply(records, function(r) .first_chr(r$accessionNumber), character(1)),
    synonyms         = lapply(records, function(r) .synonym_strings(r$synonyms)),
    species          = vapply(records, function(r) .first_chr(r$species), character(1)),
    pedigree         = vapply(records, function(r) .first_chr(r$pedigree), character(1))
  ) |>
    dplyr::filter(!is.na(.data$germplasm_name) & nzchar(.data$germplasm_name)) |>
    dplyr::arrange(.data$germplasm_name)
}

# One page at a time, following the pagination metadata. BrAPI.R's own
# `page = "all"` asks for one page past the last (its range is 1:totalPages over
# 0-indexed pages) and gives no progress, so the loop is written out here.
.download_germplasm <- function(brapi_connection, page_size, verbose) {
  page <- 0L
  pages <- list()
  total_pages <- NA_integer_
  repeat {
    resp <- brapi_connection$get("germplasm",
                                 query = list(page = page, pageSize = page_size))
    if (is.na(total_pages)) {
      total_pages <- as.integer(resp$metadata$pagination$totalPages %||% 1L)
      if (is.na(total_pages) || total_pages < 1L) total_pages <- 1L
      if (verbose) {
        message(sprintf("  germplasm: %s record(s) over %d page(s)",
                        resp$metadata$pagination$totalCount %||% "?", total_pages))
      }
    }
    data <- resp$data %||% list()
    pages[[length(pages) + 1L]] <- data
    page <- page + 1L
    if (page >= total_pages || length(data) == 0L) break
    if (verbose && page %% 10L == 0L) {
      message(sprintf("    page %d/%d", page, total_pages))
    }
  }
  unlist(pages, recursive = FALSE) %||% list()
}

#' Every accession in a database, once
#'
#' The whole-database germplasm table, from the shared cache
#' ([T3Cache::t3_cache_dir()]'s `germplasm/` tier) or freshly downloaded. One
#' pull per database serves every caller and every repository: ask for the
#' columns you want rather than downloading again.
#'
#' @param db_name The database, e.g. `"T3/Oat"`. Any spelling
#'   [T3Cache::t3_db_name()] knows is accepted.
#' @param brapi_connection A BrAPI connection to that database, with a `$get()`
#'   method. May be `NULL` when a fresh enough copy is cached -- which is the
#'   point: reading the table needs no credentials, and no network.
#' @param refresh Re-download even if a cached copy is current.
#' @param max_age_days Re-download a cached copy older than this. T3 does not
#'   populate BrAPI's `lastUpdate`, so a TTL plus an explicit `refresh` is the
#'   only honest freshness policy. 30 days by default: accessions are added far
#'   more often than they are renamed.
#' @param cache_root Shared cache root; `NULL` resolves it with
#'   [T3Cache::t3_cache_root()].
#' @param page_size Records per BrAPI request.
#' @param verbose Narrate the download.
#'
#' @return A tibble with one row per accession: `germplasm_db_id`,
#'   `germplasm_name`, `accession_number`, `synonyms` (a list column of
#'   character vectors), `species` and `pedigree`.
#'
#' @importFrom dplyr .data
#' @examples
#' \dontrun{
#' conn <- BrAPI::getBrAPIConnection("T3/Oat")
#' conn$login()
#' germ <- t3_germplasm_table("T3/Oat", conn)
#' }
#' @export
t3_germplasm_table <- function(db_name, brapi_connection = NULL,
                               refresh = FALSE, max_age_days = 30,
                               cache_root = NULL, page_size = 1000L,
                               verbose = FALSE) {
  db_name <- T3Cache::t3_db_name(db_name)
  dir <- T3Cache::t3_cache_dir(db_name, "germplasm", create = TRUE,
                               root = cache_root)
  key <- T3Cache::cache_key(db_name = db_name, scope = "whole_database",
                            fields = .GERMPLASM_FIELDS)
  read <- function(explain = TRUE) {
    T3Cache::keyed_read(dir, "germplasm", key, refresh = refresh,
                        max_age_days = max_age_days, explain = explain,
                        on_hit = if (isTRUE(verbose)) T3Cache::cache_hit_message)
  }
  hit <- read()
  if (!is.null(hit)) return(hit)

  if (is.null(brapi_connection) || !is.function(brapi_connection$get)) {
    stop("No germplasm table cached for ", db_name, " (or it has expired), and ",
         "no BrAPI connection to download one with. Pass `brapi_connection`, ",
         "logged in if the database needs it.", call. = FALSE)
  }

  # The whole-database pull takes minutes. The cache is shared, so another
  # process in another repository may be doing it right now: wait for its answer
  # rather than ask the server the same question again.
  T3Cache::with_cache_lock(
    T3Cache::t3_cache_dir(db_name, "locks", root = cache_root),
    paste0("germplasm_", T3Cache::t3_db_slug(db_name)),
    expr = {
      if (verbose) message("Downloading every germplasm record from ", db_name)
      records <- .download_germplasm(brapi_connection, page_size, verbose)
      if (!length(records)) {
        stop("The germplasm endpoint of ", db_name, " returned no records. ",
             "Nothing was cached.", call. = FALSE)
      }
      tbl <- .germplasm_records_to_tibble(records)
      if (verbose) message(sprintf("  %d accession(s) cached", nrow(tbl)))
      T3Cache::keyed_write(dir, "germplasm", key, tbl)
      tbl
    },
    ready = function() !is.null(read(explain = FALSE)),
    on_ready = function() read(explain = FALSE),
    package = "T3BrapiHelpers")
}

#' Every searchable identifier in a database, one row each
#'
#' The long form of [t3_germplasm_table()]: one row per (accession, identifier),
#' saying which kind of identifier it is. This is what a name-matching or
#' synonym-search routine wants, and what two of the repo-local caches were two
#' separate downloads of -- one of them existed only because the other "does not
#' record what kind of identifier each key is".
#'
#' @inheritParams t3_germplasm_table
#' @param term_types Which identifiers to include.
#' @return A tibble: `germplasm_db_id`, `germplasm_name`, `term`, `term_type`.
#' @examples
#' \dontrun{
#' t3_germplasm_terms("T3/Oat", conn, term_types = c("name", "synonym"))
#' }
#' @export
t3_germplasm_terms <- function(db_name, brapi_connection = NULL,
                               term_types = c("name", "synonym",
                                              "accession_number"),
                               refresh = FALSE, max_age_days = 30,
                               cache_root = NULL, page_size = 1000L,
                               verbose = FALSE) {
  term_types <- match.arg(term_types, several.ok = TRUE)
  germ <- t3_germplasm_table(db_name, brapi_connection, refresh = refresh,
                             max_age_days = max_age_days,
                             cache_root = cache_root, page_size = page_size,
                             verbose = verbose)
  part <- function(term, type) {
    tibble::tibble(germplasm_db_id = germ$germplasm_db_id,
                   germplasm_name = germ$germplasm_name,
                   term = term, term_type = type)
  }
  out <- list()
  if ("name" %in% term_types) {
    out$name <- part(germ$germplasm_name, "name")
  }
  if ("accession_number" %in% term_types) {
    out$accession_number <- part(germ$accession_number, "accession_number")
  }
  if ("synonym" %in% term_types) {
    n <- lengths(germ$synonyms)
    out$synonym <- tibble::tibble(
      germplasm_db_id = rep(germ$germplasm_db_id, n),
      germplasm_name  = rep(germ$germplasm_name, n),
      term            = unlist(germ$synonyms, use.names = FALSE) %||% character(0),
      term_type       = "synonym")
  }
  dplyr::bind_rows(out) |>
    dplyr::filter(!is.na(.data$term) & nzchar(.data$term)) |>
    dplyr::distinct() |>
    dplyr::arrange(.data$germplasm_name, .data$term_type, .data$term)
}

#' Alias-to-primary lookup, from the shared germplasm table
#'
#' The same named vector [build_synonym_lookup()] returns -- every primary name
#' mapped to itself and every synonym to its primary, for
#' [canonicalize_to_primary()] -- but derived from the one whole-database
#' [t3_germplasm_table()] instead of a per-caller download. The alias map is a
#' *function over* the germplasm tier, not a cache of its own: that is what stops
#' one caller's map and another's disagreeing about the same accession.
#'
#' @inheritParams t3_germplasm_table
#' @param germplasm_names Restrict the lookup to these primary names and their
#'   synonyms. `NULL` (the default) uses every accession in the database.
#' @return A named character vector: names are aliases, values are primary
#'   germplasm names.
#' @examples
#' \dontrun{
#' lk <- t3_alias_lookup("T3/Oat", conn, germplasm_names = my_accessions)
#' canonicalize_to_primary(vcf_sample_ids, lk)
#' }
#' @export
t3_alias_lookup <- function(db_name, brapi_connection = NULL,
                            germplasm_names = NULL, refresh = FALSE,
                            max_age_days = 30, cache_root = NULL,
                            page_size = 1000L, verbose = FALSE) {
  germ <- t3_germplasm_table(db_name, brapi_connection, refresh = refresh,
                             max_age_days = max_age_days,
                             cache_root = cache_root, page_size = page_size,
                             verbose = verbose)
  if (!is.null(germplasm_names)) {
    germplasm_names <- unique(as.character(germplasm_names))
    germplasm_names <- germplasm_names[!is.na(germplasm_names) &
                                         nzchar(germplasm_names)]
    germ <- germ[germ$germplasm_name %in% germplasm_names, , drop = FALSE]
    # A requested name the database does not have still maps to itself: the
    # lookup is for relabelling data, and an unknown name is left alone.
    extra <- setdiff(germplasm_names, germ$germplasm_name)
  } else {
    extra <- character(0)
  }
  n <- lengths(germ$synonyms)
  # Primaries first so they win any collision with a synonym of the same string.
  alias   <- c(germ$germplasm_name, extra, unlist(germ$synonyms, use.names = FALSE))
  primary <- c(germ$germplasm_name, extra, rep(germ$germplasm_name, n))
  keep <- !duplicated(alias)
  dup <- unique(alias[duplicated(alias)])
  collisions <- dup[vapply(dup, function(a)
    length(unique(primary[alias == a])) > 1L, logical(1))]
  if (length(collisions) > 0) {
    warning(length(collisions),
            " alias string(s) map to multiple primaries; keeping first: ",
            paste(utils::head(collisions, 10L), collapse = ", "))
  }
  lookup <- primary[keep]
  names(lookup) <- alias[keep]
  lookup
}
