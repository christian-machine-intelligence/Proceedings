#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TEMPLATE="$SCRIPT_DIR/site-template.html"
OUT_DIR="$REPO_DIR/_site"

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

# Copy the site's stylesheet, scripts, marks and open-licence fonts
cp -R "$REPO_DIR/assets" "$OUT_DIR/assets"

# Doves Type is licensed, not committed (the repository is public). Point DOVES_FONT_DIR at a folder holding
# the licensed files (DovesType-Headline/-Text as .woff2 or .otf) to include them in this build.
if [ -n "${DOVES_FONT_DIR:-}" ]; then
  found=0
  for f in "$DOVES_FONT_DIR"/DovesType-Headline.* "$DOVES_FONT_DIR"/DovesType-Text.*; do
    case "$f" in *.woff2|*.woff|*.otf) cp "$f" "$OUT_DIR/assets/fonts/"; found=1 ;; esac
  done
  [ "$found" = 1 ] && echo "Included Doves Type from DOVES_FONT_DIR" || echo "WARNING: no Doves Type files in $DOVES_FONT_DIR"
else
  echo "NOTE: DOVES_FONT_DIR not set; the roman will fall back to Georgia"
fi
# The deploy sets REQUIRE_DOVES=1, so the live site is never published without its typeface
if [ "${REQUIRE_DOVES:-}" = "1" ] && ! ls "$OUT_DIR"/assets/fonts/DovesType-Text.* >/dev/null 2>&1; then
  echo "ERROR: REQUIRE_DOVES=1 but Doves Type was not found in DOVES_FONT_DIR" >&2
  exit 1
fi

# ---------- Social cards ----------
# Drawn in the house style from the site's own stylesheet, field and fonts (needs Chrome; skipped without it).
# Pages below point their og:image at it when it was made, else at the committed *-card.jpg.
python3 "$SCRIPT_DIR/make-cards.py" "$OUT_DIR" || echo "WARNING: social card failed; using the committed images"
# One card for now: the Proceedings lockup, shared by every page and paper (the argument names the page, for later)
card_for() { [ -f "$OUT_DIR/cards/proceedings.png" ] && echo "cards/proceedings.png" || true; }



# ---------- Build individual paper pages ----------
for md in "$REPO_DIR"/ICMI-*.md; do
  [ -f "$md" ] || continue
  basename="$(basename "$md" .md)"
  echo "Building $basename.html ..."

  # Extract title from first # heading for Open Graph meta tags (strip markdown formatting)
  paper_title="$(sed -n 's/^# *//p' "$md" | head -1 | sed 's/\*//g')"
  paper_title="$(echo "$paper_title" | sed 's/"/\&quot;/g')"

  # Extract abstract for Open Graph meta tags
  abstract="$(sed -n 's/^\*\*Abstract\.\*\* *//p' "$md" | head -1 | cut -c1-300)"
  # Escape double quotes for safe embedding in metadata
  abstract="$(echo "$abstract" | sed 's/"/\&quot;/g')"

  pandoc "$md" \
    --from markdown \
    --to html5 \
    --template "$TEMPLATE" \
    --lua-filter "$SCRIPT_DIR/paper.lua" \
    --lua-filter "$SCRIPT_DIR/runin.lua" \
    --standalone \
    --mathjax \
    --wrap=none \
    --variable "paper-title:$paper_title" \
    --variable "pdf-file:$basename.pdf" \
    --variable "description:$abstract" \
    --variable "og-url:https://icmi-proceedings.com/$basename.html" \
    --variable "card:$(card_for "$basename")" \
    -o "$OUT_DIR/$basename.html"
done

