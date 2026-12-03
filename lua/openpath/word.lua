-- The path under a click, in a line of a pane: a plain word as a compiler or
-- `ls` prints one, or a name with spaces in it when the text marks where it
-- starts and ends. Plain Lua, so test/word.lua runs it without ranma.

local M = {}

-- Characters a path is made of, as a compiler or `ls` prints one.
local PATHCHAR = "^[%w%._%-/~+@,=]$"

-- Lua's %w is ASCII, so a name such as "Reunião.txt" or "写真.png" would
-- end at its first accent. Any character past ASCII is a path character
-- except what a terminal draws around text: the no-break space, guillemets,
-- typographic quotes and dashes and the ellipsis (General Punctuation), box
-- drawing and blocks (a TUI's borders, Claude Code's among them), and CJK
-- punctuation.
local function wide_pathchar(c)
  local cp = utf8.codepoint(c)
  if cp < 0x80 then return false end
  return not (cp == 0xA0 or cp == 0xAB or cp == 0xBB or cp >= 0x2000 and cp <= 0x206F
    or cp >= 0x2500 and cp <= 0x259F or cp >= 0x3000 and cp <= 0x303F or cp == 0xFEFF)
end

local function pathchar(c)
  if c:match(PATHCHAR) then return true end
  return #c > 1 and utf8.len(c) == 1 and wide_pathchar(c)
end

-- How many cells a character takes: the wide ranges a terminal draws two
-- cells wide (CJK, Hangul, fullwidth forms, emoji), combining marks none.
-- The same table as winpath.lua's.
local function cells(cp)
  if cp >= 0x300 and cp <= 0x36F or cp >= 0x200B and cp <= 0x200F or cp >= 0xFE00 and cp <= 0xFE0F then
    return 0
  end
  if cp >= 0x1100 and cp <= 0x115F or cp >= 0x2E80 and cp <= 0x303E or cp >= 0x3041 and cp <= 0xA4CF
    or cp >= 0xAC00 and cp <= 0xD7A3 or cp >= 0xF900 and cp <= 0xFAFF or cp >= 0xFE30 and cp <= 0xFE4F
    or cp >= 0xFF00 and cp <= 0xFF60 or cp >= 0xFFE0 and cp <= 0xFFE6 or cp >= 0x1F300 and cp <= 0x1F64F
    or cp >= 0x1F900 and cp <= 0x1F9FF or cp >= 0x20000 and cp <= 0x3FFFD then
    return 2
  end
  return 1
end

