-- clicks.lua: things on screen you can click. Each exit on the exits line walks that way; a
-- monster's name runs the first command of its menu on a left click, the whole menu on a right.
-- In xml mode the game's tags say where these are; without it only the exits line is found.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.clicks = N.clicks or {}
local K = N.clicks
local X = NannyXml

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end
local function file() return getMudletHomeDir() .. "/nanny_click.txt" end
if K.on == nil then
  local fh = io.open(file(), "r")
  K.on = not (fh and fh:read("*l") == "off")
  if fh then fh:close() end
end

-- byte offset b of s as a console column, as xmlcore counts them
local function col(s, b)
  if X and X.col then return X.col(s, b) end
  local p = s:sub(1, b)
  local _, cont = p:gsub("[\128-\191]", "")
  local _, four = p:gsub("[\240-\247]", "")
  return b - cont + four
end
-- the byte offset where column c of s starts
local function byte_of(s, c)
  local n, i = 0, 1
  while i <= #s and n < c do
    local b = s:byte(i)
    local len = b >= 0xF0 and 4 or b >= 0xE0 and 3 or b >= 0xC0 and 2 or 1
    n, i = n + (len == 4 and 2 or 1), i + len
  end
  return i - 1
end
K.byte_of = byte_of

local function cmd(c) return string.format("send(%q)", c) end

-- bytes s..e (1-based) of the current line's text become a link, or a menu for several commands
local function link(text, s, e, cmds, hints)
  local c1, c2 = col(text, s - 1), col(text, e)
  if not selectSection(c1, c2 - c1) then return end
  if #cmds == 1 then setLink(cmds[1], hints[1]) else setPopup("main", cmds, hints) end
end

-- "There are two obvious exits: north and west.": each way a link
function K.exits(text)
  local _, b = text:find("obvious exits?: ")
  if not b then return end
  local list = text:sub(b + 1):gsub("%.%s*$", ""):gsub(" and ", ", ")
  local pos = b + 1
  for w in (list .. ","):gmatch("%s*([^,]-)%s*,") do
    if w ~= "" then
      local s, e = text:find(w, pos, true)
      if s then
        link(text, s, e, { cmd(w) }, { "go " .. w })
        pos = e + 1
      end
    end
  end
end

-- the word a monster answers to: the last word of its name ("A large wolf." -> "wolf")
function K.monster_id(name)
  local w = tostring(name or ""):gsub("%b()", ""):gsub("[%.!,]+%s*$", ""):match("(%S+)%s*$")
  return w and w:lower() or nil
end

-- each kind's menu: commands with $ for the target, which goes at the end when there is no $
K.MENU_DEFAULT = { monster = { "look at $", "kill $" } }
local function menus_file() return getMudletHomeDir() .. "/nanny_menus.lua" end
if not K.menus then
  K.menus = {}
  if type(table.load) == "function" and io.open(menus_file(), "r") then pcall(table.load, menus_file(), K.menus) end
end
function K.menu(kind) return K.menus[kind] or K.MENU_DEFAULT[kind] end

function K.fill(c, id)
  if c:find("$", 1, true) then return (c:gsub("%$", (id:gsub("%%", "%%%%")))) end
  return c .. " " .. id
end

local function monster(text, sp)
  local s, e = byte_of(text, sp[1]) + 1, byte_of(text, sp[1] + sp[2])
  local id = K.monster_id(text:sub(s, e))
  if not id then return end
  -- the name only, not the full stop after it
  while e > s and text:sub(e, e):match("[%.%s]") do e = e - 1 end
  local cmds, hints = {}, {}
  for _, c in ipairs(K.menu("monster")) do
    local full = K.fill(c, id)
    cmds[#cmds + 1], hints[#hints + 1] = cmd(full), full
  end
  if #cmds > 0 then link(text, s, e, cmds, hints) end
end

-- nanny menu [monster [<command>, <command>, ... | default]]
function K.menu_cmd(rest)
  local kind, list = rest:match("^(%S+)%s*(.*)$")
  if not kind then
    for k in pairs(K.MENU_DEFAULT) do say(k .. ": " .. table.concat(K.menu(k), ", ")) end
    say("'nanny menu monster look at $, kill $, consider $' sets a menu: the first is the left click, $ the target.")
    return
  end
  if not K.MENU_DEFAULT[kind] then say("no menu for '" .. kind .. "'. There is: monster.") return end
  if list == "default" then K.menus[kind] = nil
  elseif list ~= "" then
    local t = {}
    for c in (list .. ","):gmatch("%s*([^,]-)%s*,") do if c ~= "" then t[#t + 1] = c end end
    K.menus[kind] = t
  end
  if type(table.save) == "function" then pcall(table.save, menus_file(), K.menus) end
  say(kind .. ": " .. table.concat(K.menu(kind), ", ") .. " (the first is the left click)")
end

-- every tagged line once its tags are cut
function K.line(info)
  if not K.on or info.empty then return end
  local exits = false
  for _, sp in ipairs(info.spans) do
    if sp[3] == "exit" then exits = true
    elseif sp[3] == "monster" then monster(info.text, sp) end
  end
  if exits then K.exits(info.text) end
  deselect()
end

-- nanny click [on|off]
function K.cmd(rest)
  if rest == "on" or rest == "off" then
    K.on = rest == "on"
    local fh = io.open(file(), "w")
    if fh then fh:write(rest) ; fh:close() end
  end
  say("clickable text is " .. (K.on and "on" or "off") .. ". 'nanny click " .. (K.on and "off" or "on")
      .. "' turns it " .. (K.on and "off" or "on") .. ".")
end

N.verbs = N.verbs or {}
N.verbs.click = K.cmd
N.verbs.menu = K.menu_cmd

if X and X.on_line then X.on_line("clicks", K.line) end
-- without xml mode the exits line has no tag, so a trigger finds it
if type(tempRegexTrigger) == "function" then
  if K.exitT then pcall(killTrigger, K.exitT) end
  K.exitT = tempRegexTrigger("^\\s*There (?:is|are) \\w+ obvious exits?: ", function()
    if K.on and not (X and X.state == true) then K.exits(line) ; deselect() end
  end)
end