# ---------- Generate PDFs ----------
# SKIP_PDF=1 skips LaTeX (for a quick local preview); any PDFs already in the repo directory are copied over.
TEX_TEMPLATE="$SCRIPT_DIR/icmi-template.tex"
for md in "$REPO_DIR"/ICMI-*.md; do
  if [ "${SKIP_PDF:-}" = "1" ]; then
    pdf="$REPO_DIR/$(basename "$md" .md).pdf"
    [ -f "$pdf" ] && cp "$pdf" "$OUT_DIR/"
    continue
  fi
  [ -f "$md" ] || continue
  basename="$(basename "$md" .md)"
  tex="$REPO_DIR/$basename.tex"
  pdf="$REPO_DIR/$basename.pdf"

  # Regenerate .tex from .md with conference-style template
  echo "Generating $basename.tex ..."
  bash "$SCRIPT_DIR/md-to-tex.sh" "$md" "$tex"

  # Compile PDF (twice for cross-references)
  echo "Compiling $basename.pdf ..."
  (cd "$REPO_DIR" && pdflatex -interaction=nonstopmode "$tex" >/dev/null 2>&1; \
   pdflatex -interaction=nonstopmode "$tex" >/dev/null 2>&1) || true

  # Copy PDF to site output
  if [ -f "$pdf" ]; then
    cp "$pdf" "$OUT_DIR/$basename.pdf"
  else
    echo "WARNING: Failed to generate $basename.pdf"
  fi

  # Clean up auxiliary files
  rm -f "$REPO_DIR/$basename.aux" "$REPO_DIR/$basename.log" "$REPO_DIR/$basename.out" \
        "$REPO_DIR/$basename.toc" "$REPO_DIR/$basename.nav" "$REPO_DIR/$basename.snm"
done

# ---------- Render literature review (trailhead) ----------
# The review is a committed, hand-editable source file (literature-review.md) — the
# single source of truth for what publishes. The build only renders it; the Claude API
# is never called here. Refresh it locally with scripts/generate-review.py after adding
# a paper, then commit it. See the README "Literature Review" section.
REVIEW_SRC="$REPO_DIR/literature-review.md"
if [ -f "$REVIEW_SRC" ]; then
  # Non-fatal staleness check: warns (in the build log) if the corpus changed since
  # the committed review was last regenerated. Needs no API key.
  python3 "$SCRIPT_DIR/generate-review.py" --check || true

  echo "Rendering review.html from literature-review.md ..."
  # Drop the review-meta and review-body marker lines, then render (pandoc reads from
  # stdin). markdown-implicit_figures: render a lone image as a plain <img>, not a
  # <figure> with the alt text shown as a caption.
  if ! sed -e '/^<!-- review-meta:/d' -e '/^<!-- review-body:/d' "$REVIEW_SRC" | pandoc \
      --from markdown-implicit_figures \
      --to html5 \
      --template "$SCRIPT_DIR/review-template.html" \
      --lua-filter "$SCRIPT_DIR/runin.lua" \
      --variable nav-primer=1 \
      --variable "card:$(card_for review)" \
      --standalone \
      --wrap=none \
      -o "$OUT_DIR/review.html"; then
    echo "WARNING: review render failed; continuing without it"
    rm -f "$OUT_DIR/review.html"
  fi
else
  echo "No literature-review.md found; skipping review page (run scripts/generate-review.py)"
fi

# ---------- Build standalone pages (About, Fundraising, ...) ----------
# Each <name>.md in the repo root is rendered to <name>.html with the shared nav header.
for page_src in "$REPO_DIR"/about.md "$REPO_DIR"/fundraising.md; do
  [ -f "$page_src" ] || continue
  page_base="$(basename "$page_src" .md)"
  # Title for the <title> tag = first H1 (markdown formatting stripped)
  page_title="$(sed -n 's/^# *//p' "$page_src" | head -1 | sed 's/\*//g')"
  echo "Building $page_base.html ..."
  # Per-page social card if one exists (e.g. about-card.jpg); else the template
  # falls back to og-image.jpg.
  card_args=()
  [ -f "$REPO_DIR/${page_base}-card.jpg" ] && card_args=(--variable "ogimage:${page_base}-card.jpg")
  # markdown-implicit_figures: a lone masthead image renders as a plain <img>,
  # not a <figure> with the alt text shown as a caption.
  pandoc "$page_src" \
    --from markdown-implicit_figures \
    --to html5 \
    --template "$SCRIPT_DIR/page-template.html" \
    --lua-filter "$SCRIPT_DIR/runin.lua" \
    --variable "nav-$page_base=1" \
    --variable "card:$(card_for "$page_base")" \
    --standalone \
    --wrap=none \
    --metadata "title:$page_title" \
    ${card_args[@]+"${card_args[@]}"} \
    -o "$OUT_DIR/$page_base.html"
