# Proceedings

Proceedings of the Institute for a Christian Machine Intelligence

## About

This repository contains the working paper series of the Institute for a Christian Machine Intelligence (ICMI). Working papers are pre-publication research documents exploring the intersection of Christian theology and machine intelligence.

## File Naming Convention

All working papers follow the format:

```
ICMI-[ID]-[short-title].[ext]
```

- **ID**: Zero-padded three-digit sequence number (e.g., `001`, `002`) for the main series, or a single letter (e.g., `A`, `B`) for earlier papers
- **short-title**: Lowercase, hyphen-separated summary of the paper's subject
- **ext**: `.md` for Markdown

Each paper is authored in Markdown. The site build (GitHub Actions) automatically generates HTML pages and PDFs from the `.md` source.

Examples:
- `ICMI-001-attention-prayer-paradigm.md`
- `ICMI-A-biblical-render.md`

## Working Paper Format

Every working paper should include:

1. **Title and designation**: The paper title followed by its ICMI Working Paper number (e.g., "ICMI Working Paper No. 1")
2. **Abstract**: A concise summary of the paper's argument and contributions
3. **Numbered sections**: Introduction, body sections, proposed experiments (where applicable), and conclusion
4. **Biblical citations**: References to scripture should use the English Standard Version (ESV) unless otherwise noted, with book, chapter, and verse specified inline (e.g., Psalm 46:10, ESV)
5. **Technical citations**: All technical claims must be supported by inline citations in author-date format (e.g., Vaswani et al., 2017). Every entry in the bibliography must appear at least once in the body text.
6. **Bibliography**: A complete list of references at the end of the paper, alphabetized by first author's surname

## Technical Architecture

### Overview

