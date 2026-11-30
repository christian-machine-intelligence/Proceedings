#!/usr/bin/env python3
"""Render the 1200x630 social (Open Graph) cards in the ICMI house style.

Each card is the Proceedings lockup (the quarter mark, "Proceedings", and the italic line "of the
Institute for a Christian Machine Intelligence"), large and centred on linen. The homepage card is the
lockup alone; a paper's card adds its number and title, and a page's card its name, in one quiet line
under a hairline. Cards are drawn with headless Chrome from the
site's own stylesheet and fonts, so run this after assets/ (and the licensed Doves Type) are in the site:

    python3 scripts/make-cards.py _site

It writes _site/cards/<name>.png: index, about, fundraising, review, and one per paper (ICMI-*.png).
With no Chrome it prints a note and exits 0; the pages then fall back to the committed *-card.jpg images.
Set CHROME=/path/to/chrome to choose the browser.
"""
import glob, html, os, pathlib, platform, shutil, subprocess, sys, tempfile

REPO = pathlib.Path(__file__).resolve().parent.parent
W, H = 1200, 630

# (name, statement, sub-line): the pages' own copy, from the earlier cards
PAGES = [                     # (name, the line under the lockup; empty for the lockup alone)
    ("index", ""),
    ("about", "About the Institute"),
    ("review", "A Primer on the Proceedings"),
    ("fundraising", "Support the Institute"),
]

home = os.path.expanduser
CANDIDATES = [os.environ.get("CHROME", "")]
CANDIDATES += sorted(glob.glob(home("~/.cache/puppeteer/chrome-headless-shell/*/*/chrome-headless-shell")), reverse=True)
CANDIDATES += ["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
               "/Applications/Chromium.app/Contents/MacOS/Chromium",
               shutil.which("google-chrome") or "", shutil.which("google-chrome-stable") or "",
               shutil.which("chromium") or "", shutil.which("chromium-browser") or ""]

PAGE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<link rel="stylesheet" href="../assets/site.css">
<style>
  html, body {{ margin: 0; width: {W}px; height: {H}px; overflow: hidden; background: var(--linen); }}
  .card {{ width: {W}px; height: {H}px; display: flex; flex-direction: column; align-items: center; justify-content: center; }}
  /* the paper-series lockup at 2.8 times the kit's size: quarter mark 124, gap a third of it, name 90/100 */
  .lk {{ display: flex; align-items: center; }}
  .lk img {{ width: 124px; height: 124px; margin-right: 41px; flex-shrink: 0; }}
  .lk .nm {{ display: block; font-family: var(--f-head); font-size: 90px; line-height: 100px; }}
  .lk .sub {{ display: block; font-family: var(--f-text); font-style: italic; font-size: 41px; line-height: 52px; }}
  .line {{ margin-top: 56px; padding-top: 28px; border-top: 1px solid var(--rule); width: 1000px; text-align: center;
          font-family: var(--f-head); font-size: 30px; line-height: 40px; color: var(--thread);
          display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; }}
  .line .no {{ color: var(--scarlet); font-feature-settings: "c2sc", "smcp"; letter-spacing: .08em; font-family: var(--f-text); }}
</style></head>
<body>
<section class="card">
  <div class="lk"><img src="../assets/marks/mark-quarter-light.svg" alt="">
    <span><span class="nm">Proceedings</span><span class="sub">of the Institute for a Christian Machine Intelligence</span></span></div>
  {body}
</section>
<script>
  // keep the lockup inside the card's margins, whatever the faces measure
  document.fonts.ready.then(() => {{
    const lk = document.querySelector('.lk'), max = {W} - 160;
    if (lk.scrollWidth > max) lk.style.transform = `scale(${{max / lk.scrollWidth}})`;
  }});
</script>
</body></html>
"""


def browsers():
    return [c for c in dict.fromkeys(CANDIDATES) if c and os.path.exists(c)]


def shoot(chrome, src, png):
    args = [chrome] + ([] if "headless-shell" in chrome else ["--headless=new"]) + [
        "--disable-gpu", "--hide-scrollbars", "--no-first-run", "--no-default-browser-check",
        "--allow-file-access-from-files", "--run-all-compositor-stages-before-draw",
        f"--user-data-dir={tempfile.mkdtemp(prefix='icmi-cards-')}",
        f"--window-size={W},{H}", "--force-device-scale-factor=1", "--virtual-time-budget=8000",
        f"--screenshot={png}", src.as_uri()]
    if platform.system() == "Linux":
        args.insert(1, "--no-sandbox")          # GitHub's Ubuntu runners block Chrome's user-namespace sandbox
    r = subprocess.run(args, capture_output=True, text=True, timeout=90)
    return r.returncode == 0 and png.exists() and png.stat().st_size > 10_000


def paper_fields(md):
    tpl = "$number$\n$number-label$\n$author$\n$date$\n$title-html$\n"
    with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False) as t:
        t.write(tpl)
    try:
        out = subprocess.run(["pandoc", str(md), "--from", "markdown", "--to", "html5", "--wrap=none",
                              "--lua-filter", str(REPO / "scripts" / "paper.lua"), "--template", t.name],
                             capture_output=True, text=True).stdout.split("\n")
    finally:
        os.unlink(t.name)
    return (out + [""] * 5)[:5]


def main():
    site = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else REPO / "_site").resolve()
    found = browsers()
    if not found:
        print("NOTE: no Chrome found; skipping social cards (pages fall back to the committed *-card.jpg)")
        return
    chrome = found[0]
    stage, out = site / ".cards", site / "cards"
    stage.mkdir(exist_ok=True); out.mkdir(exist_ok=True)

    jobs = []
    for name, line in PAGES:
        jobs.append((name, f'<p class="line">{html.escape(line)}</p>' if line else ""))
    for md in sorted(REPO.glob("ICMI-*.md")):
        number, label, author, date, title = paper_fields(md)
        jobs.append((md.stem, f'<p class="line"><span class="no">{html.escape(label)}</span> · {title}</p>'))

    made = failed = 0
    for name, body in jobs:
        src = stage / f"{name}.html"
        src.write_text(PAGE.format(W=W, H=H, body=body), encoding="utf-8")
        if shoot(chrome, src, out / f"{name}.png"):
            made += 1
        else:
            failed += 1
            (out / f"{name}.png").unlink(missing_ok=True)
            print(f"WARNING: card for {name} did not render")
    shutil.rmtree(stage, ignore_errors=True)
    print(f"Social cards: {made} made, {failed} failed, in {out}")


if __name__ == "__main__":
    main()
