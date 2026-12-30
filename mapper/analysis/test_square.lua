-- Diagonals of loops run at a true 45 however the rooms are numbered (eqw_square_rings), and a square
-- of rooms joined on the slant stays tight (grid.lua): `cross` = its own crossed diagonals, `len` the
-- most all exits may add up to.
-- The walk's order follows the numbers, so one numbering proves nothing.
-- Run from mapper/:  luajit analysis/test_square.lua
local TMP = (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp") .. "/elro_test_square.txt"
local fails = 0

local function renumber(name, seed)
  local ids, text = {}, {}
  for l in io.lines("analysis/maps/" .. name .. ".txt") do
    text[#text + 1] = l
    local id = l:match("^%s+(%d+) %(")
    if id then ids[#ids + 1] = id end
  end
  local new = {}
  for i, id in ipairs(ids) do new[i] = id end
  for i = #new, 2, -1 do
    seed = (seed * 16807) % 2147483647
    local j = seed % i + 1
    new[i], new[j] = new[j], new[i]
  end
  local to = {}
  for i, id in ipairs(ids) do to[id] = new[i] end
  local f = assert(io.open(TMP, "wb"))
  for _, l in ipairs(text) do
    l = l:gsub("^(%s+)(%d+)( %()", function(a, id, b) return a .. to[id] .. b end)
    f:write((l:gsub("%->(%d+)", function(id) return "->" .. to[id] end)), "\n")
  end
  f:close()
end

local LAYOUTS = { { "kite", 8 }, { "hill", 8 }, { "yard", 24 }, { "market", 24, cross = 6, len = 90 } }
local total = 0
for _, l in ipairs(LAYOUTS) do
  local name = l[1]
  for seed = 1, l[2] do
    total = total + 1
    renumber(name, seed * 7919)
    local p = io.popen('luajit analysis/test_dump_layout.lua "' .. TMP .. '" -')
    local out = p:read("*a")
    p:close()
    local line = out:match("collide=[^|]*") or "no layout"
    local len = tonumber(out:match("| len=(%d+)")) or math.huge
    if not line:match("^collide=0 lie=0 cross=" .. (l.cross or 0) .. " room%-on%-edge=0 skew%-diag=0") or len > (l.len or math.huge) then
      fails = fails + 1
      print("FAIL " .. name .. " numbering " .. seed .. ": " .. line .. "len=" .. len)
    end
  end
end
os.remove(TMP)
print(fails == 0 and "ok   all diagonals true in " .. total .. " layouts" or fails .. " of " .. total .. " layouts wrong")
os.exit(fails == 0 and 0 or 1)
