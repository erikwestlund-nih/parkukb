#!/usr/bin/env Rscript

# UKBB PD Phenotype Processing Script (v2)
# Framework-integrated phenotype extraction for Parkinson's Disease GERS pipeline
#
# This script processes raw UK Biobank participant data into:
# 1. Comprehensive phenotype file with all outcomes and covariates
# 2. PLINK-formatted files for PRS calculations
# 3. Covariates file for adjusted analyses
# 4. Summary statistics and QC metrics
#
# Author: Erik Westlund
# Date: 2025-10-26
# Version: 2.1.0 - Separate ADO, all-cause, and self-report outcomes

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(lubridate)
  library(stringr)
  library(optparse)
  library(jsonlite)
})

# ============================================
# Command line arguments
# ============================================

option_list <- list(
  make_option(c("-i", "--input"), type="character", default="participant_data.csv",
              help="Input participant data CSV file", metavar="FILE"),
  make_option(c("-o", "--output-prefix"), type="character", default="pd_phenotypes",
              help="Output file prefix [default=%default]", metavar="PREFIX"),
  make_option(c("-b", "--include-biomarkers"), type="logical", default=TRUE,
              help="Include biomarker covariates [default=%default]"),
  make_option(c("-d", "--output-dir"), type="character", default="outputs",
              help="Output directory [default=%default]", metavar="DIR"),
  make_option("--dataset-id", type="character", default=NA,
              help="UK Biobank dataset ID for provenance tracking", metavar="ID")
)

opt_parser <- OptionParser(option_list=option_list)
opt <- parse_args(opt_parser)

# ============================================
# Helper functions
# ============================================

# Apply descriptive names to participant data columns
name_participant_columns <- function(dt, id_column = NULL) {
  # Create rename mapping based on UK Biobank field IDs
  rename_map <- c(
    # Find and rename participant ID column (could be various names)
    "p31" = "sex",
    "p34" = "year_of_birth",
    "p52" = "month_of_birth",
    "p53_i0" = "first_assessment_date",
    "p200" = "ethnic_background",
    "p190" = "townsend_deprivation_index",
    "p191" = "date_lost_to_followup",
    "p21003_i0" = "age_at_recruitment",
    "p21022" = "age_first_assessment_date",
    "p42030" = "all_cause_parkinsons_report_date",
    "p42031" = "all_cause_parkinsons_report_source",
    "p42032" = "parkinsons_report_date",
    "p42033" = "parkinsons_report_source",
    # Health measures
    "p129_i0" = "systolic_bp",
    "p845_i0" = "age_completed_education",
    "p1220_i0" = "sleep_duration",
    "p1498_i0" = "coffee_intake",
    "p1558_i0" = "alcohol_intake_frequency",
    "p1647_i0" = "worked_with_pesticides",
    "p1677_i0" = "handedness",
    "p1687_i0" = "daytime_dozing",
    "p1707_i0" = "father_illnesses",
    "p1787_i0" = "mother_illnesses",
    "p2385_i0" = "sibling_illnesses",
    "p2714_i0" = "age_started_smoking",
    "p20107_i0" = "self_reported_illnesses",
    "p20110_i0" = "self_reported_operations",
    "p20111_i0" = "self_reported_medications",
    "p20116_i0" = "smoking_status",
    "p131022" = "self_reported_pd_date",
    "p131023" = "self_reported_pd_interpolated_year",
    "p21000_i0" = "ethnic_background_detailed",
    "p21001_i0" = "bmi",
    "p22614_a0" = "lost_to_followup_reason",
    # Biomarkers
    "p30690_i0" = "cholesterol",
    "p30750_i0" = "hba1c",
    "p30760_i0" = "hdl_cholesterol",
    "p30780_i0" = "ldl_direct",
    "p30790_i0" = "ldl_calculated",
    "p30830_i0" = "shbg",
    "p30850_i0" = "testosterone",
    "p30870_i0" = "triglycerides",
    "p30880_i0" = "urate",
    "p30890_i0" = "vitamin_d"
  )

  # Identify participant ID column (passed from caller or use first column)
  id_col_original <- if (!is.null(id_column)) id_column else names(dt)[1]

  # Apply renaming to all other columns (but NOT the ID column)
  for (old_name in names(rename_map)) {
    if (old_name %in% names(dt) && old_name != id_col_original) {
      setnames(dt, old_name, rename_map[old_name])
    }
  }

  # Rename participant ID column to "eid" AFTER all other renames
  if (id_col_original %in% names(dt) && id_col_original != "eid") {
    setnames(dt, id_col_original, "eid")
  }

  return(dt)
}

# ============================================
# Main processing
# ============================================

cat("================================================================\n")
cat("UKBB Parkinson's Disease Phenotype Processing (v2)\n")
cat("================================================================\n\n")

cat("Configuration:\n")
cat(sprintf("  Input: %s\n", opt$input))
cat(sprintf("  Output prefix: %s\n", opt$`output-prefix`))
cat(sprintf("  Include biomarkers: %s\n", opt$`include-biomarkers`))
cat(sprintf("  Output directory: %s\n\n", opt$`output-dir`))

