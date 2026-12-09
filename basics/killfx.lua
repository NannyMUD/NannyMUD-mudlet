-- killfx.lua: a kill, seen as the foe leaving the fight while your experience rises, plays a
-- short burst on the foe's gauge: a flash, shards, "SLAIN" and the experience gained, which in
-- the strip bursts into stars that fly to the XP bar.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.killfx = N.killfx or {}
local K = N.killfx

-- s: XP this soon before the foe leaves is the killing blow's; XP up to WINDOW after it is the
-- kill's; the burst waits SETTLE after the first, so XP split over messages is summed
K.BEFORE, K.WINDOW, K.SETTLE = 0.1, 1.5, 0.4
K.FPS = 30
K.SHARDS, K.STARS = 14, 12
K.STAR_PT, K.STAR_XP = { 3.5, 6.5 }, { 10, 1e6 }   -- star size, pt, from the smallest gain to the largest
K.POP_AT, K.BURST_AT = 0.2, 0.95      -- s: the XP text pops up, then bursts into stars
K.SHADOW = 2                          -- px: the XP text's shadow, down and right
K.GOLD, K.WHITE = { 255, 200, 60 }, { 255, 255, 235 }
K.SHARD_COL = { { 255, 210, 80 }, { 255, 160, 40 }, { 255, 245, 210 }, { 230, 120, 40 } }

local function now() return (type(getEpoch) == "function" and getEpoch()) or os.time() end
local function file() return getMudletHomeDir() .. "/nanny_fx.txt" end
local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end
local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function commas(n) return N.commas and N.commas(n) or tostring(n) end

if K.on == nil then
  K.on = true
  local fh = io.open(file(), "r")
  if fh then K.on = not (fh:read("*l") or ""):find("off", 1, true) ; fh:close() end
end

-- ---- seeing a kill ----

local function name_of(v)
  local n = type(v) == "table" and v.name
  return (n and n ~= "") and n or nil
end

local function trace(s) if K.trace then cecho("\n<dim_grey>[fx] " .. s .. "\n<reset>") end end
local function plus(n) return "+" .. commas(n) end

-- the foe row's figures drawn again
function K.redraw()
  local S = N.strip
  if type(S) == "table" and S.style == "strip" and S.draw_foe then pcall(S.draw_foe)
  elseif N.foe_show then pcall(N.foe_show, N.foeV) end
end

-- a fight over, its XP kept for the foe row until the next
local function ended(p)
  if p and p.fight > 0 then K.lastFight = { name = p.name, n = p.fight } end
  K.redraw()
end

-- the XP of the fight on now (or the one just over), as rich text; plain for a gauge's label
function K.fight_html(plain)
  local f = K.fight or K.pend
  local n = K.fight and K.fight.n or (K.pend and K.pend.fight)
  if n and n > 0 then
    -- pale cyan: stands out from the foe's gold gauge and from its dark empty part alike
    return plain and (plus(n) .. " XP") or ("<span style='color:#aee9ff;'>" .. plus(n) .. " XP</span>")
  end
  local l = not f and K.lastFight
  if not l then return "" end
  return plain and ("last fight " .. plus(l.n) .. " XP")
    or ("<span style='color:#7a7488; font-weight:normal;'>last fight " .. plus(l.n) .. " XP</span>")
end

-- the pending kill is done: its XP is what the burst shows
function K.finish()
  if K.settleT then pcall(killTimer, K.settleT) ; K.settleT = nil end
  local p = K.pend
  K.pend = nil
  ended(p)
  if not p or p.n <= 0 then return end
  trace(string.format("kill: %s, shown %s (%s); the whole fight %s", p.name, plus(p.n),
    table.concat(p.parts, ", "), plus(p.fight)))
  if K.on then K.play(p.name, p.n) end
end

