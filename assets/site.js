/* ICMI Proceedings: page behaviour shared by every page.
   1. Tables: wrap each in a scroller, right-align columns of figures.
   2. Papers: build the outline from the h2s (in the side rail on wide screens, after the abstract otherwise).
   3. Load the faces, then field.js, and have it draw each field as a still: the finished cross, no motion.
      field.js is the Institute's own code, kept verbatim; it draws the finished cross at once when the reader
      asks for reduced motion, so we answer that query "yes" while it loads, then restore matchMedia. */
(() => {
  const here = document.currentScript.src.replace(/[^/]*$/, "");

  // ---------- tables of figures
  const NUM = /^[\s(+−–-]*[$€£]?[\d.,]+\s*(%|pp|×|x|[kKMB])?\)?\s*([*†‡]+)?$/;
  document.querySelectorAll(".reading table").forEach(t => {
    if (!t.parentElement.classList.contains("table-scroll")) {
      const w = document.createElement("div"); w.className = "table-scroll";
      t.parentNode.insertBefore(w, t); w.appendChild(t);
    }
    const rows = [...t.rows], cols = Math.max(0, ...rows.map(r => r.cells.length));
    for (let c = 0; c < cols; c++) {
      const body = rows.filter(r => r.parentElement.tagName !== "THEAD").map(r => r.cells[c]).filter(Boolean);
      const filled = body.filter(td => td.textContent.trim() !== "" && td.textContent.trim() !== "—");
      if (filled.length && filled.every(td => NUM.test(td.textContent.trim())))
        rows.forEach(r => r.cells[c] && r.cells[c].classList.add("num"));
    }
  });

  // ---------- the outline of a paper
  const main = document.querySelector(".reading[data-outline]");
  if (main) {
    const hs = [...main.querySelectorAll("h2[id]")];
    if (hs.length >= 2) {
      const nav = document.createElement("nav");
      nav.className = "outline"; nav.setAttribute("aria-label", "Outline");
      nav.innerHTML = '<span class="label">Contents</span><ol></ol>';
      const ol = nav.querySelector("ol");
      hs.forEach(h => {
        const li = document.createElement("li"), a = document.createElement("a");
        a.href = "#" + h.id; a.textContent = h.textContent.replace(/^\s*[\dA-Z]+\.\s*/, "");
        li.appendChild(a); ol.appendChild(li);
      });
      const rail = document.querySelector(".paper-layout > aside"), wide = matchMedia("(min-width: 1100px)");
      const abstract = main.querySelector(".abstract");
      const place = () => {
        if (wide.matches && rail) rail.appendChild(nav);
        else if (abstract) abstract.after(nav);
        else main.prepend(nav);
      };
      place(); wide.addEventListener("change", place);
    }
  }

  // ---------- faces, then the field
  const faces = ["18px 'Doves Text'", "18px 'Doves Headline'", "italic 18px 'Doves Text'", "italic 18px 'Doves Headline'"];
  Promise.all(faces.map(f => document.fonts.load(f))).catch(() => {}).finally(() => {
    const real = window.matchMedia;
    window.matchMedia = q => /prefers-reduced-motion:\s*reduce/.test(q)
      ? { matches: true, media: q, onchange: null, addListener() {}, removeListener() {}, addEventListener() {}, removeEventListener() {}, dispatchEvent() { return false; } }
      : real.call(window, q);
    const s = document.createElement("script"); s.src = here + "field.js";
    s.onload = s.onerror = () => { window.matchMedia = real; };
    document.body.appendChild(s);
  });
})();
