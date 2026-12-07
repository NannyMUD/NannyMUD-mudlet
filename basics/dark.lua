-- dark.lua: the Dark guild's pane: level and guild points, the five skills, and the chant.

NannyBasics = NannyBasics or {}
local N = NannyBasics

local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function commas(n) return N.commas and N.commas(n) or tostring(n) end
local H = "color:#e0b64a; font-weight:bold;"

function N.render_dark(g)
  local head = { "<b>Level " .. esc(g.level or "?") .. "</b>" }
  if tonumber(g.points) then head[#head + 1] = commas(tonumber(g.points)) .. " guild points" end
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
  if (g.progress or "") ~= "" then row("Chant", esc(g.progress)) end
  N.gTxt:echo("<table width='100%' cellspacing='0' cellpadding='1' style='font-size:10pt;'>" ..
    table.concat(rows) .. "</table>")
end
