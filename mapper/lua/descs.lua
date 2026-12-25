-- Room descriptions: in xml mode a room's listing tags its description <long>, so the text is
-- kept in the room's user data, the latest seen. 'mapdesc export' writes them all to a file for
-- reading elsewhere. 'mapdesc off' stops it.

elro.descs = elro.descs or {}
local D = elro.descs
local KEY = "desc"

function D.on()
  if D.state == nil then
    local ok, s = pcall(getMapUserData, "elro.descs")
    D.state = not (ok and s == "off")
  end
  return D.state
end

-- another map is loaded, which has its own setting
function D.forget() D.state = nil end

function D.get(id)
  return roomExists(id) and getRoomUserData(id, KEY) or ""
end

-- the lines of one listing as one paragraph: the game's wrapping and blanks between words gone
function D.join(parts)
  return (table.concat(parts, " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

function D.record(id, parts)
  if not id or not roomExists(id) then return end
  local text = D.join(parts)
  if text == "" or text == D.get(id) then return end
  setRoomUserData(id, KEY, text)
end

-- A room listing starts at its <short>; its <long> lines wait for the prompt, when the room the
-- move led to is known. An object looked at has a long text but no short, and is not kept.
D.pending, D.listing = D.pending or {}, D.listing or false
if NannyXml and NannyXml.listen then
  NannyXml.listen("descs", function(class, text)
    if class == "short" then D.listing, D.pending = true, {}
    elseif class == "long" and D.listing then D.pending[#D.pending + 1] = text end
  end)
end

function D.prompt()
  if D.listing and D.on() and not elro.offmap and elro.current then
    D.record(elro.current, D.pending)
  end
  D.listing, D.pending = false, {}
end

if type(tempPromptTrigger) == "function" then
  if D.promptT then pcall(killTrigger, D.promptT) end
  D.promptT = tempPromptTrigger(function() D.prompt() end)
end

local function clean(s) return (tostring(s or ""):gsub("[\t\r\n]", " ")) end

-- every room, one per line, tab separated: id, area, x, y, z, name, exits as dir=id joined by
-- commas, description (empty where none is kept). Returns the path, how many rooms and how many
-- of them have a description.
function D.export(path)
  local ids, n = {}, 0
  for id in pairs(elro.cs_all_rooms()) do
    ids[#ids + 1] = id
    if D.get(id) ~= "" then n = n + 1 end
  end
  table.sort(ids)
  local fh = io.open(path, "w")
  if not fh then return nil, 0 end
  fh:write("id\tarea\tx\ty\tz\tname\texits\tdesc\n")
  for _, id in ipairs(ids) do
    local x, y, z = getRoomCoordinates(id)
    local ex = {}
    for dir, to in pairs(getRoomExits(id) or {}) do ex[#ex + 1] = dir .. "=" .. to end
    table.sort(ex)
    fh:write(table.concat({ id, clean(elro.real_area(id)), x or "", y or "", z or "",
      clean(getRoomName(id)), table.concat(ex, ","), clean(D.get(id)) }, "\t"), "\n")
  end
  fh:close()
  return path, #ids, n
end

-- mapdesc [on|off|export|clear [#id]|#id]
function elro.cmd_descs(arg)
  arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local low = arg:lower()
  local function say(s) cecho("\n<green>[elro]: " .. s .. "\n<reset>") end
  if low == "on" or low == "off" then
    D.state = low == "on"
    pcall(setMapUserData, "elro.descs", low)
    if type(saveMap) == "function" then pcall(saveMap) end
    say(D.state and "room descriptions are kept per room, in the game's xml mode ('toggle xml')."
        or "room descriptions are no longer kept. Those already kept stay; 'mapdesc clear' empties a room.")
    return
  end
  if low == "export" then
    local dir = getMudletHomeDir() .. "/elro_export"
    if type(lfs) == "table" and lfs.mkdir then pcall(lfs.mkdir, dir) end
    local path, all, n = D.export(dir .. "/descs.tsv")
    if not path then say("could not write " .. dir .. "/descs.tsv.") return end
    say(string.format("%d room(s), %d with a description, written to %s", all, n, path))
    return
  end
  local hid = low:match("^clear%s+#?(%d+)$")
  if low == "clear" or hid then
    local id = hid and tonumber(hid) or elro.current
    if not id or not roomExists(id) then say("no such room; 'mapdesc clear #<id>'.") return end
    setRoomUserData(id, KEY, "")
    if type(saveMap) == "function" then pcall(saveMap) end
    say(string.format("the description of %d forgotten.", id))
    return
  end
  local one = low:match("^#?(%d+)$")
  if one then
    local id = tonumber(one)
    local d = D.get(id)
    say(d ~= "" and string.format("%s (%d): %s", getRoomName(id) or "?", id, d)
        or string.format("no description kept for %d.", id))
    return
  end
  local n = 0
  for id in pairs(elro.cs_all_rooms()) do if D.get(id) ~= "" then n = n + 1 end end
  say(string.format("room descriptions are %skept per room: %d so far. Needs the game's xml mode"
    .. " ('toggle xml'). 'mapdesc export' writes them to a file.", D.on() and "" or "NOT ", n))
end
