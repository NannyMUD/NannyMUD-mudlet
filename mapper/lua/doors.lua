-- mapdoors: a step stopped by a closed door opens it and goes again. A door that let us through is
-- remembered, and walks open it on their way.

elro.doors = elro.doors or {}
local D = elro.doors
local ON, KNOWN = "elro.doors", "elro.doorsKnown"
D.ONCE = 20000    -- ms in which a door is asked to open only once
D.QUIET = 5       -- seconds a stopped walk's other commands have to be answered
D.LOST = 2000     -- ms after which a command with others behind it is taken to have lost its prompt
D.past = D.past or {}
D.asked = D.asked or {}   -- ["room:dir"] = when it was last asked to open

local function say(s) cecho("\n<green>[elro]: " .. s .. "\n<reset>") end

function D.on()
  if D.state == nil then
    local ok, s = pcall(getMapUserData, ON)
    D.state = not (ok and s == "off")
  end
  return D.state
end

function D.list()
  if not D.known then D.known = elro.kv_load(KNOWN) end
  return D.known
end

-- another map is loaded, which has its own
function D.forget() D.state, D.known, D.asked, D.try, D.going = nil, nil, {}, nil, nil end

local function lately(key)
  return D.asked[key] ~= nil and elro.now_ms() - D.asked[key] < D.ONCE
end

-- the commands of a walk's step: a known door is opened first
function D.step(from, dir)
  local key = from .. ":" .. elro.as_dir(dir)
  local name = D.on() and D.list()[key]
  if not name then return { dir } end
  D.asked[key] = elro.now_ms()
  return { "open " .. name, dir }
end

