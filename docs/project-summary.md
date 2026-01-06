# Parkinson's UKBB Rewrite Goals

## Legacy Project Snapshot
- parkukb implements the Gene Expression Risk Score (GERS) analysis for Parkinson's disease using ~80 drug target genes across up to 18 cell types (11 immune, 7 brain).
- Pipelines run entirely on the UK Biobank DNAnexus platform via custom applets for SNP extraction, formatting, multiple PRS methods (PRSice2, LDpred2, Lassosum, PRS-CS), and validation.
- Production runs generated ~3,500 jobs (~10k artifacts) spanning four PRS methods, with outputs staged under `/analysis_data/gers/...` on the platform.
- Documentation is extensive but fragmented—mixing temporal snapshots (`docs/current`, `docs/roadmap`, `docs/archive`), troubleshooting notes, and Codex review scaffolding.

## Lessons Learned from parkukb
- **Coordinate-system drift**: Mixing hg19 UKBB genotypes with hg38-lifted eQTLs erased variant overlap until the pipeline was rebuilt around native hg19 immune files (`docs/COORDINATE_SYSTEM_FIX.md`).
- **Effect size bug**: The formatting job used `S_STATISTICS` instead of `SPEARMANS_RHO`, inflating effect sizes by orders of magnitude and omitting SE, blocking LDpred2/Lassosum/PRS-CS (`docs/CRITICAL_BUG_FOUND_AND_FIXED.md`).
- **Manual orchestration**: Jobs depend on environment-specific IDs, manual DX moves, and ad-hoc monitoring scripts; reproducibility relies on tribal knowledge captured in Markdown.
- **Validation gaps**: Codex audits flagged missing gene–cell combinations and inconsistent input preparation across methods, showing the need for parameter audits and automated checks.

## Rewrite Objectives (parkukb_v2)
1. **Reproducible minimal core**: Retain only what is required to regenerate primary analysis (data catalog, parameter configs, scripts/notebooks) inside the Framework directory layout.
2. **Framework-driven workflows**: Use `framework::scaffold()` to load functions, manage dependencies (via `config.yml` + `renv`), and route outputs through `result_save()` into version-controlled/public vs private directories.
3. **Fully parameterised jobs**: All DNAnexus applets/jobs must accept configuration inputs (gene lists, cell manifests, coordinate windows, platform paths) so runs are scripted rather than manual DX CLI invocations.
4. **Single source of truth**: Consolidate documentation into the new repo (`docs/`) with authoritative guides (setup, data requirements, job catalogue, validation playbooks) referencing Framework conventions instead of scattered Markdown.
5. **Automated validation**: Bundle sanity checks (coordinate consistency, effect-size columns, dose/proxy variant counts, job completion) as R functions/tests so the rewrite ships with a repeatable QA harness.
6. **Analysis transparency**: Encode notebooks/workflows for downstream analysis (cross-method comparison, association testing) with provenance (cached intermediate artifacts, tracked inputs, explicit seeds).
7. **Security & platform discipline**: Align job scripts with UKBB rules—no local downloads, explicit environment detection, secrets in `.env`, support for private/public data segregation.

## Scope Boundaries
- Focus on immune cell runs first (native hg19) before reintroducing brain cells/liftover logic.
- Preserve PRS methods that are scientifically validated; others reintroduced only after parameter parity and automated tests exist.
- Exclude legacy orchestrators and ad-hoc scripts that duplicate Framework capabilities unless justified.
- Replace manual DX output moves with scripted staging steps logged in Framework cache/metadata.

## Planned Deliverables
- `config.yml` entries for datasets (phenotypes, eQTL files, manifests) with clear descriptions and sensitivity flags.
- Modular R functions in `functions/` for data extraction, formatting, PRS scoring, quality control, and reporting.
- Numbered `jobs/` subdirectories (e.g., `jobs/01_extract_snps/`) each with DNAnexus applet spec, parameter schema, and run instructions.
- Validation notebooks in `notebooks/` that demonstrate end-to-end reproducibility, leveraging `.qmd` templates created via `make_notebook()`.
- Automated sync instructions (`CLAUDE.md` and companion docs) so AI assistants operate consistently within Framework conventions.

## Risks & Open Questions
- **Platform credentials/IDs**: Need a secure, parameter-driven way to reference UKBB project IDs and file handles without hardcoding.
- **Data volume**: Re-running ~1,500 gene-cell jobs demands scheduling strategy, batching, and pre-flight resource estimation.
- **Method parity**: Ensuring LDpred2/Lassosum/PRS-CS match PRSice2 outputs after the rewrite will require curated test fixtures.
- **Testing strategy**: Decide between lightweight unit tests via `testthat` vs scripted validation jobs within Framework before large-scale runs.

## Next Actions
1. Inventory which of the legacy applets/jobs are still required, noting parameters, outputs, and DNAnexus instance types.
2. Design Framework-native configuration and caching for per-gene/per-cell artifacts.
3. Migrate critical bug fixes (effect-size handling, SE calculation, coordinate checks) into shared utility functions with tests.
4. Author reproducible job submission scripts that consume Framework config and log metadata back into `framework.db`.
5. Prepare staging validation that mirrors `pipeline/12_validate_production_results.sh` but outputs Framework-managed reports.