# Create output directory
dir.create(opt$`output-dir`, showWarnings = FALSE, recursive = TRUE)

# ============================================
# Load and prepare data
# ============================================

cat("Loading participant data...\n")

# Read participant data
# Note: We let fread read all columns since table-exporter outputs column names we need to discover
participant_data <- fread(opt$input, data.table = TRUE)
cat(sprintf("  Loaded %d participants\n", nrow(participant_data)))
cat(sprintf("  Columns: %d\n\n", ncol(participant_data)))

# Keep only the columns we actually need to reduce memory usage
required_fields <- c(
  "p31", "p34", "p52", "p53_i0", "p200", "p190", "p191",
  "p21003_i0", "p21022", "p42030", "p42031", "p42032", "p42033",
  "p129_i0", "p845_i0", "p1220_i0", "p1498_i0", "p1558_i0", "p1647_i0",
  "p1677_i0", "p1687_i0", "p1707_i0", "p1787_i0", "p2385_i0", "p2714_i0",
  "p20107_i0", "p20110_i0", "p20111_i0", "p20116_i0", "p21000_i0", "p21001_i0",
  "p22614_a0", "p30690_i0", "p30750_i0", "p30760_i0", "p30780_i0", "p30790_i0",
  "p30830_i0", "p30850_i0", "p30870_i0", "p30880_i0", "p30890_i0",
  "p131022", "p131023"  # Self-reported PD fields (critical for case detection)
)

# Table-exporter includes participant_id column automatically
# Look for it by name (could be "participant_id", "eid", etc.)
id_col_candidates <- c("participant_id", "eid", "participant.id", "id")
id_col <- NULL
for (candidate in id_col_candidates) {
  if (candidate %in% names(participant_data)) {
    id_col <- candidate
    break
  }
}

if (is.null(id_col)) {
  stop("ERROR: Could not find participant ID column. Expected one of: ", paste(id_col_candidates, collapse=", "))
}

cat(sprintf("  Participant ID column: %s\n", id_col))

# Keep ID column plus required fields that exist
cols_to_keep <- c(id_col, intersect(required_fields, names(participant_data)))
participant_data <- participant_data[, ..cols_to_keep]
cat(sprintf("  Reduced to %d columns\n\n", ncol(participant_data)))

# Apply descriptive column names
cat("Applying descriptive column names...\n")
participant_data <- name_participant_columns(participant_data, id_column = id_col)

# Convert sex to numeric (Male=1, Female=0)
# UK Biobank encodes sex as character labels
# Use ifelse() instead of fcase() for compatibility with older data.table versions
if ("sex" %in% names(participant_data)) {
  participant_data[, sex := ifelse(sex == "Male", 1L,
                                   ifelse(sex == "Female", 0L, NA_integer_))]
}

# Convert date columns
cat("Processing date columns...\n")
date_cols <- c("first_assessment_date", "date_lost_to_followup",
               "parkinsons_report_date", "all_cause_parkinsons_report_date",
               "self_reported_pd_date")

for (col in date_cols) {
  if (col %in% names(participant_data)) {
    # Handle empty strings and convert dates robustly using lubridate
    # Extract column, convert, then assign back
    date_values <- participant_data[[col]]
    date_values[date_values == "" | is.na(date_values)] <- NA_character_
    # Use lubridate::ymd which handles various formats and returns NA for unparseable
    parsed_dates <- suppressWarnings(lubridate::ymd(date_values))
    participant_data[, (col) := parsed_dates]
  }
}

# ============================================
# Process PD outcomes
# ============================================

cat("\nProcessing PD outcomes...\n")

# Count PD cases by definition (all separate for transparency)

# ADO (algorithmically-defined outcome) - primary definition
n_pd_ado_total <- participant_data[!is.na(parkinsons_report_date), .N]
n_pd_ado_prevalent <- participant_data[
  !is.na(parkinsons_report_date) &
  parkinsons_report_date < first_assessment_date, .N
]
n_pd_ado_incident <- participant_data[
  !is.na(parkinsons_report_date) &
  parkinsons_report_date >= first_assessment_date, .N
]

# All-cause definition (broader)
n_pd_all_cause_total <- participant_data[!is.na(all_cause_parkinsons_report_date), .N]
n_pd_all_cause_prevalent <- participant_data[
  !is.na(all_cause_parkinsons_report_date) &
  all_cause_parkinsons_report_date < first_assessment_date, .N
]
n_pd_all_cause_incident <- participant_data[
  !is.na(all_cause_parkinsons_report_date) &
  all_cause_parkinsons_report_date >= first_assessment_date, .N
]

# Self-reported definition
n_pd_self_report_total <- participant_data[!is.na(self_reported_pd_date), .N]
n_pd_self_report_prevalent <- participant_data[
  !is.na(self_reported_pd_date) &
  self_reported_pd_date < first_assessment_date, .N
]
n_pd_self_report_incident <- participant_data[
  !is.na(self_reported_pd_date) &
  self_reported_pd_date >= first_assessment_date, .N
]

