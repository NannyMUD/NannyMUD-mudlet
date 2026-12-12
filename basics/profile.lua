-- profile.lua: 'nanny profile on', walk, then 'nanny profile': the time NannyBasics spends in
-- each of its handlers, to find what makes a walk slow.

NannyBasics = NannyBasics or {}
local N = NannyBasics

N.PROF_WHAT = {
  "N.banner.room_info", "N.strip.room", "N.strip.draw", "N.strip.draw_rose",
  "N.complete.room_info", "N.complete.line", "N.complete.peek", "N.complete.sent",
  "N.vitals", "N.status", "N.party", "N.foe_show", "N.guild", "N.channel",
  "N.relayout", "MudletBorders.apply", "NannyXml.strip", "NannyXml.prompt",
  "N.rot_sent", "N.tome_sent", "N.chat_sent", "N.delight_sent", "N.input_place",
}

local function now()
  local ok, e = pcall(getEpoch)
  if ok and type(e) == "number" then return e * 1000 end
  return os.clock() * 1000
end

local function lookup(path)
  local tbl, key = _G, nil
  local parts = {}
  for p in path:gmatch("[^%.]+") do parts[#parts + 1] = p end
  if parts[1] == "N" then tbl = N ; table.remove(parts, 1) end
  for i = 1, #parts - 1 do
    tbl = type(tbl) == "table" and tbl[parts[i]] or nil
  end
  key = parts[#parts]
  return type(tbl) == "table" and tbl or nil, key
end

-- each function wrapped once: the wrapper times it while profiling is on
function N.prof_wrap()
  N.profW = N.profW or {}
  for _, path in ipairs(N.PROF_WHAT) do
    local tbl, key = lookup(path)
    local f = tbl and tbl[key]
    if type(f) == "function" and N.profW[path] ~= f then
      local orig = f
      local w = function(...)
        if not N.profOn then return orig(...) end
        local t0 = now()
        local r = { orig(...) }
        local dt = now() - t0
        local s = N.prof[path] or { n = 0, sum = 0, max = 0 }
        N.prof[path] = s
        s.n, s.sum = s.n + 1, s.sum + dt
        if dt > s.max then s.max = dt end
        N.profLast = now()
        return unpack(r)
      end
      tbl[key] = w
      N.profW[path] = w
    end
  end
end

-- 'nanny lag on': after each move, how long the room took to come back, from the command
-- leaving to its Room.Info arriving. The commands still waiting are matched to the room by the
-- move Room.Info names, so a speedwalk's are timed one by one.
N.LAG_SHORT = { n = "north", s = "south", e = "east", w = "west", ne = "northeast", nw = "northwest",
                se = "southeast", sw = "southwest", u = "up", d = "down" }
N.LAG_KEEP = 10000   -- ms a command waits for its room before it is forgotten
N.lagSent = N.lagSent or {}

function N.lag_sent(cmd)
  if not N.lagOn or type(cmd) ~= "string" or cmd:match("^%s*$") then return end
  local t = now()
  local keep = {}
  for _, s in ipairs(N.lagSent) do
    if t - s.t < N.LAG_KEEP then keep[#keep + 1] = s end
  end
  keep[#keep + 1] = { t = t, cmd = cmd:lower():gsub("^%s+", ""):gsub("%s+$", "") }
  N.lagSent = keep
end

function N.lag_room(info)
  if not N.lagOn or #N.lagSent == 0 then return end
  local moved = type(info) == "table" and type(info.cmd) == "string" and info.cmd:lower() or nil
  local pick = #N.lagSent
  for i, s in ipairs(N.lagSent) do
    if moved and (s.cmd == moved or N.LAG_SHORT[s.cmd] == moved) then pick = i ; break end
  end
  local s = N.lagSent[pick]
  local rest = {}
  for i = pick + 1, #N.lagSent do rest[#rest + 1] = N.lagSent[i] end
  N.lagSent = rest
  local ms = now() - s.t
  local st = N.lagStats
  st.n, st.sum = st.n + 1, st.sum + ms
  if ms > st.max then st.max, st.maxCmd = ms, s.cmd end
  cecho(string.format("<dim_grey>[%s: %d ms]<reset>\n", s.cmd, ms))
end

function N.lag_cmd(word, say)
  if word == "on" then
    N.lagOn, N.lagSent, N.lagStats = true, {}, { n = 0, sum = 0, max = 0 }
    if type(registerAnonymousEventHandler) == "function" then
      for _, h in ipairs(N.lagH or {}) do pcall(killAnonymousEventHandler, h) end
      N.lagH = {
        registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) NannyBasics.lag_sent(cmd) end),
        registerAnonymousEventHandler("gmcp.Room.Info", function()
          NannyBasics.lag_room(type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info)
        end),
      }
    end
    say("after each move, how long the room took to come back. 'nanny lag' sums it up; 'nanny lag off' stops.")
  elseif word == "off" then
    N.lagOn = false
    for _, h in ipairs(N.lagH or {}) do pcall(killAnonymousEventHandler, h) end
    N.lagH = nil
    say("move times off.")
  else
    local st = N.lagStats
    if not st or st.n == 0 then
      say("no moves timed" .. (N.lagOn and " yet: walk." or ". 'nanny lag on', then walk."))
      return
    end
    say(string.format("%d moves, %d ms each on average, the slowest %d ms (%s)%s.", st.n, st.sum / st.n,
      st.max, st.maxCmd or "?", N.lagOn and "" or "; off now"))
  end
end

function N.prof_cmd(word, say)
  -- the mapper's own timing of a move goes on and off with it
  local map = type(elro) == "table" and type(elro.prof_set) == "function" and type(elro.prof_rows) == "function"
  if word == "on" then
    N.prof, N.profOn, N.profStart, N.profLast = {}, true, now(), nil
    N.prof_wrap()
    if map then elro.prof_set(true) end
    say("profiling: walk now, then 'nanny profile' shows where the time went; 'nanny profile off' stops.")
  elseif word == "off" then
    N.profOn = false
    if map then elro.prof_set(false) end
    say("profiling off.")
  else
    local rows = {}
    for path, s in pairs(N.prof or {}) do rows[#rows + 1] = { path = path, s = s } end
    table.sort(rows, function(a, b) return a.s.sum > b.s.sum end)
    -- the mapper's phases after ours, in their own order: map.total is a move's whole
    if map then
      for _, r in ipairs(elro.prof_rows()) do
        rows[#rows + 1] = { path = "map." .. r[1], s = { n = r[2], sum = r[3], max = r[4] } }
      end
    end
    if #rows == 0 then say("nothing timed yet. 'nanny profile on', walk, then 'nanny profile'.") ; return end
    local prof = N.prof or {}
    local rooms = prof["N.banner.room_info"] or prof["N.strip.room"] or prof["N.complete.room_info"]
    local out = { string.format("%-24s %6s %9s %8s %8s", "what", "calls", "total ms", "each ms", "max ms") }
    for _, r in ipairs(rows) do
      out[#out + 1] = string.format("%-24s %6d %9.1f %8.2f %8.1f", r.path:gsub("^N%.", ""), r.s.n, r.s.sum,
        r.s.sum / r.s.n, r.s.max)
    end
    local wall = N.profLast and N.profStart and (N.profLast - N.profStart) or 0
    say(string.format("time spent%s, over %.1f s (a row includes what it calls; map.* is the mapper's, map.total a move's whole):\n",
      rooms and (" for " .. rooms.n .. " rooms") or "", wall / 1000) .. table.concat(out, "\n"))
  end
end
