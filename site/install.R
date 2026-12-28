# Installs the R packages that the site build needs. Runs in GitHub Actions
# on Ubuntu. The Posit Public Package Manager gives Linux binaries, so the
# runner does not compile the packages. On Linux, shinylive::export needs the
# packages of the explorer installed, to find their dependencies.
codename <- system2("lsb_release", "-cs", stdout = TRUE)
options(
  repos = c(CRAN = sprintf("https://packagemanager.posit.co/cran/__linux__/%s/latest", codename)),
  HTTPUserAgent = sprintf(
    "R/%s R (%s)", getRversion(),
    paste(getRversion(), R.version$platform, R.version$arch, R.version$os)
  )
)
pkgs <- c("shinylive", "shiny", "bslib", "htmltools", "jsonlite")
install.packages(pkgs)
for (p in pkgs) stopifnot(requireNamespace(p, quietly = TRUE))
