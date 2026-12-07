-- vikings.lua: the Vikings' guild pane (rank, skill points, respite when on, each god's favour and what
-- the god wants) and their lines on the vitals strip (Tox, favour); viking points from 'score'.

NannyBasics = NannyBasics or {}
local N = NannyBasics

local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function cap(s) s = tostring(s or "?") ; return s:sub(1, 1):upper() .. s:sub(2) end
local GREY, H = "color:#9a93b0;", "color:#e0b64a; font-weight:bold;"

-- "holds you in the highest regard" -> "highest regard"
function N.vik_favour(s)
  s = tostring(s or "")
  s = s:gsub("^holds you in ", ""):gsub("^is ", ""):gsub("^the ", "")
  return s ~= "" and s or "?"
end

local function favour_html(s)
  local f = N.vik_favour(s)
  local col = f:find("highest", 1, true) and "#e0b64a" or "#d0d0d0"
  return "<span style='color:" .. col .. ";'>" .. esc(f) .. "</span>"
end

-- respite is 1 while the gods grant it
N.VIK_RESPITE = "<span style='color:#70c070;'>respite granted</span>"
function N.vik_respite(g) return tonumber(g.respite) == 1 end

local function gods(g)
  local out = {}
  for _, x in ipairs(type(g.gods) == "table" and g.gods or {}) do
    if type(x) == "table" then out[#out + 1] = x end
  end
  return out
end

-- Tox, which a Viking keeps up: red when sober, amber when low
function N.vik_tox_html(big)
  local t = tonumber((N.vt or {}).tox)
  if not t then return nil end
  local col = (t <= 0 and "#d04040") or (t < 20 and "#d0a030") or "#6fbf4f"
  local words = "Tox " .. t .. "%" .. (t <= 0 and " sober" or "")
  if not big then return "<span style='color:" .. col .. "; font-weight:bold;'>" .. words .. "</span>" end
  -- a gauge one line tall, the words on its filled part
  local pct = math.max(0, math.min(t, 100))
  return "<table width='100%' cellspacing='0' cellpadding='0'><tr>"
    .. "<td width='" .. math.max(pct, 1) .. "%' style='background-color:" .. col .. "; color:#101010; font-weight:bold;'>&nbsp;"
    .. words .. "&nbsp;</td><td style='background-color:#262030;'></td></tr></table>"
end

-- the strip's middle column in three lines: rank; Tox as a gauge; the gods, each in the colour
-- of its favour, with the words only for one below the highest
function N.vik_strip_lines(g)
  local lines = {}
  lines[1] = string.format("<b>Vikings</b> <span style='%s'>%s&#183; %s</span>", GREY,
    g.level ~= nil and ("&#183; L" .. esc(g.level) .. " ") or "", esc(g.rank or "?"))
  lines[2] = N.vik_tox_html(true) or ("<span style='" .. GREY .. "'>Tox ?</span>")
  local fav = {}
  for _, x in ipairs(gods(g)) do
    local f = N.vik_favour(x.favour)
    fav[#fav + 1] = f:find("highest", 1, true) and ("<span style='color:#e0b64a;'>" .. esc(cap(x.god)) .. "</span>")
      or (esc(cap(x.god)) .. " <span style='" .. GREY .. "'>" .. esc(f) .. "</span>")
  end
  if N.vik_respite(g) then fav[#fav + 1] = N.VIK_RESPITE end
  if #fav > 0 then lines[3] = table.concat(fav, " &#183; ") end
  return lines
end

-- the guild pane
function N.render_vikings(g)
  local head = { "<b>" .. esc(g.rank or "Viking") .. "</b>" }
  if g.level ~= nil then
    head[2] = "L" .. esc(g.level) .. ((g.max_level and g.max_level ~= g.level) and ("/" .. esc(g.max_level)) or "")
  end
  if tonumber(g.skillpoints) then head[#head + 1] = esc(g.skillpoints) .. " skill points" end
  N.gHead:echo(table.concat(head, " &#183; "))
  local rows = {}
  local function row(k, v) rows[#rows + 1] = string.format("<tr><td style='%s'>%s&nbsp;</td><td>%s</td></tr>", H, k, v) end
  for _, x in ipairs(gods(g)) do
    row(esc(cap(x.god)), favour_html(x.favour) .. ((x.demand or "") ~= ""
      and (" <span style='" .. GREY .. "'>&#183; wants</span> " .. esc(x.demand)) or ""))
  end
  row("Tox", N.vik_tox_html(false) or "?")
  local more = {}
  if N.vikPoints then
    more[#more + 1] = esc(N.vikPoints) .. " viking points" .. (N.vikPlace and (", " .. esc(N.vikPlace) .. " on the toplist") or "")
  end
  if N.vik_respite(g) then more[#more + 1] = N.VIK_RESPITE end
  if tonumber(g.legend) and tonumber(g.legend) > 0 then more[#more + 1] = "legend " .. esc(g.legend) end
  if (g.progress or "") ~= "" then more[#more + 1] = esc(g.progress) end
  if #more > 0 then row("Also", table.concat(more, " &#183; ")) end
  local fx = {}
  for k, v in pairs(type(g.effects) == "table" and g.effects or {}) do
    fx[#fx + 1] = type(k) == "number" and esc(tostring(v)) or (esc(k) .. " " .. esc(tostring(v)))
  end
  table.sort(fx)
  if #fx > 0 then row("Effects", table.concat(fx, " &#183; ")) end
  N.gTxt:echo("<table width='100%' cellspacing='0' cellpadding='1' style='font-size:10pt;'>" ..
    table.concat(rows) .. "</table>")
end

-- "You have 876 viking points, 3rd on the toplist."
N.VIK_POINTS = [[^You have (\d+) viking points?(?:, (\w+) on the toplist)?\.]]
function N.vik_points(n, place)
  N.vikPoints, N.vikPlace = tonumber(n), (place ~= "" and place) or nil
  if N.guildName == "Vikings" and N.gTxt then pcall(N.render_vikings, N.gd or {}) end
end

if N.vikPointsT then killTrigger(N.vikPointsT) end
if type(tempRegexTrigger) == "function" then
  N.vikPointsT = tempRegexTrigger(N.VIK_POINTS, function() N.vik_points(matches[2], matches[3]) end)
end
