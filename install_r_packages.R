# Installs the R packages used by projectAnalysis.R.
# Run once from the project root: Rscript install_r_packages.R

packages <- c(
  "tidyverse",
  "gridExtra",
  "stargazer",
  "car",
  "regclass",
  "MASS",
  "corrplot",
  "glmnet",
  "betareg",
  "randomForest",
  "caret",
  "rpart",
  "rpart.plot"
)

missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing) > 0) {
  install.packages(missing, repos = "https://cloud.r-project.org")
}
