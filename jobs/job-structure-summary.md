# Job Directory Structure

All job directories follow a standardized structure with documentation organized in `docs/` subdirectories.

## Standard Structure

```
jobs/NN_job_name/
├── README.md                      # Quick reference and usage
├── dxapp.json                     # DNAnexus applet specification
├── docs/                          # All supporting documentation
│   ├── CLAUDE.md                  # Documentation guidelines
│   ├── science.md                 # Scientific rationale
│   ├── software.md                # Software documentation
│   ├── acceptance-criteria.md     # Success criteria
│   ├── todo.md                    # Implementation tasks
│   ├── issues.md                  # Known issues
│   └── [job-specific docs]        # Additional as needed
├── src/ or resources/             # Job code and scripts
└── [job-specific directories]     # Applets, data, etc.
```

## Example: Job 01 (Container Build)

```
jobs/01_create_analysis_container/
├── README.md                      # Overview and quick start
├── Dockerfile                     # Container definition
├── docker-compose.yml             # Local development
├── Makefile                       # Build automation
├── build.sh                       # Low-level build script
├── run.sh                         # Interactive shell
├── requirements.txt               # Python dependencies
├── docs/                          # Documentation
│   ├── CLAUDE.md                  # Doc guidelines
│   ├── build-workflow.md          # Complete workflow (job-specific)
│   ├── quick-start.md             # Quick start (job-specific)
│   ├── container-build-summary.md # Summary (job-specific)
│   ├── science.md                 # Scientific rationale (standard)
│   ├── software.md                # Software docs (standard)
│   ├── acceptance-criteria.md     # Success criteria (standard)
│   ├── todo.md                    # Tasks (standard)
│   └── issues.md                  # Issues (standard)
├── test-applet/                   # UKBB smoke tests
│   ├── dxapp.json
│   ├── src/
│   └── README.md
└── build-applet/                  # UKBB production build
    ├── dxapp.json
    ├── src/
    └── README.md
```

## Example: Job 02 (Phenotype Extraction)

```
jobs/02_extract_phenotype_data/
├── README.md                      # Overview and usage
├── dxapp.json                     # DNAnexus specification
├── docs/                          # Documentation
│   ├── CLAUDE.md                  # Doc guidelines
│   ├── science.md                 # Scientific rationale
│   ├── software.md                # Software docs
│   ├── acceptance-criteria.md     # Success criteria
│   ├── todo.md                    # Tasks
│   └── issues.md                  # Issues
├── src/                           # Job scripts
└── resources/                     # Supporting files
```

## Standard Files (Present in Every Job)

### README.md (Root Level)
- Overview and purpose
- Quick start commands
- Usage examples
- Links to detailed docs

### docs/science.md
- Scientific rationale and background
- References and citations
- Why this step is necessary
- Expected outcomes

### docs/software.md
- Software tools and versions
- Documentation links
- Installation notes
- Platform considerations

### docs/acceptance-criteria.md
- Success criteria for this job
- Expected outputs
- Validation requirements
- Quality checks

### docs/todo.md
- Implementation tasks
- Current status
- Blockers and dependencies
- Next steps

### docs/issues.md
- Known issues and bugs
- Workarounds
- Future improvements
- Technical debt

### docs/CLAUDE.md
- Documentation structure guidelines
- File naming conventions
- When to add docs
- References

## Job-Specific Documentation

Jobs may include additional documentation for:
- Complex workflows (e.g., `build-workflow.md`)
- Architecture decisions (e.g., `architecture.md`)
- Integration guides (e.g., `integration.md`)
- Performance tuning (e.g., `performance.md`)
- Troubleshooting (e.g., `troubleshooting.md`)

## Benefits

**Clean Root Directory:**
- Only essential files at root (README, Dockerfile, etc.)
- Easy to see job structure at a glance
- No clutter from multiple markdown files

**Organized Documentation:**
- All docs in one place (`docs/`)
- Standard structure across jobs
- Easy to find specific information
- Clear separation of concerns

**Discoverability:**
- README.md always at root for quick reference
- CLAUDE.md in docs/ explains structure
- Standard file names across all jobs
- Predictable organization

## File Naming Conventions

**Use kebab-case for all documentation:**
- ✅ `build-workflow.md`
- ✅ `acceptance-criteria.md`
- ✅ `quick-start.md`
- ❌ `Build_Workflow.md`
- ❌ `acceptanceCriteria.md`
- ❌ `QuickStart.md`

## Navigation

**From job root:**
```bash
# View quick reference
cat README.md

# View workflow details
cat docs/build-workflow.md

# Check tasks
cat docs/todo.md

# Review issues
cat docs/issues.md
```

**All jobs:**
```bash
# List all job docs
find jobs/ -name "docs" -type d

# Find all science rationales
find jobs/ -name "science.md"

# Find all todo lists
find jobs/ -name "todo.md"
```

## Maintenance

**When creating a new job:**
1. Create job directory: `jobs/NN_job_name/`
2. Create `README.md` at root
3. Create `docs/` subdirectory
4. Copy standard files from template job
5. Create `dxapp.json` and `src/`
6. Update all standard docs with job-specific content

**When adding documentation:**
1. Determine if it's standard or job-specific
2. Use kebab-case naming
3. Place in appropriate location
4. Update README.md with link
5. Update docs/CLAUDE.md if adding new convention

## References

- Project docs: `/docs/CLAUDE.md`
- Job guidelines: `jobs/CLAUDE.md`
- Example job: `jobs/01_create_analysis_container/`