# Combined definition (ADO OR self-report) - for sensitivity analysis
n_pd_combined_total <- participant_data[
  !is.na(parkinsons_report_date) | !is.na(self_reported_pd_date), .N
]
n_pd_combined_prevalent <- participant_data[
  (!is.na(parkinsons_report_date) & parkinsons_report_date < first_assessment_date) |
  (!is.na(self_reported_pd_date) & self_reported_pd_date < first_assessment_date), .N
]
n_pd_combined_incident <- participant_data[
  (!is.na(parkinsons_report_date) & parkinsons_report_date >= first_assessment_date) |
  (!is.na(self_reported_pd_date) & self_reported_pd_date >= first_assessment_date), .N
]

cat("PD Case Counts by Definition:\n")
cat("------------------------------\n")
cat(sprintf("  ADO (algorithmically-defined):\n"))
cat(sprintf("    Total: %d\n", n_pd_ado_total))
cat(sprintf("    Prevalent: %d\n", n_pd_ado_prevalent))
cat(sprintf("    Incident: %d\n\n", n_pd_ado_incident))

cat(sprintf("  All-Cause:\n"))
cat(sprintf("    Total: %d\n", n_pd_all_cause_total))
cat(sprintf("    Prevalent: %d\n", n_pd_all_cause_prevalent))
cat(sprintf("    Incident: %d\n\n", n_pd_all_cause_incident))

cat(sprintf("  Self-Reported:\n"))
cat(sprintf("    Total: %d\n", n_pd_self_report_total))
cat(sprintf("    Prevalent: %d\n", n_pd_self_report_prevalent))
cat(sprintf("    Incident: %d\n\n", n_pd_self_report_incident))

cat(sprintf("  Combined (ADO OR Self-Report):\n"))
cat(sprintf("    Total: %d\n", n_pd_combined_total))
cat(sprintf("    Prevalent: %d\n", n_pd_combined_prevalent))
cat(sprintf("    Incident: %d\n\n", n_pd_combined_incident))

# ============================================
# Create comprehensive phenotype dataset
# ============================================

cat("Creating comprehensive phenotype dataset...\n")

# Define PD status variables (all separate for maximum flexibility)
participant_data[, `:=`(
  # ADO (algorithmically-defined) outcomes - PRIMARY DEFINITION
  pd_ado_status = as.integer(!is.na(parkinsons_report_date)),
  pd_ado_prevalent = as.integer(
    !is.na(parkinsons_report_date) &
    parkinsons_report_date < first_assessment_date
  ),
  pd_ado_incident = as.integer(
    !is.na(parkinsons_report_date) &
    parkinsons_report_date >= first_assessment_date
  ),

  # All-cause outcomes
  pd_all_cause_status = as.integer(!is.na(all_cause_parkinsons_report_date)),
  pd_all_cause_prevalent = as.integer(
    !is.na(all_cause_parkinsons_report_date) &
    all_cause_parkinsons_report_date < first_assessment_date
  ),
  pd_all_cause_incident = as.integer(
    !is.na(all_cause_parkinsons_report_date) &
    all_cause_parkinsons_report_date >= first_assessment_date
  ),

  # Self-reported outcomes
  pd_self_report_status = as.integer(!is.na(self_reported_pd_date)),
  pd_self_report_prevalent = as.integer(
    !is.na(self_reported_pd_date) &
    self_reported_pd_date < first_assessment_date
  ),
  pd_self_report_incident = as.integer(
    !is.na(self_reported_pd_date) &
    self_reported_pd_date >= first_assessment_date
  ),

  # Combined outcomes (ADO OR self-report) - for sensitivity analysis
  pd_combined_status = as.integer(
    !is.na(parkinsons_report_date) | !is.na(self_reported_pd_date)
  ),
  pd_combined_prevalent = as.integer(
    (!is.na(parkinsons_report_date) & parkinsons_report_date < first_assessment_date) |
    (!is.na(self_reported_pd_date) & self_reported_pd_date < first_assessment_date)
  ),
  pd_combined_incident = as.integer(
    (!is.na(parkinsons_report_date) & parkinsons_report_date >= first_assessment_date) |
    (!is.na(self_reported_pd_date) & self_reported_pd_date >= first_assessment_date)
  ),

  # Age at PD diagnosis (use ADO date if available, else self-report)
  age_at_pd_diagnosis_ado = ifelse(
    !is.na(parkinsons_report_date) & !is.na(year_of_birth),
    year(parkinsons_report_date) - year_of_birth,
    NA_real_
  ),
  age_at_pd_diagnosis_self_report = ifelse(
    !is.na(self_reported_pd_date) & !is.na(year_of_birth),
    year(self_reported_pd_date) - year_of_birth,
    NA_real_
  ),
  age_at_pd_diagnosis_combined = ifelse(
    (!is.na(parkinsons_report_date) | !is.na(self_reported_pd_date)) & !is.na(year_of_birth),
    year(pmin(parkinsons_report_date, self_reported_pd_date, na.rm = TRUE)) - year_of_birth,
    NA_real_
  )
)]

