#!/usr/bin/env python3
"""Render the 1200x630 social (Open Graph) cards in the ICMI house style.

Each card is a field of strokes with the finished cross, sewn from the paper's number (field.js, the
Institute's own code), and the type in a window cleared beside it: a paper's number, title and byline,
or a page's statement; the Proceedings lockup below. Cards are drawn with headless Chrome from the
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
PAGES = [
    ("index", "We take the alignment problem to be, at root, a theological one.",
     "Working papers exploring the intersection of Christian theology and artificial intelligence."),
    ("about", "A Christian approach to AI alignment",
     "Towards an alternative toolkit, built from Christian first principles."),
    ("review", "A Primer on Christian Machine Intelligence",
     "A plain-language tour of ICMI research to date."),
    ("fundraising", "Support the Institute",
     "Help fund an independent, Christian alignment lab."),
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
  html, body {{ margin: 0; width: {W}px; height: {H}px; overflow: hidden; }}
  .card {{ position: relative; width: {W}px; height: {H}px; background: var(--linen); overflow: hidden; }}
  .card > canvas {{ position: absolute; inset: 0; width: 100%; height: 100%; }}
  .win {{ position: absolute; left: 80px; top: 72px; width: 600px; height: 486px; display: flex; flex-direction: column; justify-content: space-between; }}
  .fit {{ overflow: hidden; }}
  .label {{ color: var(--muted); font-size: 20px; line-height: 24px; }}
  .label .no {{ color: var(--scarlet); }}
  .title {{ font-family: var(--f-head); font-size: 54px; line-height: 60px; margin-top: 20px; }}
  .byline {{ font-size: 22px; line-height: 30px; color: var(--muted); margin-top: 20px; }}
  .statement {{ font-size: 60px; line-height: 64px; max-width: none; }}
  .sub {{ font-size: 26px; line-height: 36px; margin-top: 24px; }}
  .series .nm {{ font-size: 34px; }} .series .sub {{ margin-top: 2px; font-size: 19px; line-height: 24px; }}
</style></head>
<body>
<section class="card" data-sew data-n="{n}" data-cell-max="16">
  <canvas aria-hidden="true"></canvas>
  <div class="win hero-window" data-clear>
    <div class="fit">{body}</div>
    <span class="series"><img src="../assets/marks/mark-quarter-44-light.svg" width="44" height="44" alt="">
      <span><span class="nm">Proceedings</span><span class="sub"><i>of the</i> Institute for a Christian Machine Intelligence</span></span></span>
  </div>
</section>
<script>
  // shrink the headline until the type fits its window, then sew the field around it
  const fonts = ["54px 'Doves Headline'", "20px 'Doves Text'", "italic 20px 'Doves Text'"];
  Promise.all(fonts.map(f => document.fonts.load(f))).catch(() => {{}}).finally(() => {{
    const fit = document.querySelector('.fit'), big = fit.querySelector('.title, .statement');
    const room = () => document.querySelector('.win').clientHeight - document.querySelector('.series').offsetHeight - 24;
    let px = parseFloat(getComputedStyle(big).fontSize);
    while (fit.scrollHeight > room() && px > 30) {{ px -= 2; big.style.fontSize = px + 'px'; big.style.lineHeight = Math.round(px * 1.12) + 'px'; }}
    const s = document.createElement('script'); s.src = '../assets/field.js'; document.body.appendChild(s);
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
        f"--screenshot={png}", src.as_uri() + "?t=12"]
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
    for name, statement, sub in PAGES:
        body = f'<p class="statement">{html.escape(statement)}</p><p class="sub">{html.escape(sub)}</p>'
        jobs.append((name, "", body))
    for md in sorted(REPO.glob("ICMI-*.md")):
        number, label, author, date, title = paper_fields(md)
        byline = html.escape(author) + (f" · {html.escape(date)}" if date else "")
        body = (f'<p class="label">Working paper <span class="no">{html.escape(label)}</span></p>'
                f'<p class="title">{title}</p><p class="byline">{byline}</p>')
        jobs.append((md.stem, number, body))

    made = failed = 0
    for name, n, body in jobs:
        src = stage / f"{name}.html"
        src.write_text(PAGE.format(W=W, H=H, n=html.escape(n), body=body), encoding="utf-8")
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
