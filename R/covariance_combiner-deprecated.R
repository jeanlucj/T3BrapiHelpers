#' @title EM Covariance Combiner (deprecated)
#' @description

#' **Deprecated.** The Wishart-EM covariance combiner now lives in the
#' `T3GenoTools` package, alongside the rest of the genotype and
#' relationship-matrix code (see that package's `SCOPE.md`). This function
#' forwards to `T3GenoTools::covariance_combiner()` with the settings that
#' reproduce the old implementation exactly -- no E-step regularization
#' (`eps = 0`, `loglik_eps = 0`) -- so existing results do not change. It will be
#' removed in a future release.
#'
#' New code should call `T3GenoTools::combine_covariances()`, which takes a
#' *named* list of matrices and returns a named matrix, with no phantom
#' variable to drop, and regularizes the E-step so a rank-deficient partial does
#' not fail with "system is computationally singular".
#'
#' @param partial_covs List of partial covariance matrices
#' @param var_indices List of zero-based variable indices for each partial
#'   covariance matrix
#' @param degrees_freedom Optional numeric vector of degrees of freedom for each
#'   matrix (default: 100 for each)
#' @param max_iter Maximum iterations for the EM algorithm (default: 100)
#' @param tol Convergence tolerance for the EM algorithm (default: 1e-6)
#' @param track_loglik Whether to track log-likelihood values during iterations
#'   (default: TRUE)
#' @param calc_sampling_cov Whether to calculate the sampling covariance of the
#'   resulting combined covariance matrix (default: FALSE)
#'
#' @return List containing:
#'   - psi: The combined covariance matrix
#'   - sampling_cov: Sampling covariance matrix for the combined covariance matrix
#'   - loglik_path: Vector of log-likelihood values at each iteration (if track_loglik=TRUE)
#'
#' @examples
#' \dontrun{
#' cov1 <- matrix(c(1.0, 0.5, 0.5, 2.0), nrow = 2)
#' cov2 <- matrix(c(1.5, 0.3, 0.3, 1.8), nrow = 2)
#' covariance_combiner(list(cov1, cov2), list(c(0, 1), c(1, 2)))
#' }
#'
#' @export
covariance_combiner <- function(partial_covs, var_indices,
                                degrees_freedom = NULL, max_iter = 100, tol = 1e-6,
                                track_loglik = TRUE, calc_sampling_cov = FALSE) {
  .Deprecated(msg = paste(
    "T3BrapiHelpers::covariance_combiner() is deprecated; use",
    "T3GenoTools::combine_covariances() (named matrices in, named matrix out)",
    "or T3GenoTools::covariance_combiner()."))
  # T3GenoTools is in Suggests, not Imports: it Imports this package, so the
  # reverse edge would make neither installable.
  if (!requireNamespace("T3GenoTools", quietly = TRUE)) {
    stop("covariance_combiner() now forwards to the T3GenoTools package. Install it:\n",
         "  remotes::install_github(\"jeanlucj/T3GenoTools\")", call. = FALSE)
  }
  fun <- getExportedValue("T3GenoTools", "covariance_combiner")
  res <- fun(partial_covs, var_indices, degrees_freedom = degrees_freedom,
             max_iter = max_iter, tol = tol, track_loglik = track_loglik,
             calc_sampling_cov = calc_sampling_cov,
             eps = 0, loglik_eps = 0)           # the old numerics, exactly
  res[c("psi", "sampling_cov", "loglik_path")]
}