# Select comprehensive phenotype columns
comprehensive_cols <- c(
  # Identifiers
  "eid",

  # PD outcomes - ADO (primary)
  "pd_ado_status", "pd_ado_prevalent", "pd_ado_incident",
  "parkinsons_report_date", "parkinsons_report_source",

  # PD outcomes - All-cause
  "pd_all_cause_status", "pd_all_cause_prevalent", "pd_all_cause_incident",
  "all_cause_parkinsons_report_date", "all_cause_parkinsons_report_source",

  # PD outcomes - Self-reported
  "pd_self_report_status", "pd_self_report_prevalent", "pd_self_report_incident",
  "self_reported_pd_date",

  # PD outcomes - Combined (for sensitivity)
  "pd_combined_status", "pd_combined_prevalent", "pd_combined_incident",

  # Age at diagnosis
  "age_at_pd_diagnosis_ado", "age_at_pd_diagnosis_self_report", "age_at_pd_diagnosis_combined",

  # Demographics
  "sex", "year_of_birth", "month_of_birth",
  "age_at_recruitment", "age_first_assessment_date",
  "ethnic_background", "ethnic_background_detailed",

  # Key dates
  "first_assessment_date", "date_lost_to_followup", "lost_to_followup_reason",

  # Lifestyle factors
  "bmi", "smoking_status", "alcohol_intake_frequency",
  "coffee_intake", "sleep_duration",

  # Environmental/occupational
  "worked_with_pesticides", "handedness", "daytime_dozing",

  # Socioeconomic
  "townsend_deprivation_index", "age_completed_education",

  # Family history
  "father_illnesses", "mother_illnesses", "sibling_illnesses"
)

# Add biomarker columns if requested
if (opt$`include-biomarkers`) {
  biomarker_cols <- c(
    "cholesterol", "hba1c", "hdl_cholesterol", "ldl_direct",
    "triglycerides", "urate", "vitamin_d", "testosterone", "shbg",
    "systolic_bp"
  )
  comprehensive_cols <- c(comprehensive_cols, biomarker_cols)
}

# Filter to existing columns
comprehensive_cols <- comprehensive_cols[comprehensive_cols %in% names(participant_data)]

comprehensive_phenotypes <- participant_data[, ..comprehensive_cols]

cat(sprintf("  Created dataset with %d columns\n\n", ncol(comprehensive_phenotypes)))

# ============================================
# Generate summary statistics
# ============================================

cat("Generating summary statistics...\n")

n_total <- nrow(comprehensive_phenotypes)
n_controls_all_cause <- comprehensive_phenotypes[pd_all_cause_status == 0, .N]
n_controls_ado <- comprehensive_phenotypes[pd_ado_status == 0, .N]
mean_age <- comprehensive_phenotypes[, mean(age_at_recruitment, na.rm = TRUE)]
mean_age_diagnosis <- comprehensive_phenotypes[
  !is.na(age_at_pd_diagnosis_ado), mean(age_at_pd_diagnosis_ado)
]

# Sex distribution (0 = female, 1 = male in UKBB encoding)
n_male <- comprehensive_phenotypes[sex == 1, .N]
n_female <- comprehensive_phenotypes[sex == 0, .N]

# PD cases by sex (using ADO primary definition for data profile)
n_pd_male <- comprehensive_phenotypes[pd_ado_status == 1 & sex == 1, .N]
n_pd_female <- comprehensive_phenotypes[pd_ado_status == 1 & sex == 0, .N]

# Helper for sex-stratified counts
count_cases_by_sex <- function(dt, column) {
  list(
    male = dt[get(column) == 1 & sex == 1, .N],
    female = dt[get(column) == 1 & sex == 0, .N]
  )
}

# Eligibility for incident analysis (exclude prevalent ADO cases at baseline)
eligible_incident_population <- n_total - n_pd_ado_prevalent
ado_incident_controls <- eligible_incident_population - n_pd_ado_incident

definition_columns <- list(
  ado = list(status = "pd_ado_status",
             prevalent = "pd_ado_prevalent",
             incident = "pd_ado_incident"),
  all_cause = list(status = "pd_all_cause_status",
                   prevalent = "pd_all_cause_prevalent",
                   incident = "pd_all_cause_incident"),
  self_report = list(status = "pd_self_report_status",
                     prevalent = "pd_self_report_prevalent",
                     incident = "pd_self_report_incident"),
  combined = list(status = "pd_combined_status",
                  prevalent = "pd_combined_prevalent",
                  incident = "pd_combined_incident")
)

sex_map <- list(male = 1, female = 0)

