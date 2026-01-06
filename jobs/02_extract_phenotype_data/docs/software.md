# Software & Documentation

## Runtime Environment

**Platform**: DNAnexus Research Analysis Platform (UK Biobank RAP)
**Base OS**: Ubuntu 20.04 LTS (provided by DNAnexus)
**Package Management**: apt (Ubuntu repositories)

**Rationale**: We trust the DNAnexus-managed Ubuntu 20.04 LTS environment and standard R packages from Ubuntu repositories. These are stable, well-tested, and appropriate for data extraction tasks. The custom analysis container (parkukb-analysis) is reserved for genomic analysis jobs (03-12) that require specialized tools.

## Dependencies

### R Packages (from Ubuntu 20.04 repos via execDepends in dxapp.json)
- r-base - R statistical environment
- r-cran-data.table - High-performance data manipulation
- r-cran-dplyr - Data wrangling
- r-cran-tidyr - Data reshaping
- r-cran-readr - Fast CSV reading
- r-cran-lubridate - Date/time handling
- r-cran-stringr - String manipulation
- r-cran-optparse - Command-line argument parsing
- r-cran-jsonlite - JSON output generation
- jq - JSON processing utility

### DNAnexus Tools (pre-installed on platform)
- dx toolkit - File management and job orchestration
- dx-jobutil - Job output management
- table-exporter app - UK Biobank data extraction

## References

- UK Biobank Data Showcase – https://biobank.ndph.ox.ac.uk/showcase/
- DNAnexus dxpy SDK – https://documentation.dnanexus.com/developer/api/running-analyses#executing-scripts-with-dxpy
- data.table Reference – https://rdatatable.gitlab.io/data.table/