local function add_kill(n, why)
  local p = K.pend
  p.n = p.n + n
  p.parts[#p.parts + 1] = plus(n) .. " " .. why
  if not K.settleT and type(tempTimer) == "function" then K.settleT = tempTimer(K.SETTLE, K.finish) end
end

-- a foe that left with no XP for WINDOW: the fight ended some other way
local function stale()
  local p = K.pend
  if p and p.n == 0 and now() - p.t > K.WINDOW then
    trace(p.name .. " left with no XP within " .. K.WINDOW .. " s: no kill")
    K.pend = nil
    ended(p)
  end
end

-- Char.Foe: a foe gone, or replaced by another, may have died
function K.foe(v)
  local name = name_of(v)
  stale()
  if name == K.cur then return end
  if K.cur then
    if K.pend then K.finish() end
    local f = K.fight
    K.pend = { name = K.cur, t = now(), n = 0, parts = {}, fight = f and f.n or 0 }
    trace(K.cur .. " left the fight, which gave " .. plus(K.pend.fight) .. " XP so far")
    local g = K.lastGain
    if g and now() - g.t <= K.BEFORE then add_kill(g.n, "just before it left") end
    K.lastGain = nil
    -- no XP by the end of the window: the row's figure goes grey without waiting for an event
    if type(tempTimer) == "function" then tempTimer(K.WINDOW + 0.1, function() stale() end) end
  end
  K.cur = name
  K.fight = name and { name = name, n = 0 } or nil
  if name then trace("fighting " .. name .. (K.exp and (" at " .. commas(K.exp) .. " XP") or "")) end
  K.redraw()
end

-- Char.Status: experience gained; the first message only sets where it stands
function K.status(v)
  local e = type(v) == "table" and tonumber(v.exp)
  if not e then return end
  local before = K.exp
  K.exp = e
  if not before or e <= before then return end
  local n = e - before
  stale()
  if K.pend then
    trace(plus(n) .. " XP after " .. K.pend.name .. " left")
    K.pend.fight = K.pend.fight + n
    add_kill(n, "after it left")
    K.redraw()
    return
  end
  K.lastGain = { n = n, t = now() }
  if K.fight then
    K.fight.n = K.fight.n + n
    trace(plus(n) .. " XP fighting " .. K.fight.name .. ", " .. plus(K.fight.n) .. " so far")
    K.redraw()
  else
    trace(plus(n) .. " XP with no foe")
  end
end

-- ---- the burst ----

local function rgba(c, a) return string.format("rgba(%d,%d,%d,%.2f)", c[1], c[2], c[3], math.max(0, math.min(a, 1))) end
local function mix(a, b, f) return { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f } end
local function clamp01(x) return math.max(0, math.min(x, 1)) end
local function ease_out(x) x = clamp01(x) ; return 1 - (1 - x) ^ 3 end

-- a widget's box in the pane's own pixels
local function rect(w, box)
  local ok, r = pcall(function()
    return { x = w:get_x() - box:get_x(), y = w:get_y() - box:get_y(), w = w:get_width(), h = w:get_height() }
  end)
  return ok and r and r.w and r.w > 0 and r or nil
end

local function label(key, box)
  K.w = K.w or {}
  local l = K.w[key]
  if not l then
    -- a name of their own per parent: Mudlet keeps a label by its name
    local nm = "NannyKill" .. (K.gen or "") .. "_" .. key
    l = Geyser.Label:new({ name = nm, x = 0, y = 0, width = 1, height = 1 }, box)
    pcall(enableClickthrough, nm)
    if NannyBasics.glow and NannyBasics.glow.one then NannyBasics.glow.one(nm) end
    K.w[key] = l
  end
  return l
end

local function show(l, on) pcall(function() if on then l:show() else l:hide() end end) end
-- in front of whatever the strip raised since: its timer bars raise themselves as they redraw
function K.on_top()
  if not K.anim then return end
  for _, l in pairs(K.w or {}) do pcall(function() l:raise() end) end
end
local function hide_all() for _, l in pairs(K.w or {}) do show(l, false) end end

-- placed and shown, cut at the parent's top and left: Mudlet takes a negative position as one
-- from the right or bottom edge. Hidden when nothing is left.
local function put(l, x, y, w, h)
  if x < 0 then w, x = w + x, 0 end
  if y < 0 then h, y = h + y, 0 end
  if w < 1 or h < 1 then show(l, false) return end
  pcall(function() l:move(math.floor(x + 0.5), math.floor(y + 0.5)) ; l:resize(math.floor(w + 0.5), math.floor(h + 0.5)) end)
  show(l, true)
end

local function strip_on()
  local S = N.strip
  return type(S) == "table" and S.style == "strip" and S.box and S.foe and S
end

-- a place the strip laid out, in its own pixels
local function at(t) return t and { x = t[1], y = t[2], w = t[3], h = t[4] } or nil end

-- the gauge it plays on, the pane it plays in, and in the strip the XP bar the stars fly to.
-- From the layout's own figures: the screen positions Mudlet reports can be stale.
local function stage()
  local S = strip_on()
  if S then
    local foe = at(S.foeAt)
    if not (foe and foe.w > 0) then return nil end
    return { box = S.box, foe = foe, xp = at(S.xpAt) }
  end
  local c = N.comps and N.comps.vitals
  local box = c and c.box
  local r = box and rect(box, box)
  if not r then return nil end
  -- the classic foe gauge: the pane's width, the top 48%
  return { box = box, foe = { x = 0, y = 0, w = r.w, h = math.floor(r.h * 0.48) } }
end

-- the XP text's place, and its stars' paths: each leaves from a point along the text after the
-- one before, on a curve over to a point of the XP bar, speeding up as it goes
local function plan_xp(a)
  local foe, xp = a.st.foe, a.st.xp
  a.txt = "+" .. commas(a.gain) .. " XP"
  a.lw, a.lh = 14 + 11 * #a.txt, 28
  a.sx, a.sy = foe.x + foe.w - a.lw - 4, math.max(foe.y + (foe.h - a.lh) / 2, 0)
  a.len = 1.8
  if not xp then return end
  a.stars = {}
  local lo, hi = math.log10(K.STAR_XP[1]), math.log10(K.STAR_XP[2])
  local f = clamp01((math.log10(math.max(tonumber(a.gain) or 1, 1)) - lo) / (hi - lo))
  local pt = K.STAR_PT[1] + (K.STAR_PT[2] - K.STAR_PT[1]) * f
  -- they land where the bar's fill ends, which is where it grows
  local pr = N.xpProg
  local fill = pr and tonumber(pr.need) and pr.need > 0 and clamp01(pr.cur / pr.need) or 0
  local tx = xp.x + math.max(2, math.min(xp.w * fill, xp.w - 2))
  for i = 1, K.STARS do
    local s = { l = label("st" .. i, a.st.box) }
    s.x0 = foe.x + foe.w * (0.25 + 0.75 * math.random()) - 4
    s.y0 = foe.y - 4 + (foe.h + 8) * math.random()
    s.x1 = tx
    s.y1 = xp.y + xp.h / 2
    s.cx = (s.x0 + s.x1) / 2 + (math.random() * 2 - 1) * 60
    s.cy = math.min(s.y0, s.y1) - 30 - math.random() * 50
    s.d = K.BURST_AT + (i - 1) * 0.03 + math.random() * 0.06
    s.arrive = s.d + 0.5 + math.random() * 0.25
    s.size = pt * (0.85 + 0.3 * math.random())
    a.stars[i] = s
    a.len = math.max(a.len, s.arrive + 0.5)
  end
end

function K.play(name, gain)
  local st = stage()
  if not st then return end
  if K.timer then pcall(killTimer, K.timer) ; K.timer = nil end
  if K.anim and K.anim.glow then K.glow_xp(nil) end
  if K.wBox ~= st.box then
    hide_all()
    K.gen = K.wBox and (K.gen or 0) + 1 or K.gen
    K.w, K.wBox = nil, st.box
  end
  local box = st.box
  local a = { t0 = now(), st = st, name = name, gain = gain, shards = {}, len = 1.6 }
  for _, k in ipairs({ "glow", "flash", "text", "xpsh", "xp" }) do label(k, box) end
  for i = 1, K.SHARDS do
    local s = { l = label("s" .. i, box) }
    s.x = st.foe.x + math.random() * st.foe.w
    s.y = st.foe.y + st.foe.h * (0.3 + 0.4 * math.random())
    s.vx = (math.random() * 2 - 1) * 110
    s.vy = -40 - math.random() * 150
    s.size = 3 + math.random(0, 3)
    s.life = 0.8 + math.random() * 0.5
    s.col = K.SHARD_COL[math.random(#K.SHARD_COL)]
    s.l:setStyleSheet("background-color: " .. rgba(s.col, 1) .. "; border-radius: 1px;")
    a.shards[i] = s
  end
  if gain then plan_xp(a) end
  K.anim = a
  hide_all()
  K.on_top()
  K.frame()
  if type(tempTimer) == "function" then
    K.timer = tempTimer(1 / K.FPS, function() K.frame() end, true)
  end
end

-- the XP bar lit by the stars that landed, f from 0 to 1; nil puts it back as it was
function K.glow_xp(f, a)
  local S = strip_on()
  if not (S and S.xp) then return end
  local w = K.w and K.w.glow
  if f and f > 0 then
    local c = mix({ 106, 79, 176 }, { 255, 240, 160 }, f)
    pcall(function() S.xp.front:setStyleSheet("background-color: " .. rgba(c, 1) .. "; border-radius: 2px;") end)
    local xp = a and a.st.xp
    if w and xp then
      w:setStyleSheet("background-color: " .. rgba({ 255, 215, 90 }, 0.5 * f) .. "; border-radius: 5px;")
      put(w, xp.x - 4, xp.y - 4, xp.w + 8, xp.h + 8)
    end
  else
    if w then show(w, false) end
    pcall(S.restyle) ; pcall(S.draw)
  end
end

-- the XP text: pops up by the gauge's right end; in the strip it bursts into stars, in classic
-- it floats up and fades
local function draw_xp(a, t)
  local w = K.w.xp
  local xt = t - K.POP_AT
  local al = 1
  if a.stars then al = 1 - clamp01((t - K.BURST_AT) / 0.12)
  else al = 1 - clamp01((t - 1.0) / 0.5) end
  if xt <= 0 or al <= 0 then show(w, false) ; show(K.w.xpsh, false) return end
  local pt = xt < 0.12 and 7 + 10 * ease_out(xt / 0.12) or 17 - 5 * ease_out((xt - 0.12) / 0.15)
  local y = a.sy - (a.stars and 0 or 24 * ease_out((t - 0.8) / 0.8))
  local css = "background-color: rgba(0,0,0,0); qproperty-alignment: 'AlignRight | AlignVCenter';"
  local html = "<span style='color:%s; font-size:%dpt; font-weight:bold;'>%s</span>"
  -- a dark copy behind it, a little down and right: readable on the gold gauge and flash
  local sh = K.w.xpsh
  sh:setStyleSheet(css)
  sh:echo(string.format(html, rgba({ 0, 0, 0 }, 0.85 * al), math.floor(pt + 0.5), a.txt))
  put(sh, a.sx + K.SHADOW, math.max(y, 0) + K.SHADOW, a.lw, a.lh)
  w:setStyleSheet(css)
  w:echo(string.format(html, rgba({ 150, 240, 120 }, al), math.floor(pt + 0.5), a.txt))
  put(w, a.sx, math.max(y, 0), a.lw, a.lh)
  pcall(function() w:raise() end)
end

local function draw_stars(a, t)
  local lit = 0
  for i, s in ipairs(a.stars) do
    if t < s.d then
      show(s.l, false)
    elseif t < s.arrive then
      local p = ((t - s.d) / (s.arrive - s.d)) ^ 2
      local q = 1 - p
      local x = q * q * s.x0 + 2 * q * p * s.cx + p * p * s.x1
      local y = q * q * s.y0 + 2 * q * p * s.cy + p * p * s.y1
      -- a soft halo behind the star, pulsing
      local tw = 0.8 + 0.2 * math.sin(t * 40 + i)
      local box = 2.4 * s.size + 6
      s.l:setStyleSheet(string.format("background-color: qradialgradient(cx:0.5, cy:0.5, radius:0.5, fx:0.5, fy:0.5, "
        .. "stop:0 %s, stop:0.35 %s, stop:1 rgba(255,200,60,0)); qproperty-alignment: 'AlignCenter';",
        rgba({ 255, 240, 170 }, 0.75 * tw), rgba({ 255, 200, 60 }, 0.3 * tw)))
      s.l:echo(string.format("<span style='color:%s; font-size:%.1fpt;'>&#9733;</span>",
        rgba(mix({ 255, 255, 240 }, { 255, 225, 120 }, p), tw), s.size * (1 - 0.25 * p)))
      put(s.l, x - box / 2, y - box / 2, box, box)
    else
      show(s.l, false)
      lit = math.max(lit, 1 - (t - s.arrive) / 0.45)
    end
  end
  if lit > 0 then a.glow = true ; K.glow_xp(lit, a)
  elseif a.glow then a.glow = nil ; K.glow_xp(nil) end
end

-- one frame of the burst; the last one hides it all
function K.frame()
  local a = K.anim
  if not a then return end
  local t = now() - a.t0
  local foe, w = a.st.foe, K.w
  if t >= a.len then
    if K.timer then pcall(killTimer, K.timer) ; K.timer = nil end
    K.anim = nil
    hide_all()
    if a.glow then K.glow_xp(nil) end
    return
  end
  -- the flash: white to gold, fading
  local ff = t / 0.45
  if ff < 1 then
    w.flash:setStyleSheet("background-color: " .. rgba(mix(K.WHITE, K.GOLD, ff), 0.9 * (1 - ff)) .. "; border-radius: 3px;")
    put(w.flash, foe.x, foe.y, foe.w, foe.h)
  else
    show(w.flash, false)
  end
  -- the shards: thrown up and out, falling, fading
  for _, s in ipairs(a.shards) do
    if t < s.life then
      s.l:setStyleSheet("background-color: " .. rgba(s.col, 1 - t / s.life) .. "; border-radius: 1px;")
      put(s.l, s.x + s.vx * t, s.y + s.vy * t + 190 * t * t, s.size, s.size)
    else
      show(s.l, false)
    end
  end
  -- SLAIN: swells past its size, settles, fades
  local fade = 1 - clamp01((t - 1.1) / 0.4)
  if fade > 0 then
    local pt = t < 0.15 and 8 + 10 * ease_out(t / 0.15) or 18 - 4 * ease_out((t - 0.15) / 0.2)
    local th = math.max(foe.h + 14, 26)
    w.text:setStyleSheet("background-color: rgba(0,0,0,0); qproperty-alignment: 'AlignCenter';")
    w.text:echo(string.format("<span style='color:%s; font-size:%dpt; font-weight:bold;'>SLAIN</span>"
      .. "<span style='color:%s; font-size:9pt;'>&nbsp;&nbsp;%s</span>",
      rgba(K.GOLD, fade), math.floor(pt + 0.5), rgba({ 240, 230, 210 }, fade * clamp01(t / 0.3)), esc(a.name or "")))
    put(w.text, foe.x, math.max(foe.y + (foe.h - th) / 2, 0), foe.w, th)
  else
    show(w.text, false)
  end
  if a.txt then draw_xp(a, t) end
  if a.stars then draw_stars(a, t) end
end

-- ---- the command ----

function K.cmd(rest)
  rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local v = rest:match("^kill%s*(%a*)$")
  if rest == "" or v == "" then
    say("the kill burst is " .. (K.on and "on" or "off") .. ", its trace " .. (K.trace and "on" or "off")
      .. ". 'nanny fx kill on|off', 'nanny fx trace on|off', 'nanny fx test' to see it.")
  elseif v == "on" or v == "off" then
    K.on = v == "on"
    local fh = io.open(file(), "w")
    if fh then fh:write("kill " .. v .. "\n") ; fh:close() end
    say("the kill burst is " .. v .. ".")
  elseif rest:match("^trace%s*%a*$") then
    local t = rest:match("^trace%s*(%a*)$")
    if t ~= "on" and t ~= "off" then t = K.trace and "off" or "on" end
    K.trace = t == "on"
    say("the kill trace is " .. t .. (K.trace and ": each XP gain, the foe leaving, and what the burst counts as the kill." or "."))
  elseif rest == "where" then
    local st = stage()
    if not st then say("no stage: the vitals pane or its foe gauge is not laid out.") return end
    local function abs(w)
      local ok, s = pcall(function() return string.format("%d,%d %dx%d", w:get_x(), w:get_y(), w:get_width(), w:get_height()) end)
      return ok and s or "?"
    end
    local S, f = N.strip, st.foe
    say(string.format("style %s, gen %s. foe gauge by the layout: %d,%d %dx%d in its parent. On screen: parent %s, foe gauge %s, flash %s.",
      tostring(type(S) == "table" and S.style), tostring(K.gen), f.x, f.y, f.w, f.h, abs(st.box),
      abs(type(S) == "table" and S.style == "strip" and S.foe or N.foe), K.w and K.w.flash and abs(K.w.flash) or "not made"))
  elseif rest:match("^test%s*%d*$") then
    if not stage() then say("the vitals pane is not shown, so there is nowhere to play it.") return end
    K.play("the practice dummy", tonumber(rest:match("%d+")) or 1234)
  else
    say("'nanny fx kill on|off', 'nanny fx trace on|off' or 'nanny fx test [xp]'.")
  end
end

N.verbs = N.verbs or {}
N.verbs.fx = K.cmd