summary_metrics <- list(
  Total_participants = n_total,
  Eligible_incident_population_ado = eligible_incident_population,
  PD_cases_incident_ado = n_pd_ado_incident,
  Controls_incident_ado = ado_incident_controls,
  PD_cases_prevalent_ado = n_pd_ado_prevalent,
  Percent_incident_ado_of_eligible = round(100 * n_pd_ado_incident / eligible_incident_population, 2),
  Percent_prevalent_ado_of_total = round(100 * n_pd_ado_prevalent / n_total, 2),
  Males = n_male,
  Females = n_female,
  Mean_age_at_recruitment = round(mean_age, 1),
  Mean_age_at_diagnosis_ado = round(mean_age_diagnosis, 1),
  Controls_all_cause = n_controls_all_cause,
  Controls_ado = n_controls_ado,
  Processing_date = as.character(Sys.Date()),
  Processing_version = "2.0.0",
  Dataset_ID = if (!is.na(opt$`dataset-id`)) opt$`dataset-id` else NA_character_
)

for (definition in names(definition_columns)) {
  cols <- definition_columns[[definition]]

  total_cases <- comprehensive_phenotypes[get(cols$status) == 1, .N]
  prevalent_cases <- comprehensive_phenotypes[get(cols$prevalent) == 1, .N]
  incident_cases <- comprehensive_phenotypes[get(cols$incident) == 1, .N]
  controls_cases <- comprehensive_phenotypes[get(cols$status) == 0, .N]

  summary_metrics[[sprintf("PD_cases_total_%s", definition)]] <- total_cases
  summary_metrics[[sprintf("PD_cases_prevalent_%s", definition)]] <- prevalent_cases
  summary_metrics[[sprintf("PD_cases_incident_%s", definition)]] <- incident_cases
  summary_metrics[[sprintf("Controls_%s", definition)]] <- controls_cases

  total_by_sex <- count_cases_by_sex(comprehensive_phenotypes, cols$status)
  prevalent_by_sex <- count_cases_by_sex(comprehensive_phenotypes, cols$prevalent)
  incident_by_sex <- count_cases_by_sex(comprehensive_phenotypes, cols$incident)

  for (sex_label in names(sex_map)) {
    summary_metrics[[sprintf("PD_cases_total_%s_%s", definition, sex_label)]] <-
      total_by_sex[[sex_label]]
    summary_metrics[[sprintf("PD_cases_prevalent_%s_%s", definition, sex_label)]] <-
      prevalent_by_sex[[sex_label]]
    summary_metrics[[sprintf("PD_cases_incident_%s_%s", definition, sex_label)]] <-
      incident_by_sex[[sex_label]]
  }
}

summary_stats <- data.table(
  Metric = names(summary_metrics),
  Value = as.character(unlist(summary_metrics, use.names = FALSE))
)

# Print summary
cat("\nSummary:\n")
print(summary_stats, row.names = FALSE)
cat("\n")

# ============================================
# Generate comprehensive data profile
# ============================================

cat("Generating comprehensive data profile...\n")

# Create detailed summary report
profile_sections <- list()

# Section 1: Dataset Overview
profile_sections$overview <- c(
  "================================================================",
  "UKBB PARKINSON'S DISEASE PHENOTYPE DATA PROFILE",
  "================================================================",
  "",
  sprintf("Generated: %s", Sys.time()),
  sprintf("Processing Version: %s", "2.0.0"),
  sprintf("Input File: %s", opt$input),
  sprintf("Output Prefix: %s", opt$`output-prefix`),
  if (!is.na(opt$`dataset-id`)) sprintf("Source Dataset: %s", opt$`dataset-id`) else NULL,
  "",
  "================================================================",
  "1. DATASET DIMENSIONS",
  "================================================================",
  "",
  sprintf("Total Rows (Participants): %s", format(nrow(comprehensive_phenotypes), big.mark = ",")),
  sprintf("Total Columns (Variables): %s", ncol(comprehensive_phenotypes)),
  sprintf("Memory Size: %.2f MB", object.size(comprehensive_phenotypes) / 1024^2),
  ""
)

# Section 2: Column Inventory
profile_sections$columns <- c(
  "================================================================",
  "2. COLUMN INVENTORY AND DATA TYPES",
  "================================================================",
  ""
)

col_info <- data.table(
  Column_Name = names(comprehensive_phenotypes),
  Data_Type = sapply(comprehensive_phenotypes, function(x) class(x)[1]),
  Non_Missing = sapply(comprehensive_phenotypes, function(x) sum(!is.na(x))),
  Missing = sapply(comprehensive_phenotypes, function(x) sum(is.na(x))),
  Percent_Complete = round(sapply(comprehensive_phenotypes, function(x) 100 * sum(!is.na(x)) / length(x)), 1)
)

for (i in 1:nrow(col_info)) {
  profile_sections$columns <- c(
    profile_sections$columns,
    sprintf("Column %d: %s", i, col_info$Column_Name[i]),
    sprintf("  Type: %s", col_info$Data_Type[i]),
    sprintf("  Non-Missing: %s (%.1f%%)",
            format(col_info$Non_Missing[i], big.mark = ","),
            col_info$Percent_Complete[i]),
    sprintf("  Missing: %s", format(col_info$Missing[i], big.mark = ",")),
    ""
  )
}

