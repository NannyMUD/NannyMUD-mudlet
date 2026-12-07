-- dark.lua: the Dark guild's pane: level and guild points, the five skills, the runes on you and
-- your blades, and the chant.

NannyBasics = NannyBasics or {}
local N = NannyBasics

local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function commas(n) return N.commas and N.commas(n) or tostring(n) end
local H = "color:#e0b64a; font-weight:bold;"
local GREY = "color:#9a93b0;"

local function list(t)
  local out = {}
  for _, x in ipairs(type(t) == "table" and t or {}) do out[#out + 1] = esc(x) end
  return out
end

function N.render_dark(g)
  local head = { "<b>Level " .. esc(g.level or "?") .. "</b>" }
  if tonumber(g.points) then head[#head + 1] = commas(tonumber(g.points)) .. " guild points" end
  if tonumber(g.blessing) == 1 then head[#head + 1] = "<span style='color:#70c070;'>blessed</span>" end
  if tonumber(g.suspended) == 1 then head[#head + 1] = "<span style='color:#e05050;'>powers suspended</span>" end
  N.gHead:echo(table.concat(head, " &#183; "))
  local rows = {}
  local function row(k, v) rows[#rows + 1] = string.format("<tr><td style='%s'>%s&nbsp;</td><td>%s</td></tr>", H, k, v) end
  local names = {}
  for k in pairs(type(g.skills) == "table" and g.skills or {}) do names[#names + 1] = k end
  table.sort(names)
  local sk = {}
  for _, k in ipairs(names) do
    local v = tonumber(g.skills[k])
    -- a skill below its full 100 stands out
    local col = v and v < 100 and "#e0a030" or "#d0d0d0"
    sk[#sk + 1] = esc(k:sub(1, 1):upper() .. k:sub(2)) .. " <span style='color:" .. col .. ";'>" .. esc(g.skills[k]) .. "</span>"
  end
  if #sk > 0 then row("Skills", table.concat(sk, " &#183; ")) end
  local pts = {}
  if tonumber(g.free_points) then pts[#pts + 1] = commas(tonumber(g.free_points)) .. " to spend" end
  if tonumber(g.next_points) then pts[#pts + 1] = commas(tonumber(g.next_points)) .. " to the next level" end
  if #pts > 0 then row("Points", table.concat(pts, " &#183; ")) end
  local runes = list(g.runes)
  if tonumber(g.solid_balance) and tonumber(g.solid_balance) > 0 then
    runes[#runes + 1] = "solid balance &#215;" .. esc(g.solid_balance)
  end
  if #runes > 0 then row("Runes", table.concat(runes, " &#183; ")) end
  local blade = list(g.blade_runes)
  if #blade > 0 then row("Blade", table.concat(blade, " &#183; ")) end
  if (g.gate or "") ~= "" then row("Gate", "<span style='" .. GREY .. "'>" .. esc(g.gate) .. "</span>") end
  if (g.progress or "") ~= "" then row("Chant", esc(g.progress)) end
  N.gTxt:echo("<table width='100%' cellspacing='0' cellpadding='1' style='font-size:10pt;'>" ..
    table.concat(rows) .. "</table>")
end
