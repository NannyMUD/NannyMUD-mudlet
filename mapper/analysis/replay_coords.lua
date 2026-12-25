-- a dump laid out by the engine with stacked floors gives coordinates; the same rooms are then walked
-- on an empty map as messages with those coordinates, and exits and positions compared
local file = arg[1]
dofile("analysis/engine_load.lua")
cecho = function() end
elro.autoflush = false
local src, n = {}, 0
for line in io.lines(file) do
  local id, area, ex = line:match("^%s*(%d+) %(.-%) area=(.-) %[(.*)%]")
  if id then
    local r = { area = "town", ex = {} }
    for d, to in ex:gmatch("([%w ]+)%->(%d+)") do
      d = d:gsub("^ +", "")
      if elro.dirNum[d] then r.ex[d] = tonumber(to) end
    end
    src[tonumber(id)] = r ; n = n + 1
  end
end
for _, r in pairs(src) do for d, to in pairs(r.ex) do if not src[to] then r.ex[d] = nil end end end
local function fresh()
  reset_map() ; elro.cs_reset()
  elro.current, elro._lastWays, elro.declWait, elro.dirty = nil, nil, {}, {}
  elro.smap, elro.sentQ, elro.merge = {}, {}, {}
end
fresh()
local aid = addAreaName("town")
for id, r in pairs(src) do addRoom(id) setRoomArea(id, aid) setRoomUserData(id, "sarea", "town") end
for id, r in pairs(src) do for d, to in pairs(r.ex) do setExit(id, to, d) end end
elro.vertStack = true
local t0 = os.clock()
local truth = elro.compose_spqr(aid, 1)
local tEngine = os.clock() - t0
for id, r in pairs(src) do
  local p = truth[id]
  if p then r.p = { p[1], p[2], elro._vertZ[id] or 0 } end
end
elro.vertStack = false
fresh()
local msgs = 0
local function say(id)
  local r = src[id]
  gmcp = { Room = { Info = { num = id, name = "room " .. id, area = "town", exits = r.ex,
    coords = r.p and ("7," .. r.p[1] .. "," .. r.p[2] .. "," .. r.p[3]) } } }
  elro.gmcp_room() ; msgs = msgs + 1
end
-- depth first, walking back by a real exit where there is one, else a jump
local ids = {}
for id in pairs(src) do ids[#ids + 1] = id end
table.sort(ids)
local seen = {}
local function ways(id) local t = {} for d in pairs(src[id].ex) do t[#t + 1] = d end table.sort(t) return t end
for _, s in ipairs(ids) do
  if not seen[s] then
    seen[s] = true ; say(s)
    local st = { { s, ways(s), 1 } }
    while #st > 0 do
      local f = st[#st]
      local d = f[2][f[3]]
      if not d then
        st[#st] = nil
        if st[#st] then say(st[#st][1]) end
      else
        f[3] = f[3] + 1
        local to = src[f[1]].ex[d]
        if not seen[to] then seen[to] = true ; say(to) ; st[#st + 1] = { to, ways(to), 1 } end
      end
    end
  end
end
local miss, wrong, extra, total = 0, 0, 0, 0
for id, r in pairs(src) do
  local got = getRoomExits(id)
  for d, to in pairs(r.ex) do
    total = total + 1
    if not got[d] then miss = miss + 1 elseif got[d] ~= to then wrong = wrong + 1 end
  end
  for d, to in pairs(got) do if src[to] and r.ex[d] ~= to then extra = extra + 1 end end
end
local canv, tLay, clash, moved, pairsN, laid = {}, 0, 0, 0, 0, 0
for id in pairs(src) do canv[getRoomArea(id)] = true end
local nc = 0
for a in pairs(canv) do
  nc = nc + 1
  t0 = os.clock()
  local c = elro.compose_spqr(a, 1)
  tLay = tLay + os.clock() - t0
  local at = {}
  for id, p in pairs(c) do
    laid = laid + 1
    local k = p[1] .. "," .. p[2] .. "," .. (elro._vertZ[id] or 0)
    if at[k] then clash = clash + 1 end
    at[k] = true
    for d, to in pairs(src[id] and src[id].ex or {}) do
      local q, a1, b1 = c[to], src[id].p, src[to].p
      if q and a1 and b1 and a1[3] == b1[3] and d ~= "up" and d ~= "down" then
        pairsN = pairsN + 1
        if q[1] - p[1] ~= b1[1] - a1[1] or q[2] - p[2] ~= b1[2] - a1[2] then moved = moved + 1 end
      end
    end
  end
end
print(string.format("%-28s %4d rooms %5d messages | exits %d: missing %d wrong %d extra %d | %d map(s), laid %d, same spot %d, compass exits moved %d of %d | engine %.2f s, with coordinates %.3f s",
  file:match("[^/]+$"), n, msgs, total, miss, wrong, extra, nc, laid, clash, moved, pairsN, tEngine, tLay))
