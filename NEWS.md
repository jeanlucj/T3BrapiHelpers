# T3BrapiHelpers 0.9.5

## New

- **One whole-database germplasm table, shared by every repository.**
  `t3_germplasm_table()` pulls every accession of a database once -- DbId, name,
  accession number, synonyms, species, pedigree -- and keeps it in the
  `germplasm/` tier of the shared cache
  ([T3Cache](https://github.com/jeanlucj/T3Cache), now an import). The same pull
  previously existed in seven forms across the sibling repositories, two of them
  full downloads of the same database differing by one column. Reading a cached
  table needs no connection and no credentials.
- `t3_germplasm_terms()` is its long form: one row per (accession, identifier),
  saying which kind of identifier each is.
- `t3_alias_lookup()` builds the alias-to-primary vector for
  `canonicalize_to_primary()` *from* that table rather than from a per-caller
  download, so it is a function over the germplasm tier and not a cache of its
  own. `T3GenoTools::build_alias_lookup()` now reads it, and the shared cache's
  request-keyed `synonyms/` tier is gone -- a request-keyed synonym map is why
  fixing the lookup once fixed nothing already cached.
- The package now has a test suite (`devtools::test()`), offline, with a fake
  paging BrAPI connection and a throwaway cache root.

## Scope

- This package is no longer stateless: it owns the `germplasm/` tier. It still
  owns no cache *machinery* -- that is T3Cache's. See `../T3GenoTools/SCOPE.md`.

# T3BrapiHelpers 0.9.3

## Deprecated

- `covariance_combiner()` has moved to the new
  [T3GenoTools](https://github.com/jeanlucj/T3GenoTools) package, with the rest of
  the genotype and relationship-matrix code. The function here still works: it
  forwards to `T3GenoTools::covariance_combiner()` with no E-step regularization,
  which reproduces this package's previous results exactly, and emits a
  deprecation warning. New code should use `T3GenoTools::combine_covariances()`.
  `T3GenoTools` is a *suggested* dependency (it depends on this package, so the
  reverse would be a cycle); the shim tells you how to install it if it is missing.
- The unexported internals `covcomb_initialize_psi()`,
  `covcomb_compute_conditional_expectation()`, `covcomb_compute_log_likelihood()`,
  `covcomb_compute_sampling_covariance()` and `matrix_to_vector_idx()` are removed.
- `Matrix` is no longer imported.
- The unexported, unfinished `save_archived_vcf()` is removed. It referred to an
  undefined global `wheat_conn` and used `stringr` without declaring it. Downloading
  archived VCFs is `T3GenoTools::download_protocol_vcfs()`.

## Not caused by this release

Several sibling repositories still call the pre-1.0 camelCase names
(`getAllTrialMetaData()`, `getGermplasmFromTrialVec()`, ...) and were already
broken before this release: `BrAPI_pedigree_relmat`, `DSFAS_Recommending`,
`MegaLMMonBenkeData`, `T3_predictathon_find_training_trials`.

# T3BrapiHelpers 1.0.0

## BREAKING CHANGES

This is a major release with comprehensive breaking changes to align the entire package with snake_case naming conventions.

### Function Names (All Renamed)
All exported functions now use snake_case:

**Trial/Study Functions:**
- `getAllTrialMetaData()` → `get_all_trial_meta_data()`
- `getTrialMetaDataFromTrialVec()` → `get_trial_meta_data_from_trial_vec()`
- `getTraitsFromSingleTrial()` → `get_traits_from_single_trial()`
- `getTraitsFromTrialVec()` → `get_traits_from_trial_vec()`
- `getLatLongElevFromLocationVec()` → `get_lat_long_elev_from_location_vec()`

**Germplasm Functions:**
- `getGermplasmFromSingleTrial()` → `get_germplasm_from_single_trial()`
- `getGermplasmFromTrialVec()` → `get_germplasm_from_trial_vec()`
- `getGenoProtocolFromSingleGerm()` → `get_geno_protocol_from_single_germ()`
- `getGenoProtocolFromGermVec()` → `get_geno_protocol_from_germ_vec()`
- `getTrialFromSingleGermplasm()` → `get_trial_from_single_germplasm()`
- `getTrialFromGermplasmVec()` → `get_trial_from_germplasm_vec()`

**Compound Functions (already snake_case, no change):**
- `find_other_studies_evaluating_same_germplasm()` ✓
- `make_predictathon_file_structure()` ✓
- `covariance_combiner()` ✓

### Parameter Names
- All function parameters now use snake_case
- `brapiConnection` → `brapi_connection` (affects all functions)

### Migration Guide

**Before (v0.1.33):**
```r
library(T3BrapiHelpers)
conn <- BrAPI::createBrAPIConnection("wheat.triticeaetoolbox.org", is_breedbase = TRUE)
trials <- T3BrapiHelpers::getAllTrialMetaData(conn, "Wheat")
germ <- T3BrapiHelpers::getGermplasmFromSingleTrial("8128", conn)
```

**After (v1.0.0):**
```r
library(T3BrapiHelpers)
conn <- BrAPI::createBrAPIConnection("wheat.triticeaetoolbox.org", is_breedbase = TRUE)
trials <- T3BrapiHelpers::get_all_trial_meta_data(conn, "Wheat")
germ <- T3BrapiHelpers::get_germplasm_from_single_trial("8128", conn)
```

### Internal Changes
- All internal helper functions renamed to snake_case
- All internal variables renamed to snake_case
- Documentation updated throughout
- Added `.lintr` configuration to enforce snake_case going forward

### What Didn't Change
- Function arguments (except names)
- Return values and data structures
- BrAPI API field extraction (still uses camelCase from JSON responses)
- Output data frame columns (already snake_case via `janitor::clean_names()`)

## New Features
- Added `LINTING.md` guide for code style enforcement
- Added `.lintr` configuration file
- Added `lint_check.R` helper script

---

# T3BrapiHelpers 0.1.33 and earlier

Previous versions used camelCase naming conventions. See git history for details.