# Section 3: Outcome Variables Summary
profile_sections$outcomes <- c(
  "================================================================",
  "3. PARKINSON'S DISEASE OUTCOME VARIABLES",
  "================================================================",
  "",
  "Primary Outcomes (ADO):",
  sprintf("  pd_ado_status: %s cases, %s controls",
          format(sum(comprehensive_phenotypes$pd_ado_status == 1, na.rm = TRUE), big.mark = ","),
          format(sum(comprehensive_phenotypes$pd_ado_status == 0, na.rm = TRUE), big.mark = ",")),
  sprintf("  pd_ado_prevalent: %s cases",
          format(sum(comprehensive_phenotypes$pd_ado_prevalent == 1, na.rm = TRUE), big.mark = ",")),
  sprintf("  pd_ado_incident: %s cases",
          format(sum(comprehensive_phenotypes$pd_ado_incident == 1, na.rm = TRUE), big.mark = ",")),
  "",
  "Alternative Definitions:",
  sprintf("  pd_all_cause_status: %s cases",
          format(sum(comprehensive_phenotypes$pd_all_cause_status == 1, na.rm = TRUE), big.mark = ",")),
  sprintf("  pd_self_report_status: %s cases",
          format(sum(comprehensive_phenotypes$pd_self_report_status == 1, na.rm = TRUE), big.mark = ",")),
  sprintf("  pd_combined_status: %s cases",
          format(sum(comprehensive_phenotypes$pd_combined_status == 1, na.rm = TRUE), big.mark = ",")),
  "",
  "Diagnosis Timing (ADO):",
  sprintf("  Mean age at PD diagnosis: %.1f years (SD: %.1f)",
          mean(comprehensive_phenotypes$age_at_pd_diagnosis_ado, na.rm = TRUE),
          sd(comprehensive_phenotypes$age_at_pd_diagnosis_ado, na.rm = TRUE)),
  sprintf("  Range: %.0f - %.0f years",
          min(comprehensive_phenotypes$age_at_pd_diagnosis_ado, na.rm = TRUE),
          max(comprehensive_phenotypes$age_at_pd_diagnosis_ado, na.rm = TRUE)),
  ""
)

# Section 4: Demographics
profile_sections$demographics <- c(
  "================================================================",
  "4. DEMOGRAPHIC CHARACTERISTICS",
  "================================================================",
  "",
  "Sex Distribution:",
  sprintf("  Male (sex=1): %s (%.1f%%)",
          format(n_male, big.mark = ","),
          100 * n_male / n_total),
  sprintf("  Female (sex=0): %s (%.1f%%)",
          format(n_female, big.mark = ","),
          100 * n_female / n_total),
  sprintf("  Missing: %s",
          format(sum(is.na(comprehensive_phenotypes$sex)), big.mark = ",")),
  "",
  "Age at Recruitment:",
  sprintf("  Mean: %.1f years (SD: %.1f)",
          mean(comprehensive_phenotypes$age_at_recruitment, na.rm = TRUE),
          sd(comprehensive_phenotypes$age_at_recruitment, na.rm = TRUE)),
  sprintf("  Median: %.1f years",
          median(comprehensive_phenotypes$age_at_recruitment, na.rm = TRUE)),
  sprintf("  Range: %.0f - %.0f years",
          min(comprehensive_phenotypes$age_at_recruitment, na.rm = TRUE),
          max(comprehensive_phenotypes$age_at_recruitment, na.rm = TRUE)),
  sprintf("  Missing: %s",
          format(sum(is.na(comprehensive_phenotypes$age_at_recruitment)), big.mark = ",")),
  ""
)

if ("bmi" %in% names(comprehensive_phenotypes)) {
  profile_sections$demographics <- c(
    profile_sections$demographics,
    "Body Mass Index (BMI):",
    sprintf("  Mean: %.1f kg/m^2 (SD: %.1f)",
            mean(comprehensive_phenotypes$bmi, na.rm = TRUE),
            sd(comprehensive_phenotypes$bmi, na.rm = TRUE)),
    sprintf("  Median: %.1f kg/m^2",
            median(comprehensive_phenotypes$bmi, na.rm = TRUE)),
    sprintf("  Range: %.1f - %.1f kg/m^2",
            min(comprehensive_phenotypes$bmi, na.rm = TRUE),
            max(comprehensive_phenotypes$bmi, na.rm = TRUE)),
    sprintf("  Missing: %s (%.1f%%)",
            format(sum(is.na(comprehensive_phenotypes$bmi)), big.mark = ","),
            100 * sum(is.na(comprehensive_phenotypes$bmi)) / n_total),
    ""
  )
}

# Section 5: Stratified Analysis (PD by Demographics)
profile_sections$stratified <- c(
  "================================================================",
  "5. STRATIFIED ANALYSIS: PD BY DEMOGRAPHICS",
  "================================================================",
  "",
  "PD Cases by Sex:",
  sprintf("  Male PD cases: %s (%.1f%% of males)",
          format(n_pd_male, big.mark = ","),
          100 * n_pd_male / n_male),
  sprintf("  Female PD cases: %s (%.1f%% of females)",
          format(n_pd_female, big.mark = ","),
          100 * n_pd_female / n_female),
  sprintf("  Male:Female ratio among cases: %s",
          if (n_pd_female == 0) "NA (no female cases)" else sprintf("%.2f:1", n_pd_male / n_pd_female)),
  ""
)