-- the walk whose next step is `dir`, also one that a room off its path has just ended
local function walk_at(dir)
  local w = elro.walkQueue and { queue = elro.walkQueue, at = elro.walkAt, target = elro.walkTarget }
  local was = elro.walkWas
  if not w and was and elro.now_ms() - was.ended < D.QUIET * 1000 then w = was end
  local st = w and w.queue[w.at + 1]
  if st and w.target and elro.as_dir(st.cmds[#st.cmds]) == dir then return w, st end
end

-- on to `target` once every command of the stopped walk is answered, unless the player has sent more
local function walk_on(target, sent, tries)
  D.going = nil
  if elro.sentN ~= sent or elro.rec or not D.on() then return end
  if #elro.sentQ == 0 then
    if elro.current and not elro.offmap and elro.current ~= target then elro.gotoRoom(target) end
  elseif tries > 0 then
    D.going = sent
    tempTimer(0.25, function() walk_on(target, sent, tries - 1) end)
  end
end

local STOPS = { door = true, doors = true, gate = true, gates = true, trapdoor = true, portcullis = true, hatch = true }

-- the step by hand that is waiting for its answer: nothing else may be, but commands whose prompt was
-- lost. What a door says is no answer to a command before the step that does not name the door.
local function by_hand(name)
  local q, now, first = elro.sentQ, elro.now_ms(), nil
  if #q == 1 then return q[1] end
  local noun = name:lower():match("(%a+)$") or ""
  for i, e in ipairs(q) do
    -- .info: its room has come
    local other = not first and STOPS[noun] and not elro.dirNum[elro.as_dir(e.cmd)]
      and not e.cmd:lower():find(noun, 1, true)
    if not e.info and not other and now - e.at <= D.LOST then
      if first and elro.as_dir(e.cmd) ~= elro.as_dir(q[first].cmd) then return end
      first = first or i
    end
  end
  for _ = 2, first or 1 do table.remove(q, 1) end
  return first and q[1]
end

-- "The east door is closed." or "You are stopped short by the closed gate.", in answer to a step. D.last says what was
-- made of it, D.past of the ones before.
function D.closed(name)
  local h, waiting = elro.sentQ[1], {}
  -- the steps by name, anything else only as "other": it could be private
  for i, e in ipairs(elro.sentQ) do
    local d = elro.as_dir(e.cmd)
    waiting[i] = string.format("%s %.1f s%s", elro.dirNum[d] and d or "other", (elro.now_ms() - e.at) / 1000, e.info and " done" or "")
  end
  table.insert(D.past, 1, D.last)
  D.past[9] = nil
  D.last = name .. ": left alone, waiting: " .. (#waiting > 0 and table.concat(waiting, ", ") or "none")
    .. (elro.offmap and ", off the map" or "") .. (elro.rec and ", recording" or "")
  -- the steps of a walk about to go on may meet the same door
  if D.going and D.going == elro.sentN then return end
  if not (elro.walkQueue or walk_at(h and elro.as_dir(h.cmd))) then h = by_hand(name) end
  if not D.on() or elro.rec or not h or elro.now_ms() - h.at > elro.sentAgeMs then return end
  local dir = elro.as_dir(h.cmd)
  -- it is sent back to the game, so nothing but a name
  if not elro.dirNum[dir] or #name > 40 or not name:match("^%a[%a' %-]*$") then return end
  local w, st = walk_at(dir)
  local from = st and st.from or elro.current
  if not from or not st and (elro.offmap or elro.walkQueue) then return end
  local key = from .. ":" .. dir
  if lately(key) then                                   -- locked
    D.last = name .. ": asked to open a moment ago"
    if w and elro.walkQueue then elro.walk_end(true) end
    return
  end
  D.try, D.last = { key = key, name = name }, name .. ": opened"
  if not w then
    D.asked[key] = elro.now_ms()
    cecho("\n<cyan>[elro]: opening the " .. name .. ".\n<reset>")
    send("open " .. name, false)
    send(h.cmd, false)
    D.try.sent = elro.sentQ[#elro.sentQ]
    return
  end
  -- the steps after it are sent already and lead elsewhere from here
  local alone = not elro.walkMixed and elro.sentN == elro.walkSentN
  if elro.walkQueue then elro.walk_end(false) end
  elro.walkWas = nil
  if not alone then return end
  D.list()[key] = name
  cecho("\n<cyan>[elro]: the " .. name .. " is closed: opening it and walking on.\n<reset>")
  walk_on(w.target, elro.sentN, D.QUIET * 4)
end

-- each room we come to, by `dir` from `from`
function D.moved(from, dir)
  local key = (from or 0) .. ":" .. elro.as_dir(dir or "")
  D.asked[key] = nil
  local t = D.try
  if not t or t.key ~= key then return end
  D.try = nil
  -- through: all that was sent for it is answered
  for i, e in ipairs(elro.sentQ) do
    if e == t.sent then for j = 1, i do elro.sentQ[j].info = true end end
  end
  if D.saved ~= key .. t.name then
    D.list()[key], D.saved = t.name, key .. t.name
    elro.kv_save(KNOWN, D.list())
  end
end

-- ---- mapdoors ----------------------------------------------------------------

local function rows()
  local out = {}
  for key, name in pairs(D.list()) do
    local id, dir = key:match("^(%d+):(.+)$")
    if id then out[#out + 1] = { tonumber(id), dir, name, key } end
  end
  table.sort(out, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) end)
  return out
end

-- mapdoors [on|off|list|forget <n|all>]
function elro.cmd_doors(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg == "on" or arg == "off" then
    D.state = arg == "on"
    pcall(setMapUserData, ON, arg == "off" and "off" or "")
    if elro.legendPane and elro.legendPane.options_changed then elro.legendPane.options_changed() end
  end
  local list = rows()
  local what = arg:match("^forget%s+(%S+)$")
  if what then
    local r = list[tonumber(what) or 0]
    if what ~= "all" and not r then return say("no door " .. what .. ". 'mapdoors list' numbers them.") end
    if r then D.list()[r[4]] = nil else D.known = {} end
    D.saved = nil
    elro.kv_save(KNOWN, D.list())
    return say(r and "the " .. r[3] .. " is forgotten." or #list .. " door(s) forgotten.")
  elseif arg == "list" then
    if #list == 0 then return say("no doors yet. One is remembered when it was opened for you and let you through.") end
    say("doors that walks open; 'mapdoors forget <n>' removes one:")
    for i, r in ipairs(list) do
      cecho(string.format("  %2d  %s, %s: %s\n", i, roomExists(r[1]) and getRoomName(r[1]) or "room " .. r[1], r[2], r[3]))
    end
    return
  elseif arg ~= "" and arg ~= "on" and arg ~= "off" then
    return say("usage: mapdoors [on|off|list|forget <n|all>]")
  end
  say(D.on() and "a closed door in your way is opened, by hand and on walks. " .. #list .. " door(s) known: 'mapdoors list'."
    or "closed doors are left to you. 'mapdoors on' opens them.")
end
