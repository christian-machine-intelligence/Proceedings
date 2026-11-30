-- Lifts a working paper's front matter out of its body and into template variables, so the page can set it
-- in the paper's own field:
--   # Title                                   -> title-html
--   **ICMI Working Paper No. 29** / ... A     -> number ("29" / "A")
--   **Author:** Name, Institute for a ...     -> author (the Institute's name dropped: the page carries it)
--   **Date:** September 6, 2026              -> date
--   **Code & Data:** [label](url)             -> code-url
-- The abstract is found in either of the two forms the papers use (a "**Abstract.**" lead, or an "## Abstract"
-- heading) and set the same way: <div class="abstract"> with its own heading, its paragraphs running to the next
-- rule or heading. Rules around the front matter and the abstract are dropped; epigraphs stay where they are.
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

local function is_abstract_head(b)
  return b.t == "Header" and stringify(b):lower():gsub("[%s%.:]+$", "") == "abstract"
end
local function is_abstract_lead(b)
  return b.t == "Para" and b.content[1] and b.content[1].t == "Strong"
    and stringify(b.content[1]):lower():match("^abstract[%.:]?$") ~= nil
end

function Pandoc(doc)
  local meta, pre, rest = doc.meta, pandoc.List(), pandoc.List()
  local state = "pre"     -- pre -> front (after the H1) -> rest
  for _, b in ipairs(doc.blocks) do
    if state == "pre" then
      if b.t == "Header" and b.level == 1 then
        meta["title-html"] = pandoc.MetaInlines(b.content); state = "front"
      else pre:insert(b) end
    elseif state == "front" then
      if b.t == "HorizontalRule" then state = "rest"
      elseif b.t == "Para" then
        for _, ln in ipairs(lines(b.content)) do
          local s = ln[1]
          if s and s.t == "Strong" then
            local key = stringify(s)
            local tail = trim_inlines(pandoc.List({ table.unpack(ln, 2) }))
            local num = key:match("^ICMI Working Paper No%.[^%d]*(%d+)") or key:match("^ICMI Working Paper ([A-Z])%s*$")
            if num then meta["number"] = num
              if num:match("^%d+$") then meta["number-label"] = "No. " .. num else meta["number-label"] = num end
            elseif key == "Author:" then
              meta["author"] = (stringify(tail):gsub(INSTITUTE, ""))
            elseif key == "Date:" then meta["date"] = stringify(tail)
            elseif key:match("^Code") then
              for _, x in ipairs(tail) do if x.t == "Link" then meta["code-url"] = x.target; break end end
            else pre:insert(pandoc.Para(ln)) end
          elseif #ln > 0 then pre:insert(pandoc.Para(ln)) end
        end
      else pre:insert(b) end
    else rest:insert(b) end
  end

  -- find the abstract among the opening blocks (before the first numbered section)
  local body, i, found = pandoc.List(), 1, false
  while i <= #rest do
    local b = rest[i]
    if not found and (is_abstract_head(b) or is_abstract_lead(b)) then
      found = true
      local paras = pandoc.List()
      if is_abstract_lead(b) then
        local inl = trim_inlines(pandoc.List({ table.unpack(b.content, 2) }))
        paras:insert(pandoc.Para(inl))
      end
      i = i + 1
      while i <= #rest and rest[i].t ~= "HorizontalRule" and rest[i].t ~= "Header" do paras:insert(rest[i]); i = i + 1 end
      if i <= #rest and rest[i].t == "HorizontalRule" then i = i + 1 end
      -- raw, so pandoc neither gives it an id (it stays out of the outline) nor turns the div into a <section>
      local head = pandoc.RawBlock("html", '<h2 class="abstract-head">Abstract</h2>')
      local div = pandoc.Div({ head }, { class = "abstract" })
      div.content:extend(paras)
      body:insert(div)
    elseif not found and b.t == "HorizontalRule" then
      i = i + 1                                   -- rules between the front matter, epigraphs and abstract
    else
      if b.t == "Header" and b.level <= 2 then found = true end   -- past the opening: stop looking
      body:insert(b); i = i + 1
    end
  end
  pre:extend(body)
  doc.blocks = pre
  return doc
end