# Age by case status (using all-cause definition to match summary statistics)
age_controls <- comprehensive_phenotypes[pd_all_cause_status == 0, mean(age_at_recruitment, na.rm = TRUE)]
age_cases <- comprehensive_phenotypes[pd_all_cause_status == 1, mean(age_at_recruitment, na.rm = TRUE)]

profile_sections$stratified <- c(
  profile_sections$stratified,
  "Age at Recruitment by PD Status:",
  sprintf("  Controls: Mean %.1f years (SD: %.1f)",
          age_controls,
          comprehensive_phenotypes[pd_all_cause_status == 0, sd(age_at_recruitment, na.rm = TRUE)]),
  sprintf("  PD Cases: Mean %.1f years (SD: %.1f)",
          age_cases,
          comprehensive_phenotypes[pd_all_cause_status == 1, sd(age_at_recruitment, na.rm = TRUE)]),
  sprintf("  Difference: %.1f years", age_cases - age_controls),
  ""
)

# Section 6: Biomarkers (if included)
if (opt$`include-biomarkers`) {
  biomarker_cols <- c("cholesterol", "hba1c", "hdl_cholesterol", "triglycerides",
                      "urate", "vitamin_d", "systolic_bp")
  available_biomarkers <- biomarker_cols[biomarker_cols %in% names(comprehensive_phenotypes)]

  profile_sections$biomarkers <- c(
    "================================================================",
    "6. BIOMARKER COVARIATES",
    "================================================================",
    ""
  )

  for (biomarker in available_biomarkers) {
    biomarker_data <- comprehensive_phenotypes[[biomarker]]
    # Ensure biomarker data is numeric
    biomarker_data <- as.numeric(biomarker_data)

    profile_sections$biomarkers <- c(
      profile_sections$biomarkers,
      sprintf("%s:", biomarker),
      sprintf("  Mean: %.2f (SD: %.2f)",
              mean(biomarker_data, na.rm = TRUE),
              sd(biomarker_data, na.rm = TRUE)),
      sprintf("  Median: %.2f",
              median(biomarker_data, na.rm = TRUE)),
      sprintf("  Range: %.2f - %.2f",
              min(biomarker_data, na.rm = TRUE),
              max(biomarker_data, na.rm = TRUE)),
      sprintf("  Missing: %s (%.1f%%)",
              format(sum(is.na(biomarker_data)), big.mark = ","),
              100 * sum(is.na(biomarker_data)) / n_total),
      ""
    )
  }
}

# Section 7: Data Quality Flags
profile_sections$quality <- c(
  "================================================================",
  "7. DATA QUALITY ASSESSMENT",
  "================================================================",
  "",
  "Completeness by Variable Category:",
  ""
)

# Check key variable completeness
key_vars <- list(
  "Core Demographics" = c("eid", "sex", "age_at_recruitment"),
  "PD Outcomes (ADO)" = c("pd_ado_status", "pd_ado_incident", "pd_ado_prevalent"),
  "PD Outcomes (Combined)" = c("pd_combined_status", "pd_combined_incident", "pd_combined_prevalent"),
  "Dates" = c("first_assessment_date", "parkinsons_report_date")
)

for (category in names(key_vars)) {
  vars_present <- key_vars[[category]][key_vars[[category]] %in% names(comprehensive_phenotypes)]
  if (length(vars_present) > 0) {
    completeness <- sapply(vars_present, function(v) {
      100 * sum(!is.na(comprehensive_phenotypes[[v]])) / n_total
    })
    avg_completeness <- mean(completeness)

    profile_sections$quality <- c(
      profile_sections$quality,
      sprintf("%s: %.1f%% complete (average)", category, avg_completeness),
      sapply(seq_along(vars_present), function(i) {
        sprintf("  - %s: %.1f%%", vars_present[i], completeness[i])
      }),
      ""
    )
  }
}

