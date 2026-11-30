-- Lifts a working paper's front matter out of its body and into template variables, so the page can set it
-- in the paper's own field:
--   # Title                                   -> title-html
--   **ICMI Working Paper No. 29** / ... A     -> number ("29" / "A")
--   **Author:** Name, Institute for a ...     -> author (the Institute's name dropped: the page carries it)
--   **Date:** September 6, 2026              -> date
--   **Code & Data:** [label](url)             -> code-url
-- The abstract (from the first rule to the next) is wrapped in <div class="abstract">.
-- Anything before the title (an editorial notice) stays at the head of the body.
local stringify = pandoc.utils.stringify
local INSTITUTE = ",%s*Institute for a Christian Machine Intelligence%s*$"

local function trim_inlines(xs)
  while #xs > 0 and (xs[1].t == "Space" or xs[1].t == "SoftBreak") do xs:remove(1) end
  while #xs > 0 and (xs[#xs].t == "Space" or xs[#xs].t == "SoftBreak") do xs:remove(#xs) end
  return xs
end

-- split a paragraph's inlines into lines at soft and hard breaks
local function lines(inlines)
  local out, cur = {}, pandoc.List()
  for _, x in ipairs(inlines) do
    if x.t == "SoftBreak" or x.t == "LineBreak" then out[#out + 1] = cur; cur = pandoc.List()
    else cur:insert(x) end
  end
  out[#out + 1] = cur
  return out
end

function Pandoc(doc)
  local meta, body = doc.meta, pandoc.List()
  local state = "pre"     -- pre -> front (after the H1) -> abstract (after the first rule) -> body
  local abstract = pandoc.List()
  for _, b in ipairs(doc.blocks) do
    if state == "pre" then
      if b.t == "Header" and b.level == 1 then
        meta["title-html"] = pandoc.MetaInlines(b.content); state = "front"
      else body:insert(b) end
    elseif state == "front" then
      if b.t == "HorizontalRule" then state = "abstract"
      elseif b.t == "Para" then
        for _, ln in ipairs(lines(b.content)) do
          local s = ln[1]
          if s and s.t == "Strong" then
            local key = stringify(s)
            local rest = trim_inlines(pandoc.List({ table.unpack(ln, 2) }))
            local num = key:match("^ICMI Working Paper No%.[^%d]*(%d+)") or key:match("^ICMI Working Paper ([A-Z])%s*$")
            if num then meta["number"] = num
              if num:match("^%d+$") then meta["number-label"] = "No. " .. num else meta["number-label"] = num end
            elseif key == "Author:" then
              local a = stringify(rest):gsub(INSTITUTE, "")
              meta["author"] = a
            elseif key == "Date:" then meta["date"] = stringify(rest)
            elseif key:match("^Code") then
              for _, x in ipairs(rest) do if x.t == "Link" then meta["code-url"] = x.target; break end end
            else body:insert(pandoc.Para(ln)) end
          elseif #ln > 0 then body:insert(pandoc.Para(ln)) end
        end
      else body:insert(b) end
    elseif state == "abstract" then
      if b.t == "HorizontalRule" then
        body:insert(pandoc.Div(abstract, { class = "abstract" })); state = "body"
      else abstract:insert(b) end
    else body:insert(b) end
  end
  if state == "abstract" then body:extend(abstract) end   -- no closing rule: leave it as body
  doc.blocks = body
  return doc
end
