#!/bin/bash

# UKBB PD Phenotype Extraction Pipeline (v2)
# Extracts phenotype data from UK Biobank dataset using table-exporter
# Processes into multiple format-specific outputs for GERS pipeline

set -e -x -o pipefail

main() {
    echo "================================================================"
    echo "UKBB Parkinson's Disease Phenotype Extraction Pipeline (v2)"
    echo "================================================================"
    echo "Job ID: ${DX_JOB_ID}"
    echo "Started: $(date -u +'%Y-%m-%d %H:%M:%S UTC')"
    echo ""

    # ============================================
    # Configuration and setup
    # ============================================

    # Set output prefix
    PREFIX="${output_prefix:-pd_phenotypes}"
    INCLUDE_BIOMARKERS="true"

    echo "Configuration:"
    echo "  Dataset: ${dataset_id}"
    echo "  Output prefix: ${PREFIX}"
    echo "  Include biomarkers: ${INCLUDE_BIOMARKERS}"
    echo ""

    # Store dataset ID for provenance tracking
    DATASET_ID="${dataset_id}"
    export DATASET_ID

    # Create working directories
    mkdir -p work outputs logs
    cd work

    # ============================================
    # Download custom field list if provided
    # ============================================

    if [ -n "$field_list_file" ]; then
        echo "Downloading custom field list..."
        dx download "$field_list_file" -o custom_fields.txt
        FIELD_LIST="custom_fields.txt"
        echo "Using custom field list: $(wc -l < $FIELD_LIST) fields"
    else
        echo "Using standard field list from resources..."

        # Copy field list from resources (DNAnexus unpacks to /)
        cp /ukbb_field_list.txt field_names.txt

        FIELD_LIST="field_names.txt"
        echo "Standard field list: $(wc -l < $FIELD_LIST) fields"
    fi

    echo ""

    # ============================================
    # Extract participant data from UK Biobank
    # ============================================

    echo "Step 1: Extracting participant data using table-exporter..."
    echo "This may take 5-15 minutes depending on cohort size..."
    echo ""

    # Upload field list to DNAnexus (table-exporter needs a file ID, not local path)
    echo "Uploading field list..."
    FIELD_LIST_ID=$(dx upload "${FIELD_LIST}" --brief)
    echo "Field list uploaded: ${FIELD_LIST_ID}"
    echo ""

    # Run table-exporter to get participant data
    EXTRACT_JOB=$(dx run app-table-exporter \
        -idataset_or_cohort_or_dashboard="${dataset_id}" \
        -ientity=participant \
        -ioutput_format=CSV \
        -ifield_names_file_txt="${FIELD_LIST_ID}" \
        --brief \
        --yes)

    echo "Table extraction job: ${EXTRACT_JOB}"
    echo "Waiting for extraction to complete..."

    # Wait for the job to complete
    dx wait "${EXTRACT_JOB}"

    # Get the output file (table-exporter outputs to 'csv' field as an array)
    PARTICIPANT_FILE=$(dx describe "${EXTRACT_JOB}" --json | jq -r '.output.csv[0]."$dnanexus_link"')

    echo "Downloading extracted participant data..."
    dx download "${PARTICIPANT_FILE}" -o participant_data.csv

    # Verify download
    if [ ! -f "participant_data.csv" ]; then
        echo "ERROR: Failed to download participant data"
        exit 1
    fi

    PARTICIPANT_COUNT=$(tail -n +2 participant_data.csv | wc -l)
    echo "✓ Downloaded participant data: ${PARTICIPANT_COUNT} participants"
    echo ""

    # ============================================
    # Process phenotypes using R script
    # ============================================

    echo "Step 2: Processing phenotype data with R..."
    echo ""

    # Run the R processing script (from resources directory - unpacked to / by dx build)
    # Pass dataset ID for provenance tracking
    Rscript /process_phenotypes.R \
        --input participant_data.csv \
        --output-prefix "${PREFIX}" \
        --include-biomarkers "${INCLUDE_BIOMARKERS}" \
        --output-dir ../outputs \
        --dataset-id "${DATASET_ID}" \
        2>&1 | tee ../logs/r_processing.log

    if [ $? -ne 0 ]; then
        echo "ERROR: R processing failed"
        cat ../logs/r_processing.log
        exit 1
    fi

    echo "✓ R processing complete"
    echo ""

    # ============================================
    # Generate field manifest with UK Biobank definitions
    # ============================================

    echo "Step 3: Generating field manifest..."

    # Create field manifest with header
    echo "field_id,field_name,description" > ../outputs/${PREFIX}_field_manifest.csv

    # Append each field from the original field list with UK Biobank field ID
    while IFS= read -r field_id; do
        # Extract just the field name from participant data header (exact match with word boundary)
        field_name=$(head -1 participant_data.csv | tr ',' '\n' | grep "^${field_id}$" | head -1 || echo "${field_id}")
        echo "${field_id},${field_name},UK Biobank field ${field_id}" >> ../outputs/${PREFIX}_field_manifest.csv
    done < "${FIELD_LIST}"

    echo "✓ Field manifest created with $(wc -l < ../outputs/${PREFIX}_field_manifest.csv) fields"
    echo ""

    # ============================================
    # Verify outputs
    # ============================================

    echo "Step 4: Verifying outputs..."
    echo ""

    cd ../outputs

    # Check all expected files exist
    EXPECTED_FILES=(
        "${PREFIX}.csv"
        "${PREFIX}_ado_plink.txt"
        "${PREFIX}_ado_incident_plink.txt"
        "${PREFIX}_covariates.txt"
        "${PREFIX}_summary.txt"
        "${PREFIX}_data_profile.txt"
        "${PREFIX}_field_manifest.csv"
    )

    ALL_PRESENT=true
    for FILE in "${EXPECTED_FILES[@]}"; do
        if [ -f "$FILE" ]; then
            SIZE=$(du -h "$FILE" | cut -f1)
            LINES=$(wc -l < "$FILE")

            # Check for non-empty files (must have at least header + 1 data row)
            if [ "$LINES" -lt 2 ]; then
                echo "✗ EMPTY: $FILE (only ${LINES} lines)"
                ALL_PRESENT=false
            else
                echo "✓ $FILE (${SIZE}, ${LINES} lines)"
            fi
        else
            echo "✗ MISSING: $FILE"
            ALL_PRESENT=false
        fi
    done

    if [ "$ALL_PRESENT" = false ]; then
        echo ""
        echo "ERROR: Some output files are missing or empty"
        exit 1
    fi

    echo ""
    echo "All output files verified"
    echo ""

    # ============================================
    # Upload outputs
    # ============================================

    echo "Step 5: Uploading results to DNAnexus..."
    echo ""

    # Upload comprehensive phenotypes
    comprehensive_phenotypes=$(dx upload "${PREFIX}.csv" --brief)
    dx-jobutil-add-output comprehensive_phenotypes "$comprehensive_phenotypes" --class=file
    echo "✓ Uploaded: ${PREFIX}.csv"

    # Upload PLINK format files (ADO definition)
    plink_phenotype=$(dx upload "${PREFIX}_ado_plink.txt" --brief)
    dx-jobutil-add-output plink_phenotype "$plink_phenotype" --class=file
    echo "✓ Uploaded: ${PREFIX}_ado_plink.txt"

    plink_phenotype_incident=$(dx upload "${PREFIX}_ado_incident_plink.txt" --brief)
    dx-jobutil-add-output plink_phenotype_incident "$plink_phenotype_incident" --class=file
    echo "✓ Uploaded: ${PREFIX}_ado_incident_plink.txt"

    # Upload covariates
    covariates_file=$(dx upload "${PREFIX}_covariates.txt" --brief)
    dx-jobutil-add-output covariates_file "$covariates_file" --class=file
    echo "✓ Uploaded: ${PREFIX}_covariates.txt"

    # Upload summary statistics
    summary_statistics=$(dx upload "${PREFIX}_summary.txt" --brief)
    dx-jobutil-add-output summary_statistics "$summary_statistics" --class=file
    echo "✓ Uploaded: ${PREFIX}_summary.txt"

    # Upload data profile
    data_profile=$(dx upload "${PREFIX}_data_profile.txt" --brief)
    dx-jobutil-add-output data_profile "$data_profile" --class=file
    echo "✓ Uploaded: ${PREFIX}_data_profile.txt"

    # Upload field manifest
    field_manifest=$(dx upload "${PREFIX}_field_manifest.csv" --brief)
    dx-jobutil-add-output field_manifest "$field_manifest" --class=file
    echo "✓ Uploaded: ${PREFIX}_field_manifest.csv"

    echo ""

    # ============================================
    # Summary and completion
    # ============================================

    echo "================================================================"
    echo "Phenotype Extraction Complete!"
    echo "================================================================"
    echo "Completed: $(date -u +'%Y-%m-%d %H:%M:%S UTC')"
    echo ""
    echo "Output files:"
    echo "  - ${PREFIX}.csv (comprehensive phenotypes)"
    echo "  - ${PREFIX}_plink.txt (for PRS calculations)"
    echo "  - ${PREFIX}_incident_plink.txt (incident cases only)"
    echo "  - ${PREFIX}_covariates.txt (for adjusted analyses)"
    echo "  - ${PREFIX}_summary.txt (summary statistics)"
    echo "  - ${PREFIX}_data_profile.txt (comprehensive data profile)"
    echo "  - ${PREFIX}_field_manifest.csv (field list)"
    echo ""
    echo "Summary statistics:"
    cat "${PREFIX}_summary.txt"
    echo ""
    echo "For detailed data profile, see ${PREFIX}_data_profile.txt"
    echo ""
    echo "Next step: Use ${PREFIX}_plink.txt in downstream PRS jobs"
    echo "================================================================"
}
