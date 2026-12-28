-- mapfollow: a character of the player's that follows the party's leader, played in the same Mudlet, is
-- taken through the exits where the game's own follow fails. Such an exit is learned the first time and
-- marked in both maps; from then on the follower goes at once, and the leader's walks wait there.

elro.follow = elro.follow or {}
local F = elro.follow
local ON, MARKS = "elro.follow", "elro.followMarks"
F.LEARN = 1       -- seconds the game's own follow has, at an exit without a mark
F.BEHIND = 0.3    -- ...and at each step while catching up
F.KEEP = 10000    -- ms a move of the leader's is worth following, from it or from our own last step
F.WAIT = 2000     -- ms a walk waits for the followers past a marked exit
F.GIVE_UP = 3000  -- ms without a step before a waiting walk is over
F.trail = F.trail or {}   -- the leader's moves not yet followed: { from, to, cmds, compass, at }
F.with = F.with or {}     -- [follower] = { leader, room, at }, as they report

local function say(s) cecho("\n<green>[elro]: " .. s .. "\n<reset>") end
local function tell(...) if type(raiseGlobalEvent) == "function" then raiseGlobalEvent(...) end end

function F.on()
  if F.state == nil then
    local ok, s = pcall(getMapUserData, ON)
    F.state = ok and s == "on"
  end
  return F.state
end

function F.marks()
  if not F.marked then F.marked = elro.kv_load(MARKS) end
  return F.marked
end

local function mark(from, to, on)
  local t, key = F.marks(), from .. ":" .. to
  if (t[key] ~= nil) == on then return false end
  t[key] = on and "1" or nil
  elro.kv_save(MARKS, t)
  return true
end

-- another map is loaded, which has its own
function F.forget() F.state, F.marked = nil, nil end

-- ---- who follows whom, as the game says --------------------------------------

function F.me()
  local s = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char.Status
  return type(s) == "table" and s.name or nil
end

-- the party's list has a name as it was typed, the status has it capitalised
local function same(a, b) return a ~= nil and b ~= nil and a:lower() == b:lower() end

-- the leader this character follows, or nil
function F.leader()
  local me, lead, mine = F.me(), nil, nil
  for _, m in ipairs(F.members or {}) do
    if tonumber(m.leader) == 1 then lead = m.name end
    if same(m.name, me) then mine = tonumber(m.following) == 1 end
  end
  return mine and not same(lead, me) and lead or nil
end

local function announce()
  local me = F.me()
  if me then tell("elroFollowAt", me, F.on() and F.leader() or "", not elro.offmap and elro.current or 0) end
end

local function ask()
  if type(sendGMCP) == "function" then pcall(sendGMCP, 'Core.Supports.Add ["Char 1", "Party 1"]') end
end

local function read_party()
  local v = type(gmcp) == "table" and type(gmcp.Party) == "table" and gmcp.Party.Info
  local basics = type(NannyBasics) == "table" and NannyBasics
  -- NannyBasics takes the members out as it reads them, since Mudlet merges an empty list over the last
  F.members = basics and basics.partyNow or type(v) == "table" and v.members or {}
  if not basics and type(v) == "table" then v.members = nil end
end

-- it comes with every hit point lost, so only another leader is worth telling
local function party_changed()
  local was = F.leader()
  read_party()
  if F.on() and F.leader() ~= was then announce() end
end

function F.party()
  -- once NannyBasics has read it too, whichever was first
  if type(NannyBasics) == "table" then tempTimer(0, party_changed) else party_changed() end
end

-- ---- the follower ------------------------------------------------------------

-- the leader's moves up to the one that led here are done, and old ones are past following
local function prune()
  local t, now, done = F.trail, elro.now_ms(), 0
  for i, p in ipairs(t) do
    if now - math.max(p.at, F.at or 0) > F.KEEP or p.to == elro.current then done = i end
  end
  for _ = 1, done do table.remove(t, 1) end
end

local function go(p, how)
  p.sent = true
  F.sent = { from = p.from, to = p.to, cmds = p.cmds, how = how }
  cecho("\n<cyan>[elro]: following: " .. table.concat(p.cmds, ", ") .. "\n<reset>")
  for _, c in ipairs(p.cmds) do send(c, false) end
end

local function step()
  prune()
  local p = F.trail[1]
  if not p or p.sent or p.timer or p.from ~= elro.current or elro.offmap or elro.rec or elro.walk_busy()
     or not F.on() or not same(F.leader(), p.leader) then return end
  if F.marks()[p.from .. ":" .. p.to] then return go(p, "mark") end
  -- it left before we came here by our own step, so the game cannot have taken us along
  local behind = F.own and p.at < F.at
  if not behind and p.compass then return end
  p.timer = true
  tempTimer(behind and F.BEHIND or F.LEARN, function()
    p.timer = nil
    prune()
    if F.trail[1] ~= p or p.sent or p.from ~= elro.current or elro.offmap or elro.rec or elro.walk_busy()
       or not F.on() or not same(F.leader(), p.leader) then return end
    go(p, behind and "behind" or "learn")
  end)
