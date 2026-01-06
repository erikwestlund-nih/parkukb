# Markdown Formatting Rules

Quick reference for markdown formatting conventions in this project.

---

## List Formatting After Colons

**Rule**: Always add a blank line between a label/heading ending with a colon and a list.

### Correct

```markdown
**Files Modified**:

- file1.R
- file2.sh
```

Renders as a proper bullet list.

### Incorrect

```markdown
**Files Modified**:
- file1.R
- file2.sh
```

Renders inline as: "Files Modified: - file1.R - file2.sh"

---

## Why This Matters

Markdown parsers treat lists differently when they immediately follow text on the previous line. The blank line signals the start of a new block element (the list).

---

## Common Patterns to Watch

```markdown
# Correct
**Functions**:

- normalize_chromosome()
- clamp_genomic_window()

**Fix**:

1. Step one
2. Step two

# Incorrect
**Functions**:
- normalize_chromosome()
- clamp_genomic_window()

**Fix**:
1. Step one
2. Step two
```

---

## Quick Check

When writing markdown, if you have:
- A line ending with a colon (`:`)
- Followed by a list (`-` or `1.`)

Add a blank line between them.

---

## Related Rules

- No emojis or unicode symbols
- Plain text for status indicators
- Standard markdown bullets (`-`) only
- Kebab-case for file names

See `/Users/erikwestlund/code/parkukb_v2/CLAUDE.md` for complete writing style guidelines.