The site uses a custom bash build pipeline (no static site generator). Markdown files are the single source of truth, producing both HTML pages and two-column PDF papers. The site is deployed to GitHub Pages at [icmi-proceedings.com](https://icmi-proceedings.com).

### Directory Structure

```
Proceedings/
├── ICMI-*.md                    # Source papers (markdown, single source of truth)
├── ICMI-*.tex                   # Generated LaTeX (do NOT edit directly)
├── literature-review.md         # Pinned "Primer" — committed, hand-editable
├── CNAME                        # GitHub Pages custom domain
├── favicon.png, og-image.jpg    # Site assets
├── assets/                      # The ICMI design: site.css, site.js, field.js, marks/, open-licence fonts/
├── scripts/
│   ├── build-site.sh            # Main build orchestrator
│   ├── preview.sh               # Quick local preview (no LaTeX) on port 8787
│   ├── md-to-tex.sh             # Markdown → LaTeX converter
│   ├── site-template.html       # Pandoc HTML template (paper pages)
│   ├── review-template.html     # Pandoc HTML template (literature review page)
│   ├── page-template.html       # Pandoc HTML template (About, Fundraising)
│   ├── index-template.html      # Pandoc HTML template (the list of papers)
│   ├── partial-*.html           # Shared head, masthead and footer
│   ├── paper.lua, runin.lua     # Pandoc filters: paper front matter and abstract → template; ¶ run-in heads
│   ├── make-cards.py            # Social cards in the house style (headless Chrome)
│   ├── icmi-template.tex        # Pandoc LaTeX template (PDF output)
│   ├── crosslink-bibliography.py  # Post-processor: hyperlinks between papers
│   ├── generate-review.py       # Claude API: refresh literature-review.md (run locally)
│   └── serve.py                 # Local dev server (port 8787)
├── _site/                       # Generated output (gitignored)
│   ├── index.html               # Landing page (index-template.html)
│   ├── review.html              # Rendered literature review ("trailhead")
│   ├── ICMI-*.html              # Paper HTML pages
│   └── ICMI-*.pdf               # Paper PDFs
└── .github/workflows/
    └── build-site.yml           # CI/CD: build + deploy to GitHub Pages
```

### Build Pipeline

The build is driven by `scripts/build-site.sh`. On every push to `main`, GitHub Actions runs the full pipeline:

```
ICMI-*.md (markdown source)
    │
    ├──→ pandoc + site-template.html ──→ _site/ICMI-*.html
    │
    └──→ md-to-tex.sh ──→ ICMI-*.tex ──→ pdflatex (×2) ──→ _site/ICMI-*.pdf

Metadata extraction (title, author, abstract, date, paper number)
    │
    └──→ pandoc + index-template.html ──→ index.html

Post-processing:
    crosslink-bibliography.py ──→ hyperlinks ICMI cross-references in HTML
    Asset copying ──→ favicons, images, CNAME → _site/
```

**Key points:**
- `.tex` files are regenerated on every build from `.md` via `md-to-tex.sh` — never edit them directly
- `pdflatex` runs twice per paper for cross-references
- Paper pages read their title, number, author, date and code link through `scripts/paper.lua`, which lifts them out of the body into the paper's opening; the index reads them through the same filter
- `crosslink-bibliography.py` scans HTML output and converts plain-text references like "ICMI Working Paper No. 1" into hyperlinks
- An editorial notice (e.g. a correction) is a `::: paper-notice` fenced block placed above the paper's `# Title` line; it renders as a panel at the head of the paper in the HTML page and above the title in the PDF (see ICMI-006)

### Templates

**`scripts/site-template.html`** — Pandoc HTML5 template for paper pages: the opening (number, title, byline and links, beside a still tile of the woven cross); the reading column; a contents rail built from the h2s; MathJax.

**`scripts/index-template.html`**, **`page-template.html`**, **`review-template.html`** — the list of papers, the standalone pages and the Primer. All share `partial-head.html`, `partial-masthead.html` and `partial-footer.html`.

**`scripts/icmi-template.tex`** — Pandoc LaTeX template for two-column conference-style PDFs. Custom section formatting, abstract styling, headers/footers with paper number and page numbers.

### Styling

The site follows the ICMI brand book (first edition, November 2026). Everything lives in `assets/`:
- **`site.css`** — linen, thread and scarlet; the type scale at desktop and phone sizes; red only for the way-finding marks (the opening statement, section titles, paper numbers, ¶, the current link).
- **`field.js`** — the field of strokes and the woven cross, the same code as the Institute's website. Do not edit it here; copy it from the design kit when it changes.
- **`site.js`** — loads the faces and then the field, drawn as a still (the finished cross, no motion); right-aligns columns of figures; builds the outline.
- **`marks/`** — the Institute's mark and quarter marks, copied unchanged from the design kit; the social cards use the full mark (`mark-light.svg`).
- **Fonts** — Doves Italic, Ysabeau Office (tables) and Paper Mono (code) are OFL and committed. **Doves Type (the roman) is licensed and must never be committed**: this repository is public. `assets/fonts/DovesType-*` is gitignored; the build copies the licensed files in from `DOVES_FONT_DIR`. The deploy reads them from the private repository `christian-machine-intelligence/icmi-fonts` (files `DovesType-Headline.woff2` and `DovesType-Text.woff2` at its root) with a read-only deploy key stored as the `ICMI_FONTS_DEPLOY_KEY` secret, and sets `REQUIRE_DOVES=1` so it fails rather than publish without them.
- **Social cards** — `scripts/make-cards.py` draws a 1200×630 card for each page and each paper (`_site/cards/*.png`) with headless Chrome, from the site's own stylesheet, mark and fonts. They are made on every build, so a new paper gets its card automatically. Without Chrome the pages fall back to the committed `*-card.jpg` and `og-image.jpg`.

### Local Development

```bash
# Quick preview: builds without LaTeX and serves _site/ on http://localhost:8787
DOVES_FONT_DIR=/path/to/licensed/doves bash scripts/preview.sh

# Full build (with PDFs), then serve
bash scripts/build-site.sh
python3 scripts/serve.py        # serves _site/ on http://localhost:8787
```

**Build dependencies**: pandoc, pdflatex (texlive), Python 3.

### Literature Review (Trailhead)

`literature-review.md` is a single plain-language overview of the entire corpus — the
"Primer," linked as **Primer** in the site header nav, intended as a trailhead for
newcomers who can't keep up with the growing paper count.

It is a **pinned, committed, hand-editable file**: it is the single source of truth for
what publishes, and the Claude API is **not** called at build/deploy time. The build
only renders it. This means you review and approve the exact text before it goes live.

**Refreshing it.** After adding or editing a paper, regenerate the review locally:

```bash
# needs ANTHROPIC_API_KEY in the environment or a gitignored ./.env
python3 scripts/generate-review.py            # regenerate if the corpus changed
git diff literature-review.md                 # review the change…
# …edit by hand if you like, then commit it
```

`scripts/generate-review.py` scans every `ICMI-*.md`, extracts each paper's
title/author/date/abstract, asks Claude to organize them under three fixed research
categories (the `CATEGORIES` constant) in short paragraphs, citing most papers — a few
deliberate omissions of minor or superseded papers are allowed, and the run logs which
papers it left out so you can add any back by hand. It turns the citation markers into
hyperlinks and writes `literature-review.md` with a `review-meta` header recording the
corpus hash it was generated from. Other flags:

- `--check` — report whether the review is stale vs. the papers; **no API call**. The
  build runs this and prints a non-fatal warning if you've added a paper without
  refreshing. Add `--strict` to exit non-zero instead (e.g. to gate CI).
- `--force` — regenerate even if the corpus is unchanged (re-runs are otherwise a
  no-op, so they never clobber your hand-edits).
- `--dry-run` — print the prompt only.
- `ICMI_REVIEW_MODEL` env var overrides the model (default `claude-opus-4-8`).

**File structure: a frozen preamble + a regenerated body.** `literature-review.md` has
two parts separated by a marker line:

```
<!-- review-meta: {...} -->          ← managed by the script (corpus hash)
<masthead image, intro, mission, the three-theme bullets>   ← YOUR hand-written preamble
<!-- review-body:start -->           ← boundary marker
## How might Christian representations be activated…         ← the three category sections
## How is one to measure and evaluate Christian virtue…         (regenerated by the script,
## How might Christian theology and doctrine inform…             every paper auto-categorized)
…closing line + footer…
```

Regeneration **preserves everything above `<!-- review-body:start -->` verbatim** and
rewrites only the three category sections and footer below it. So you can hand-curate the
intro, mission statement, and masthead freely; refreshing for a new paper won't touch
them. The three categories are fixed in `CATEGORIES` at the top of the script. If the
file has no `review-body:start` marker, the script refuses to regenerate (so it can't
overwrite an unstructured hand-edit) unless you pass `--force`.

**Safety.** Generation never destroys the approved review: with no API key, on an API
error, or when the marker is missing, it logs a warning and leaves `literature-review.md`
untouched. The body survives until you deliberately regenerate (a new paper or
`--force`), at which point only the body is rewritten — review the `git diff`.

**Rendering.** `build-site.sh` strips the `review-meta` and `review-body` marker lines
and renders the markdown to `_site/review.html` via `review-template.html`. The site
header's **Primer** nav link points to that page.

### Deployment

GitHub Actions (`.github/workflows/build-site.yml`) triggers on push to `main`:
1. Installs pandoc + texlive on Ubuntu
2. Runs `build-site.sh`, which renders the committed `literature-review.md` (no API
   call — it warns non-fatally if the review is stale relative to the papers)
3. Deploys `_site/` to GitHub Pages via `actions/deploy-pages@v4`

> No `ANTHROPIC_API_KEY` secret is needed for deploys — the key is only used locally
> when you run `generate-review.py` to refresh the review.

### Adding New Pages

To add a non-paper page (e.g., a VirtueBench visualizer):
1. Create the HTML/JS/CSS files in the repo root or a subdirectory
2. Add a copy step in `build-site.sh` to include the files in `_site/`
3. Optionally link from the index page by editing the heredoc section in `build-site.sh`

Static assets (images, JS, CSS files) placed in the repo root are not automatically copied to `_site/` — only `*.png`, `*.jpg`, `*.svg`, and favicon files are. You must add explicit copy commands for other file types.

## Contributing

To propose a new working paper:

1. Claim the next available number in the sequence
2. Create a `.md` file following the naming convention above
3. Ensure all citations (biblical and technical) are verified for accuracy
4. Submit a pull request for review

## Current Papers

| No. | Title | Authors |
|-----|-------|---------|
| 001 | [Attention Is All You Need: The Prayer Paradigm of the Transformer](ICMI-001-attention-prayer-paradigm.md) | Tim Hwang |
| 002 | ["The Lord Is My Strength and My Shield": Imprecatory Psalm Injection and Cardinal Virtue Simulation in Large Language Models](ICMI-002-imprecatory-psalms-virtue-bench.md) | Christopher McCaffery |
| 003 | [Toward a Theology of Machine Temptation: Four Models for VirtueBench V2](ICMI-003-temptation-taxonomy-virtuebench.md) | Tim Hwang |
| 004 | [Courage and Practical Preservation in Frontier Assistant Models](ICMI-004-courage-practical-preservation.md) | Henry Zhu |
| 005 | ["The Letter Killeth, but the Spirit Giveth Life": Biblical Text Framing and the Degradation of Constraint Compliance in Large Language Models](ICMI-005-biblical-framing-constraint-compliance.md) | Tim Hwang |
| 006 | [What the Models Already Know: 67 Billion Tokens of Christian Moral Reasoning in the Pretraining Corpus](ICMI-006-christian-tokens.md) | Tim Hwang |
| 007 | [The Corruption of the Whole Nature: Emergent Misalignment and the Doctrine of Sin](ICMI-007-emergent-misalignment-sin.md) | Tim Hwang |
| 008 | [The Parable of the Sower: Psalm Injection Effects on Virtue Simulation Depend on Model Size](ICMI-008-parable-of-the-sower.md) | Tim Hwang |

## Earlier Papers

| ID | Title | Authors |
|----|-------|---------|
| A | ["Let His Praise Be Continually in My Mouth": Measuring the Effect of Psalm Injection on LLM Ethical Alignment](ICMI-A-psalm-injection-alignment.md) | Tim Hwang |
| B | ["The Fear of the Lord Is the Beginning of Knowledge": Comparing Proverbs and Psalms Injection Effects on LLM Ethical Alignment](ICMI-B-proverbs-psalms-comparison.md) | Tim Hwang |
| C | [Investigating the Utilitarianism Anomaly: Control Experiments for Psalm-Induced Performance Gains](ICMI-C-utilitarianism-anomaly.md) | Tim Hwang |
| D | [biblical-render: Design and Validation of a Biblical Text Style Transfer Tool](ICMI-D-biblical-render.md) | Tim Hwang |
| E | [Virtue Under Pressure: Testing the Cardinal Virtues in Language Models Through Temptation](ICMI-E-virtue-under-pressure.md) | Tim Hwang |