end

function F.heard(leader, from, to, cmds, compass)
  if not F.on() or not same(F.leader(), leader) then return end
  local list = {}
  for c in (cmds .. elro.SDELIM):gmatch("(.-)" .. elro.SDELIM) do list[#list + 1] = c end
  F.trail[#F.trail + 1] = { leader = leader, from = from, to = to, cmds = list, compass = compass, at = elro.now_ms() }
  step()
end

local function room_name(id) return roomExists(id) and getRoomName(id) or "room " .. id end

-- the way just sent, as the leader's map has it: the game may not say that it was one
function F.adopt(was, id)
  local s = F.sent
  if not s or s.from ~= was or s.to ~= id then return end
  if elro.smap == nil then elro.load_smap() end
  if not elro.smap[was .. ":" .. id] then elro.record_edge(was, id, s.cmds) end
end

-- where the commands just sent lead, for a move the game does not report
function F.expect(from, joined)
  local s = F.sent
  if s and s.from == from and table.concat(s.cmds, elro.SDELIM) == joined and roomExists(s.to) then
    F.adopt(from, s.to)
    return s.to
  end
end

local function landed(id, dir, jumped)
  local s, cmd = F.sent, nil
  F.sent, F.own = nil, false
  if s and s.to == id then
    cmd = table.concat(s.cmds, ", ")
    -- of several commands, the one that moved us need not be the last
    F.own = jumped
    for _, c in ipairs(s.cmds) do F.own = F.own or elro.as_dir(c) == elro.as_dir(dir or "") end
  end
  F.at = elro.now_ms()
  if s and s.to == id then
    if F.own and s.how == "learn" then
      if mark(s.from, id, true) then
        say("the game does not take followers through '" .. cmd .. "' from " .. room_name(s.from)
          .. ". It is marked now, and followed at once. 'mapfollow list' shows all.")
      end
      tell("elroFollowMark", F.leader() or "", s.from, id, true)
    elseif s.how == "mark" and not F.own then
      -- the game's own follow was first, so it works here now
      if mark(s.from, id, false) then say("the game takes followers through '" .. cmd .. "' itself now: its mark is gone.") end
      tell("elroFollowMark", F.leader() or "", s.from, id, false)
    end
  end
  announce()
  step()
end

-- ---- the leader --------------------------------------------------------------

-- a step told to the followers: a way on the map, or a plain direction
local function told(from, to, compass, dir)
  local me = F.me()
  if not me or not from or from == to then return end
  if elro.smap == nil then elro.load_smap() end
  local cmds = elro.smap[from .. ":" .. to] or compass and dir
  if cmds then tell("elroMoved", me, from, to, cmds, compass) end
end

-- each room this character enters, from `was`. The game's `from` is 0 for a jump, which counts when the
-- player recorded it, and another room than `was` after a step it did not report.
function F.moved(id, from, dir, was)
  local jumped = not from or from == 0
  if jumped then told(was, id, false)
  else
    if was and was ~= from then told(was, from, false) end
    if (dir or "none") ~= "none" then told(from, id, elro.dirNum[elro.as_dir(dir)] ~= nil, dir) end
  end
  if F.on() then landed(id, dir, jumped) end
end

-- a way kept on the map just after it was walked
function F.kept(from, to) if elro.current == to and not elro.offmap then told(from, to, false) end end

-- those who follow this character and were with it a moment ago
local function near()
  local out, me, now = {}, F.me(), elro.now_ms()
  for name, w in pairs(F.with) do
    if me and same(w.leader, me) and (w.room == elro.current or now - w.at < 5000) then out[#out + 1] = name end
  end
  return out
end

-- must a walk wait past this step
function F.waits(from, to)
  return from and to and F.marks()[from .. ":" .. to] ~= nil and #near() > 0
end

-- a walk stands past a marked exit: on when all are there, or after a while without them
function F.check()
  local h = elro.walkHeld
  if not h then return end
  local now = elro.now_ms()
  if not h.landed then
    if now - math.max(h.at, elro.walkLast or 0) > F.GIVE_UP then elro.walk_end(true) end
    return
  end
  local late = {}
  for _, name in ipairs(h.names) do
    local w = F.with[name]
    if w and w.room ~= h.to then late[#late + 1] = name end
  end
  if #late > 0 then
    if now - h.landed < F.WAIT then return end
    for _, name in ipairs(late) do F.with[name] = nil end
    cecho("\n<yellow>[elro]: the walk goes on without " .. table.concat(late, ", ") .. ".\n<reset>")
  end
  elro.walkHeld, elro.walkLast = nil, now
  elro.walk_send(h.steps)
end

function F.hold(h)
  h.names, h.at = near(), elro.now_ms()
  local function tick()
    if elro.walkHeld ~= h then return end
    F.check()
    if elro.walkHeld == h then tempTimer(0.25, tick) end
  end
  tempTimer(0.25, tick)
end

-- ---- mapfollow ---------------------------------------------------------------

local function list()
  local rows = {}
  for key in pairs(F.marks()) do
    local a, b = key:match("^(%d+):(%d+)$")
    if a then rows[#rows + 1] = { tonumber(a), tonumber(b), key } end
  end
  table.sort(rows, function(p, q) return p[1] < q[1] or (p[1] == q[1] and p[2] < q[2]) end)
  return rows
end

local function status()
  if not F.on() then return "off. 'mapfollow on', in the character that follows, takes it through exits where the game's follow fails." end
  local lead = F.leader()
  if lead then return "on, following " .. lead .. ". It works while " .. lead .. " is played in this Mudlet with the mapper." end
  return "on, and waiting: the game does not say that this character follows a party's leader."
end

-- mapfollow [on|off|list|forget <n|all>]
function elro.cmd_follow(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg == "on" or arg == "off" then
    F.state = arg == "on"
    pcall(setMapUserData, ON, arg)
    F.trail, F.sent = {}, nil
    if F.state then
      ask()
      if #(F.members or {}) == 0 then read_party() end
    end
    announce()
    if elro.legendPane and elro.legendPane.options_changed then elro.legendPane.options_changed() end
    return say("follow is " .. status())
  end
  local rows = list()
  local what = arg:match("^forget%s+(%S+)$")
  if what == "all" then
    F.marked = {}
    elro.kv_save(MARKS, F.marked)
    return say(#rows .. " marked exit(s) forgotten.")
  elseif what then
    local r = rows[tonumber(what) or 0]
    if not r then return say("no marked exit " .. what .. ". 'mapfollow list' numbers them.") end
    mark(r[1], r[2], false)
    return say("the exit from " .. room_name(r[1]) .. " to " .. room_name(r[2]) .. " is forgotten.")
  elseif arg == "list" then
    if #rows == 0 then return say("no marked exits. One is marked when a follower is left behind at it.") end
    say("exits where the game's follow fails; 'mapfollow forget <n>' removes one:")
    for i, r in ipairs(rows) do
      local cmd = elro.smap and elro.smap[r[3]] or "?"
      cecho(string.format("  %2d  %s: %s, to %s\n", i, room_name(r[1]), (cmd:gsub(elro.SDELIM, ", ")), room_name(r[2])))
    end
    return
  elseif arg ~= "" then
    return say("usage: mapfollow [on|off|list|forget <n|all>]")
  end
  say("follow is " .. status() .. (#rows > 0 and " " .. #rows .. " marked exit(s): 'mapfollow list'." or ""))
end

-- ---- events ------------------------------------------------------------------

if type(registerAnonymousEventHandler) == "function" then
  for _, h in pairs(F.handlers or {}) do pcall(killAnonymousEventHandler, h) end
  F.handlers = {
    registerAnonymousEventHandler("elroMoved", function(_, leader, from, to, cmds, compass)
      F.heard(leader, tonumber(from), tonumber(to), tostring(cmds), compass == true)
    end),
    registerAnonymousEventHandler("elroFollowAt", function(_, name, leader, room)
      F.with[name] = leader ~= "" and { leader = leader, room = tonumber(room), at = elro.now_ms() } or nil
      if leader ~= "" and not F.me() and not F.asked then F.asked = true ask() end
      F.check()
    end),
    registerAnonymousEventHandler("elroFollowMark", function(_, leader, from, to, on)
      if same(leader, F.me()) then mark(tonumber(from), tonumber(to), on == true) end
    end),
    registerAnonymousEventHandler("gmcp.Party.Info", function() F.party() end),
    registerAnonymousEventHandler("sysProtocolEnabled", function(_, proto)
      if proto == "GMCP" and F.on() then ask() end
    end),
    registerAnonymousEventHandler("sysDisconnectionEvent", function()
      F.members, F.trail, F.sent, F.with, F.asked, elro.walkHeld = {}, {}, nil, {}, nil, nil
      local me = F.me()
      if me then tell("elroFollowAt", me, "", 0) end
    end),
  }
  -- after a reload the game is already telling
  read_party()
end