# Section 8: Output Files Summary
profile_sections$outputs <- c(
  "================================================================",
  "8. OUTPUT FILES GENERATED",
  "================================================================",
  "",
  sprintf("1. %s.csv", opt$`output-prefix`),
  "   Comprehensive phenotype dataset with all variables",
  sprintf("   Rows: %s | Columns: %s",
          format(nrow(comprehensive_phenotypes), big.mark = ","),
          ncol(comprehensive_phenotypes)),
  "",
  sprintf("2. %s_ado_plink.txt", opt$`output-prefix`),
  "   PLINK format: FID, IID, PD (ADO prevalent cases - PRIMARY)",
  sprintf("   Cases: %s | Controls: %s",
          format(sum(comprehensive_phenotypes$pd_ado_status == 1, na.rm = TRUE), big.mark = ","),
          format(sum(comprehensive_phenotypes$pd_ado_status == 0, na.rm = TRUE), big.mark = ",")),
  "",
  sprintf("3. %s_ado_incident_plink.txt", opt$`output-prefix`),
  "   PLINK format: FID, IID, PD (ADO incident cases only)",
  sprintf("   Incident cases: %s | Non-cases: %s",
          format(sum(comprehensive_phenotypes$pd_ado_incident == 1, na.rm = TRUE), big.mark = ","),
          format(sum(comprehensive_phenotypes$pd_ado_incident == 0, na.rm = TRUE), big.mark = ",")),
  "",
  sprintf("4. %s_covariates.txt", opt$`output-prefix`),
  "   Covariates: FID, IID, AGE, SEX, BMI, ETHNIC, SMOKING",
  "",
  sprintf("5. %s_summary.txt", opt$`output-prefix`),
  "   Tabular summary statistics",
  "",
  sprintf("6. %s_data_profile.txt", opt$`output-prefix`),
  "   This comprehensive data profile document",
  ""
)

# Final section
profile_sections$footer <- c(
  "================================================================",
  "END OF DATA PROFILE",
  "================================================================",
  "",
  "This profile was automatically generated during phenotype extraction.",
  "Review this document to verify data quality before downstream analysis.",
  ""
)

# Combine all sections
data_profile <- unlist(profile_sections)

cat("\nData profile generated with", length(data_profile), "lines\n")

# ============================================
# Write output files
# ============================================

cat("Writing output files...\n")

prefix <- opt$`output-prefix`
outdir <- opt$`output-dir`

# 1. Comprehensive phenotype file
outfile <- file.path(outdir, paste0(prefix, ".csv"))
fwrite(comprehensive_phenotypes, outfile, quote = FALSE, na = "NA")
cat(sprintf("  ✓ %s\n", basename(outfile)))

# 2. PLINK format - ADO prevalent (PRIMARY)
plink_ado <- comprehensive_phenotypes[, .(
  FID = eid,
  IID = eid,
  PD = pd_ado_status
)]

# Quality check #3: Assert no missing identifiers
if (any(is.na(plink_ado$FID)) || any(is.na(plink_ado$IID))) {
  stop("ERROR: Missing FID or IID values in PLINK phenotype file. All participants must have valid identifiers.")
}

outfile <- file.path(outdir, paste0(prefix, "_ado_plink.txt"))
fwrite(plink_ado, outfile, sep = "\t", quote = FALSE, na = "NA")
cat(sprintf("  ✓ %s\n", basename(outfile)))

# 3. PLINK format - ADO incident cases only
plink_ado_incident <- comprehensive_phenotypes[, .(
  FID = eid,
  IID = eid,
  PD = ifelse(is.na(pd_ado_incident), 0, pd_ado_incident)  # Convert NA to 0 (control) for PLINK
)]

# Quality check #3: Assert no missing identifiers
if (any(is.na(plink_ado_incident$FID)) || any(is.na(plink_ado_incident$IID))) {
  stop("ERROR: Missing FID or IID values in incident PLINK file. All participants must have valid identifiers.")
}

outfile <- file.path(outdir, paste0(prefix, "_ado_incident_plink.txt"))
fwrite(plink_ado_incident, outfile, sep = "\t", quote = FALSE)
cat(sprintf("  ✓ %s\n", basename(outfile)))

# 4. Covariates file
covariates <- comprehensive_phenotypes[, .(
  FID = eid,
  IID = eid,
  AGE = age_at_recruitment,
  SEX = sex,
  BMI = bmi,
  ETHNIC = ethnic_background,
  SMOKING = smoking_status
)]

# Quality check #3: Assert no missing identifiers
if (any(is.na(covariates$FID)) || any(is.na(covariates$IID))) {
  stop("ERROR: Missing FID or IID values in covariates file. All participants must have valid identifiers.")
}

outfile <- file.path(outdir, paste0(prefix, "_covariates.txt"))
fwrite(covariates, outfile, sep = "\t", quote = FALSE, na = "NA")
cat(sprintf("  ✓ %s\n", basename(outfile)))

# 5. Summary statistics
outfile <- file.path(outdir, paste0(prefix, "_summary.txt"))
fwrite(summary_stats, outfile, sep = "\t", quote = FALSE)
cat(sprintf("  ✓ %s\n", basename(outfile)))

# 6. Data profile document
outfile <- file.path(outdir, paste0(prefix, "_data_profile.txt"))
writeLines(data_profile, outfile)
cat(sprintf("  ✓ %s\n", basename(outfile)))

cat("\n")
cat("================================================================\n")
cat("Processing complete!\n")
cat(sprintf("Main file: %s.csv\n", prefix))
cat(sprintf("PLINK file: %s_plink.txt\n", prefix))
cat(sprintf("Incident cases: %s_incident_plink.txt\n", prefix))
cat(sprintf("Data profile: %s_data_profile.txt\n", prefix))
cat("================================================================\n")
