# Notebook Guidelines

Guidelines for creating and maintaining analysis notebooks in this project.

---

## Framework Conventions

### Setup Chunk

**Always use this pattern:**

```r
library(framework)
scaffold()

# scaffold() auto-loads:
#   - Packages: dplyr, tidyr, ggplot2, readr, knitr (from config.yml)
#   - Functions: all .R files in functions/ directory
```

**Do NOT manually load packages or source functions:**

```r
# DON'T DO THIS
library(dplyr)
library(ggplot2)
library(readr)
source("functions/my_function.R")

# Just call scaffold() - it handles everything
```

---

## Coding Style

### Pipe Operator

**Always use native pipe `|>`, never magrittr pipe `%>%`:**

```r
# Correct
data |>
  filter(x > 0) |>
  group_by(category) |>
  summarize(mean = mean(value))

# Incorrect
data %>%
  filter(x > 0) %>%
  summarize(mean = mean(value))
```

### Why Native Pipe?

- Built into R 4.1+
- No package dependency
- Slightly faster
- Project standard

---

## Notebook Organization

### Directory Structure

Notebooks are organized by job number:

```
notebooks/
  02_extract_phenotype_data/
    phenotype-summary.qmd
  03_curate_target_manifests/
    manifest-generation-summary.qmd
  04_genotype_extraction/
    extraction-qc.qmd
```

### File Naming

- Use kebab-case: `manifest-generation-summary.qmd`
- Not: `ManifestGenerationSummary.qmd` or `manifest_generation_summary.qmd`

---

## Content Guidelines

### No Version Comparisons

**Do NOT reference v1, v2, or previous versions in notebooks:**

```markdown
# Incorrect
This analysis improves on v1 by fixing coordinate bugs.

# Correct
This analysis uses proper chromosome normalization and window clamping.
```

**Why?**

- Notebooks are for presenting current analysis
- Version history belongs in git/documentation
- Cleaner, more professional presentation

### Focus on Results

Notebooks should:

- Present analysis clearly
- Document methods and data sources
- Show validation and QC
- Include visualizations
- Be self-contained

Notebooks should NOT:

- Compare to previous versions
- Reference implementation details
- Discuss bugs that were fixed
- Include development notes

---

## YAML Frontmatter

### Standard Template

```yaml
---
title: "Job XX: Descriptive Title"
author: "Erik Westlund"
date: "`r Sys.Date()`"
format:
  html:
    toc: true
    toc-depth: 3
    code-fold: show
    df-print: paged
    embed-resources: true
---
```

### Key Options

- `code-fold: show` - Code visible by default, collapsible
- `df-print: paged` - Interactive data frames
- `embed-resources: true` - Single HTML file (portable)

---

## Data Loading

### Use Config Paths

```r
# Good - uses config
manifest_file <- config("data.final.public.gene_cell_manifest.path")
manifest <- read_csv(manifest_file)

# Also good - explicit path from config
manifest <- read_csv("data/final/public/gene_cell_manifest_v1.0.csv")

# Avoid - hardcoded absolute paths
manifest <- read_csv("/Users/erikwestlund/code/parkukb_v2/data/...")
```

### Framework Data Loading

```r
# If data is in catalog
data <- load_data("my_dataset")

# For files not in catalog
data <- read_csv("data/source/public/file.csv")
```

---

## Visualization Style

### Color Palette

Use consistent colors:

- Primary: `#3498DB` (blue)
- Success: `#27AE60` (green)
- Warning: `#F39C12` (orange)
- Error: `#E74C3C` (red)

### Plot Styling

```r
ggplot(data, aes(x, y)) +
  geom_col(fill = "#3498DB") +
  labs(
    title = "Clear Descriptive Title",
    subtitle = "Additional context if needed",
    x = "X Axis Label",
    y = "Y Axis Label"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(size = 14, face = "bold"),
    axis.text = element_text(size = 10)
  )
```

---

## Tables

### Use knitr::kable()

```r
# Basic table
data |>
  kable(caption = "Descriptive Caption")

# With formatting
data |>
  kable(
    caption = "Summary Statistics",
    digits = 2,
    col.names = c("Metric", "Value", "Percentage")
  )
```

---

## File Paths

### Relative to Project Root

```r
# Correct - relative to project root
read_csv("data/source/public/genes.csv")

# Incorrect - relative to notebook directory
read_csv("../../data/source/public/genes.csv")
```

**Why?** Quarto renders from project root by default.

---

## Chunk Options

### Standard Patterns

**Setup chunk:**
```r
```{r setup, message=FALSE, warning=FALSE}
library(framework)
scaffold()
```
```

**Regular chunk:**
```r
```{r descriptive-name}
# Analysis code
```
```

**Plot chunk:**
```r
```{r plot-name, fig.width=10, fig.height=6}
ggplot(...)
```
```

**Suppress output:**
```r
```{r load-data, include=FALSE}
# Code runs but nothing shows in output
```
```

---

## Common Patterns

### Summary Statistics

```r
summary_stats <- data |>
  summarize(
    total = n(),
    mean = mean(value),
    median = median(value),
    sd = sd(value)
  )

summary_stats |>
  kable(caption = "Summary Statistics")
```

### Group Summaries

```r
by_group <- data |>
  group_by(category) |>
  summarize(
    count = n(),
    mean = mean(value),
    .groups = "drop"
  ) |>
  arrange(desc(count))

by_group |>
  kable(digits = 2)
```

### Data Validation

```r
validation_checks <- data |>
  summarize(
    total_rows = n(),
    complete_cases = sum(complete.cases(data)),
    missing_values = sum(is.na(value)),
    duplicates = sum(duplicated(id))
  )

validation_checks |>
  kable(caption = "Data Quality Checks")
```

---

## Rendering

### Command Line

```bash
# Render single notebook
quarto render notebooks/03_curate_target_manifests/manifest-generation-summary.qmd

# Render all notebooks
quarto render notebooks/
```

### From R

```r
# Render single notebook
quarto::quarto_render("notebooks/03_curate_target_manifests/manifest-generation-summary.qmd")
```

---

## Checklist for New Notebooks

- [ ] Uses `scaffold()` in setup chunk
- [ ] No manual `library()` calls for packages in config.yml
- [ ] Uses native pipe `|>` throughout
- [ ] No references to v1/v2 or version comparisons
- [ ] File name in kebab-case
- [ ] YAML frontmatter with proper title/author
- [ ] Relative paths (from project root)
- [ ] Clear section headers
- [ ] Descriptive chunk names
- [ ] Tables use `kable()` with captions
- [ ] Plots use consistent colors and styling
- [ ] Code is well-commented
- [ ] Renders without errors

---

## Examples

See existing notebooks for reference:

- `notebooks/02_extract_phenotype_data/phenotype-summary.qmd`
- `notebooks/03_curate_target_manifests/manifest-generation-summary.qmd`

---

## Questions?

See main project documentation:

- Root `CLAUDE.md` for overall project guidelines
- `framework-cheatsheet.md` for Framework functions
- Framework documentation: https://github.com/table1/framework
