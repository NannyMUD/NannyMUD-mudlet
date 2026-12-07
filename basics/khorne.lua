-- khorne.lua: Khorne's guild pane (rank, ratio, guild experience on a gauge, sacrifices, bite,
-- armour, powers, daemon) and their lines on the vitals strip; bite ready under the foe.

NannyBasics = NannyBasics or {}
local N = NannyBasics

local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function commas(n) return N.commas and N.commas(n) or tostring(n) end
local GREY, H = "color:#9a93b0;", "color:#e0b64a; font-weight:bold;"
local ON, OFF = "color:#70c070; font-weight:bold;", "color:#555555;"

local function lit(name, on) return "<span style='" .. (on and ON or OFF) .. "'>" .. name .. "</span>" end
local function flag(x) return tonumber(x) == 1 or x == true end

function N.kh_ratio_html(g)
  if (g.ratio or "") == "" then return nil end
  return "<span style='color:#e05a4a; font-weight:bold;'>" .. esc(g.ratio) .. "</span>"
end

-- Where each rank ends, learned when the rank's 'next' is seen and kept for everyone: a rank
-- starts where the one below it ended, so the gauge fills within the rank once that is known.
N.khEnds = N.khEnds or nil
local function ends_file() return getMudletHomeDir() .. "/nanny_khorne_ranks.txt" end
local function load_ends()
  if N.khEnds then return N.khEnds end
  N.khEnds = {}
  local fh = io.open(ends_file(), "r")
  if fh then
    for l in fh:lines() do
      local r, e = l:match("^(%d+)%s+(%d+)$")
      if r then N.khEnds[tonumber(r)] = tonumber(e) end
    end
    fh:close()
  end
  return N.khEnds
end
local function learn_end(rank, e)
  local t = load_ends()
  if t[rank] == e then return end
  t[rank] = e
  local fh = io.open(ends_file(), "w")
  if not fh then return end
  local ks = {}
  for k in pairs(t) do ks[#ks + 1] = k end
  table.sort(ks)
  for _, k in ipairs(ks) do fh:write(k, " ", t[k], "\n") end
  fh:close()
end

-- cur, max and the words for the guild experience gauge
function N.kh_progress(g)
  local pts, nx, rank = tonumber(g.points), tonumber(g.next), tonumber(g.rank)
  if not (pts and nx) then return nil end
  if rank then learn_end(rank, pts + nx) end
  local base = rank and load_ends()[rank - 1] or 0
  if base > pts then base = 0 end
  return pts - base, math.max(pts + nx - base, 1),
    "GXP " .. commas(pts) .. "  ·  " .. commas(nx) .. " to rank " .. (rank and (rank + 1) or "?")
end

-- sacrifices since the first message this session
function N.kh_sac_session(g)
  local s = tonumber(g.sacrifices)
  if not s then return nil end
  if not N.khSac0 then N.khSac0 = s end
  return s - N.khSac0
end

-- the strip's middle column: rank and ratio; sacrifices
function N.kh_strip_lines(g)
  local lines = {}
  local ratio = N.kh_ratio_html(g)
  lines[1] = "<b>Khorne</b> <span style='" .. GREY .. "'>&#183; rank " .. esc(g.rank or "?") .. "</span>"
    .. (ratio and (" &#183; " .. ratio) or "")
  local sac = tonumber(g.sacrifices)
  if sac then
    local n = N.kh_sac_session(g) or 0
    lines[2] = "<span style='" .. GREY .. "'>sacrifices</span> <b>+" .. commas(n) .. "</b> "
      .. "<span style='" .. GREY .. "'>this session &#183; " .. commas(sac) .. " in all</span>"
  end
  return lines
end

-- under the foe, at the right of the session row
function N.kh_bite_html(g)
  if g.bite_ready == nil then return nil end
  return flag(g.bite_ready) and "<span style='color:#70c070;'>bite ready</span>"
    or "<span style='color:#6a6478; font-weight:normal;'>bite not ready</span>"
end

-- the guild pane: header, the guild experience gauge, then text
function N.render_khorne(g)
  local head = { "<b>Rank " .. esc(g.rank or "?") .. "</b>" }
  local ratio = N.kh_ratio_html(g)
  if ratio then head[#head + 1] = ratio end
  N.gHead:echo(table.concat(head, " &#183; "))
  local cur, max, words = N.kh_progress(g)
  if cur and N.gGp then N.gGp:setValue(math.max(cur, 0), max, words) end
  local rows = {}
  local function row(k, v) rows[#rows + 1] = string.format("<tr><td style='%s'>%s&nbsp;</td><td>%s</td></tr>", H, k, v) end
  if tonumber(g.sacrifices) then
    row("Sacrifices", commas(g.sacrifices) .. " <span style='" .. GREY .. "'>&#183; +"
      .. commas(N.kh_sac_session(g) or 0) .. " this session</span>")
  end
  if g.bite ~= nil then row("Bite", "level " .. esc(g.bite) .. " &#183; " .. (N.kh_bite_html(g) or "")) end
  local arm = {}
  for _, k in ipairs({ "helmet", "gloves", "boots", "skin" }) do
    if g[k] ~= nil then arm[#arm + 1] = k .. " " .. esc(g[k]) end
  end
  if g.armour ~= nil or #arm > 0 then
    row("Armour", (g.armour ~= nil and ("<b>" .. esc(g.armour) .. "</b>") or "")
      .. (#arm > 0 and (" <span style='" .. GREY .. "'>" .. table.concat(arm, " &#183; ") .. "</span>") or ""))
  end
  local pw = {}
  if g.hellblade ~= nil then pw[#pw + 1] = lit("hellblade", flag(g.hellblade)) end
  if g.fear ~= nil then pw[#pw + 1] = lit("fear", flag(g.fear)) end
  if #pw > 0 then row("Powers", table.concat(pw, " &#183; ")) end
  if (g.daemon_name or "") ~= "" then
    row("Daemon", "<span style='" .. GREY .. "'>" .. esc(g.daemon_name) .. "</span>")
  end
  N.gTxt:echo("<table width='100%' cellspacing='0' cellpadding='1' style='font-size:10pt;'>" ..
    table.concat(rows) .. "</table>")
end