done

# ---------- Build index page ----------
echo "Building index.html ..."

# Collect papers and split into numbered (ICMI-NNN) and letter (ICMI-X) groups
numbered_papers=()
letter_papers=()
for md in "$REPO_DIR"/ICMI-*.md; do
  [ -f "$md" ] || continue
  bn="$(basename "$md" .md)"
  if [[ "$bn" =~ ^ICMI-[0-9] ]]; then
    numbered_papers+=("$md")
  else
    letter_papers+=("$md")
  fi
done

# Front matter of one paper, read by the same filter as its page: number, label, author, date, title (as HTML)
paper_fields() {
  pandoc "$1" --from markdown --to html5 --wrap=none --lua-filter "$SCRIPT_DIR/paper.lua" \
    --template <(printf '%s\n' '$number$' '$number-label$' '$author$' '$date$' '$title-html$') 2>/dev/null
}

# One entry in the list of papers: number in red small capitals, title, then author, date and PDF in muted type
build_paper_item() {
  local md="$1" basename fields number label author date title meta
  basename="$(basename "$md" .md)"
  fields="$(paper_fields "$md")"
  number="$(sed -n 1p <<<"$fields")"; label="$(sed -n 2p <<<"$fields")"
  author="$(sed -n 3p <<<"$fields")"; date="$(sed -n 4p <<<"$fields")"; title="$(sed -n 5p <<<"$fields")"
  meta="$author"; [ -n "$date" ] && meta+=" · $date"
  printf '      <li>\n        <span class="no">%s</span>\n        <div><div class="entry"><a href="%s.html">%s</a></div><div class="meta">%s · <a href="%s.pdf">PDF</a></div></div>\n      </li>\n' \
    "$label" "$basename" "$title" "$meta" "$basename"
}

NUMBERED_ITEMS=""
LETTER_ITEMS=""
# Numbered papers newest first; letter papers E, D, C, B, A
for (( i=${#numbered_papers[@]}-1; i>=0; i-- )); do
  NUMBERED_ITEMS+="$(build_paper_item "${numbered_papers[$i]}")"$'\n'
done
for (( i=${#letter_papers[@]}-1; i>=0; i-- )); do
  LETTER_ITEMS+="$(build_paper_item "${letter_papers[$i]}")"$'\n'
done

# The latest paper, for the opening screen
latest_args=()
if [ ${#numbered_papers[@]} -gt 0 ]; then
  latest_md="${numbered_papers[${#numbered_papers[@]}-1]}"
  latest_fields="$(paper_fields "$latest_md")"
  latest_args=(--variable "latest-href=$(basename "$latest_md" .md).html"
               --variable "latest-no=$(sed -n 2p <<<"$latest_fields")"
               --variable "latest-title=$(sed -n 5p <<<"$latest_fields")")
fi

pandoc --from markdown --to html5 --template "$SCRIPT_DIR/index-template.html" \
  --variable nav-papers=1 \
  --variable "card:$(card_for index)" \
  --variable "numbered=$NUMBERED_ITEMS" \
  --variable "lettered=$LETTER_ITEMS" \
  ${latest_args[@]+"${latest_args[@]}"} \
  -o "$OUT_DIR/index.html" < /dev/null

# ---------- Cross-link bibliography entries ----------
echo "Cross-linking bibliography references ..."
python3 "$SCRIPT_DIR/crosslink-bibliography.py" "$OUT_DIR"

# Copy favicon files
for fav in "$REPO_DIR"/favicon*.png; do
  [ -f "$fav" ] && cp "$fav" "$OUT_DIR/"
done

# Copy image assets referenced by papers
for img in "$REPO_DIR"/*.png "$REPO_DIR"/*.jpg "$REPO_DIR"/*.svg; do
  [ -f "$img" ] && [[ "$(basename "$img")" != favicon* ]] && cp "$img" "$OUT_DIR/"
done

# Copy CNAME if it exists
if [ -f "$REPO_DIR/CNAME" ]; then
  cp "$REPO_DIR/CNAME" "$OUT_DIR/CNAME"
fi

echo "Site built in $OUT_DIR/"
