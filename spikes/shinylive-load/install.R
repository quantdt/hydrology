# Installs the R packages that the build needs. Runs in GitHub Actions on
# Ubuntu. The Posit Public Package Manager gives Linux binaries, so the
# runner does not compile the packages.
codename <- system2("lsb_release", "-cs", stdout = TRUE)
options(
  repos = c(CRAN = sprintf("https://packagemanager.posit.co/cran/__linux__/%s/latest", codename)),
  HTTPUserAgent = sprintf(
    "R/%s R (%s)", getRversion(),
    paste(getRversion(), R.version$platform, R.version$arch, R.version$os)
  )
)
install.packages("shinylive")
stopifnot(requireNamespace("shinylive", quietly = TRUE))
