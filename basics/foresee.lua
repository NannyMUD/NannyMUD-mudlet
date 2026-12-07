-- foresee.lua: the Strigoi's guild level costs, from a formula that fits what 'foresee' prints,
-- or read from it when you type it; the strip's guild bar fills from your level's cost to the
-- next one's.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.foresee = N.foresee or {}
local G = N.foresee

G.LINES_MAX, G.WAIT = 60, 4               -- lines read at most, seconds the reply is awaited

local function file() return getMudletHomeDir() .. "/nanny_foresee.lua" end
local function now() return (type(getEpoch) == "function" and getEpoch()) or os.time() end

if not G.cost then
  G.cost = {}
  if type(table.load) == "function" then pcall(table.load, file(), G.cost) end
end

-- "   57    129815337  " or ">  58    141450403 <", after any tags
function G.parse(text)
  local s = tostring(text or ""):gsub("<%a[%w_]*>", ""):gsub("</%a[%w_]*>", "")
  local cur, lvl, pts = s:match("^%s*(>?)%s*(%d+)%s+(%d+)%s*<?%s*$")
  if not lvl then return nil end
  return tonumber(lvl), tonumber(pts), cur == ">"
end

-- typed 'foresee': read the lines that follow
function G.sent(cmd)
  if not tostring(cmd or ""):lower():match("^%s*foresee%s*$") then return end
  G.cap = { t = now(), n = 0, got = 0 }
  if not G.lineTrig and type(tempRegexTrigger) == "function" then
    G.lineTrig = tempRegexTrigger("^", function() G.line(line) end)
  end
end

local function stop()
  if G.lineTrig then pcall(killTrigger, G.lineTrig) ; G.lineTrig = nil end
  local cap = G.cap
  G.cap = nil
  if cap and cap.got > 0 then
    if type(table.save) == "function" then pcall(table.save, file(), G.cost) end
    if type(N.strip) == "table" and N.strip.draw then pcall(N.strip.draw) end
  end
end
G.stop = stop

function G.line(text)
  local cap = G.cap
  if not cap then return end
  cap.n = cap.n + 1
  if cap.n > G.LINES_MAX or now() - cap.t > G.WAIT then return stop() end
  local lvl, pts = G.parse(text)
  if lvl then
    G.cost[lvl] = pts
    cap.got = cap.got + 1
  elseif cap.got > 0 and tostring(text or ""):match("%S") then
    stop()                                  -- the table is over
  end
end

-- a level's cost as 'foresee' prints it, which fits every row seen (levels 49 to 68)
function G.formula(L)
  local n = L - 1
  return n * math.floor(n * n * n * (n + 10) / 5) + 1
end

-- what the game printed, else the formula
function G.level_cost(L) return G.cost[L] or (L >= 1 and G.formula(L)) or nil end

-- the guild bar's figures for level L at pts points: done, the whole level, and its hover text
-- nx, the points the game says are left to the next level, wins over the costs for the top
function G.progress(L, pts, nx)
  L, pts, nx = tonumber(L), tonumber(pts), tonumber(nx)
  if not (L and pts) then return nil end
  local lo, hi = G.level_cost(L), nx and (pts + nx) or G.level_cost(L + 1)
  if not (lo and hi and hi > lo) then return nil end
  local commas = N.commas or tostring
  return pts - lo, hi - lo, "GP " .. commas(pts) .. " / " .. commas(hi) .. " for level " .. (L + 1)
end

if G.sentId then killAnonymousEventHandler(G.sentId) end
if type(registerAnonymousEventHandler) == "function" then
  G.sentId = registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) G.sent(cmd) end)
end