-- `text` as a list of characters, and the index of the one that covers cell
-- `col` (0-based), or nil past the end. Cells, not bytes: a Japanese name
-- before the click would otherwise move it.
local function split(text, col)
  local chars, k, x = {}, nil, 0
  if not utf8.len(text) then
    -- Not UTF-8: one byte, one cell.
    for i = 1, #text do chars[i] = text:sub(i, i) end
    return chars, (col < #text) and col + 1 or nil
  end
  for _, cp in utf8.codes(text) do
    chars[#chars + 1] = utf8.char(cp)
    local w = cells(cp)
    if not k and x + math.max(w, 1) > col then k = #chars end
    x = x + w
  end
  return chars, k
end

-- A path, then the line a compiler prints after it: `:12` or `:12:5`.
local function split_line(s)
  local p, l = s:match("^(.-):(%d+):%d+$")
  if not p then p, l = s:match("^(.-):(%d+)$") end
  return p or s, l and tonumber(l)
end

function M.resolve(path, cwd, home)
  if path:sub(1, 2) == "~/" or path == "~" then return home .. path:sub(2) end
  if path:sub(1, 1) == "/" then return path end
  return (cwd or home) .. "/" .. path
end

-- The text between the marks around character `k`, or nil when it is not
-- inside a pair. Backticks pair up in order along the line, as Markdown's
-- code spans do, so a click between two spans is outside both. Quotes do
-- not: an apostrophe (`doesn't`) would put every pair after it off by one,
-- so a quote takes the nearest one of its kind on each side.
local function between(chars, k, mark)
  if chars[k] == mark then return nil end
  local open
  if mark == "`" then
    for i = 1, k - 1 do
      if chars[i] == "`" then open = (open == nil) and i or nil end
    end
  else
    for i = k - 1, 1, -1 do
      if chars[i] == mark then open = i break end
    end
  end
  if not open then return nil end
  for i = k + 1, #chars do
    if chars[i] == mark then
      local s = table.concat(chars, "", open + 1, i - 1):match("^%s*(.-)%s*$")
      return s ~= "" and s or nil
    end
  end
  return nil
end

-- The plain word around character `k`. `\ ` (a space escaped as a shell
-- prints one, `HR\ Import.zip`) is part of it, and comes back a space.
local function word(chars, k)
  local function part(i)
    local c = chars[i]
    if not c then return false end
    if pathchar(c) or c == ":" then return true end
    if c == "\\" then return chars[i + 1] == " " end
    if c == " " then return chars[i - 1] == "\\" end
    return false
  end
  if not part(k) then return nil end
  local a, b = k, k
  while a > 1 and part(a - 1) do a = a - 1 end
  while b < #chars and part(b + 1) do b = b + 1 end
  local w = table.concat(chars, "", a, b):gsub("\\ ", " ")
  return (w:gsub("^[:,]+", ""):gsub("[.,:;]+$", "")), a, b
end

-- How many words on each side of the click an unmarked name with spaces may
-- reach. A click tries at most (SPAN + 1)^2 names, each one stat.
local SPAN = 8

-- The names with spaces that could be under the click when nothing marks
-- where one starts and ends, as when Markdown is drawn without its backticks
-- (Claude Code does that to `code`): the word under it joined with its
-- neighbours across single spaces, longest first. Two spaces in a row are a
-- gap between columns, not part of a name, and stop the reach.
local function spans(chars, k)
  local _, a, b = word(chars, k)
  if not a then return {} end
  local function start_of(j)
    while j > 1 and word(chars, j - 1) and chars[j - 1] ~= " " do j = j - 1 end
    return j
  end
  local starts, ends = { a }, { b }
  local i = a
  while #starts <= SPAN and i > 2 and chars[i - 1] == " " and chars[i - 2] ~= " " and word(chars, i - 2) do
    i = start_of(i - 2)
    starts[#starts + 1] = i
  end
  i = b
  while #ends <= SPAN and chars[i + 1] == " " and chars[i + 2] and chars[i + 2] ~= " " and word(chars, i + 2) do
    local _, _, e = word(chars, i + 2)
    i = e
    ends[#ends + 1] = i
  end
  local out = {}
  for _, x in ipairs(starts) do
    for _, y in ipairs(ends) do
      if x ~= a or y ~= b then
        local s = table.concat(chars, "", x, y):gsub("^[:,]+", ""):gsub("[.,:;]+$", "")
        out[#out + 1] = { s = s, len = y - x }
      end
    end
  end
  table.sort(out, function(p, q) return p.len > q.len end)
  return out
end

-- The path under cell `col` (0-based) of `text` that names something that
-- exists: `path, kind, line`, or nil. A name with spaces in it is found
-- whole when it sits between backticks or quotes (`doc/HR Import.zip`), or
-- with its spaces escaped; tried before the plain word, and kept only when
-- it exists. Unmarked, the words around the click joined across single
-- spaces are tried next, longest first, and the first that exists wins. `opts`: `cwd` and `home` resolve a relative path, `kind` says
-- what is at one (winpath's, for tests a stand-in).
function M.at(text, col, opts)
  local chars, k = split(text, col)
  if not k then return nil end
  local function try(s)
    if not s or s == "" then return nil end
    for _, cand in ipairs { { s }, { split_line(s) } } do
      if cand[1] ~= "" then
        local path = M.resolve(cand[1], opts.cwd, opts.home)
        local what = opts.kind(path)
        if what then return path, what, cand[2] end
      end
    end
    return nil
  end
  for _, mark in ipairs { "`", '"', "'" } do
    local path, what, line = try(between(chars, k, mark))
    if path then return path, what, line end
  end
  for _, cand in ipairs(spans(chars, k)) do
    local path, what, line = try(cand.s)
    if path then return path, what, line end
  end
  return try((word(chars, k)))
end

return M
