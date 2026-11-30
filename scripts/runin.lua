-- ICMI house style: a paragraph that opens with a bold lead ending in a full stop ("**Abstract.** ...")
-- becomes a run-in passage: a red pilcrow and the lead in spaced capitals (brand book, p. 13).
-- In list items the lead keeps its capitals but takes no pilcrow.
local stringify = pandoc.utils.stringify

local function runin(blk, pilcrow)
  local first = blk.content[1]
  if not first or first.t ~= "Strong" then return nil end
  local lead = stringify(first)
  if #lead > 90 or not lead:match("%.$") then return nil end
  local out = pandoc.List()
  if pilcrow then out:insert(pandoc.Span({ pandoc.Str("¶") }, { class = "pilcrow" })) end
  out:insert(pandoc.Span(first.content, { class = "runin" }))
  for i = 2, #blk.content do out:insert(blk.content[i]) end
  blk.content = out
  return blk
end

function Para(p) return runin(p, true) end
function Plain(p) return runin(p, false) end
