-- import.lua: 'nanny import <profile>' takes another profile's NannyBasics choices, as mapimport
-- does for the map. The files are copied and the profile reloads, so nothing kept in memory
-- writes the old ones back.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.import = N.import or {}
local I = N.import

-- how the client looks and behaves; the colours file is merged, see I.colours
I.LOOK = { "nanny_alerts.lua", "nanny_backdrops.txt", "nanny_banner.txt", "nanny_banner_images.txt",
  "nanny_banner_parts.lua", "nanny_banner_ping.txt", "nanny_chatcmd.txt", "nanny_chatfilter.txt",
  "nanny_chatfold.txt", "nanny_chatfont.txt", "nanny_chathtml.txt", "nanny_chatsplit.txt",
  "nanny_chatstyle.txt", "nanny_click.txt", "nanny_menus.lua", "nanny_encoding.txt", "nanny_fx.txt",
  "nanny_glow.txt", "nanny_icons.txt", "nanny_rows.txt", "nanny_vitals.txt", "nanny_vitals_rose.txt",
  "nanny_vitals_cards.lua", "nanny_sounds.lua", "nannybasics_layout.txt", "MudletBorders.lua" }
-- one character's state and what was learned playing it: only with 'all'
I.CHAR = { "nanny_rotation.lua", "nanny_rotstats.lua", "nanny_tome.lua", "nanny_cd_hidden.lua",
  "nanny_cooldowns.lua", "nanny_buffs.lua", "nanny_strigoi_buffs.lua", "nanny_levels.lua",
  "nanny_foehp.lua", "nanny_foresee.lua", "nanny_wimpy.lua", "nanny_delight.lua", "nanny_timers.txt",
  "nanny_khorne_ranks.txt", "nanny_complete.txt", "nanny_complete_rooms.txt" }
I.COLOURS = "nanny_colours.lua"
I.UNDO = "nanny_import_undo"

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "<reset>\n") end

local function read(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local function write(path, s)
  local f = io.open(path, "wb")
  if not f then return false end
  f:write(s)
  f:close()
  return true
end

local function load_table(path)
  if type(table.load) ~= "function" or not read(path) then return nil end
  local t = {}
  if not pcall(table.load, path, t) then return nil end
  return t
end

function I.files(all)
  local t = {}
  for _, f in ipairs(I.LOOK) do t[#t + 1] = f end
  if all then for _, f in ipairs(I.CHAR) do t[#t + 1] = f end end
  return t
end

local function home() return getMudletHomeDir() end

-- the other profiles holding any of these files
function I.sources()
  local root, me = home():match("^(.*)[/\\]([^/\\]+)$")
  local out = {}
  if not root or not (lfs and lfs.dir and lfs.attributes) then return out end
  local all = I.files(true)
  all[#all + 1] = I.COLOURS
  pcall(function()
    for p in lfs.dir(root) do
      if p ~= "." and p ~= ".." and p ~= me then
        local dir = root .. "/" .. p
        for _, f in ipairs(all) do
          if lfs.attributes(dir .. "/" .. f, "mode") == "file" then
            out[#out + 1] = { name = p, dir = dir }
            break
          end
        end
      end
    end
  end)
  table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
  return out
end

-- this profile's colours file with the other's own colours and switches; the game's colour
-- list stays this character's own
function I.colours(dir)
  local s = load_table(dir .. "/" .. I.COLOURS)
  if not s or type(s._opt) ~= "table" then return nil end
  -- what is in memory first; colours never read yet are on disk already, and saving them would empty it
  local C = N.colours
  if C and C.set and C.save then pcall(C.save) end
  local t = load_table(home() .. "/" .. I.COLOURS) or {}
  t._opt = s._opt
  return t, s._opt
end

local function short(f) return (f:gsub("^nanny_", ""):gsub("^nannybasics_", ""):gsub("%.%a+$", "")) end

-- what would change: { new = {...}, changed = {...}, same = n }, and the colours to take
function I.plan(src, all)
  local p = { new = {}, changed = {}, same = 0 }
  for _, f in ipairs(I.files(all)) do
    local s = read(src.dir .. "/" .. f)
    if s then
      local m = read(home() .. "/" .. f)
      if m == s then p.same = p.same + 1
      elseif m then p.changed[#p.changed + 1] = f
      else p.new[#p.new + 1] = f end
    end
  end
  local _, opt = I.colours(src.dir)
  p.own = opt and opt.own or nil
  p.opt = opt
  return p
end

local function names(list)
  local t = {}
  for _, f in ipairs(list) do t[#t + 1] = short(f) end
  return table.concat(t, ", ")
end

local function own_text(own)
  local t = {}
  for class, c in pairs(own or {}) do
    t[#t + 1] = class .. " " .. tostring(c[1] or "the game's") .. (c[2] and (" on " .. c[2]) or "")
  end
  table.sort(t)
  return table.concat(t, ", ")
end

function I.show(src, all, p)
  say("from " .. src.name .. (all and ", everything:" or ", how the client looks and behaves:"))
  if #p.changed > 0 then cecho("  <yellow>replaced:<reset> " .. names(p.changed) .. "\n") end
  if #p.new > 0 then cecho("  <yellow>new here:<reset> " .. names(p.new) .. "\n") end
  if p.opt then
    cecho("  <yellow>colours:<reset> " .. (next(p.own or {}) and own_text(p.own) or "no colours of its own")
      .. ", and its colour switches\n")
  end
  if p.same > 0 then cecho("  <grey>" .. p.same .. " already the same<reset>\n") end
  if #p.changed + #p.new == 0 and not p.opt then say("nothing to take.") return end
  cecho("  'nanny import " .. src.name .. (all and " all" or "") .. " confirm' takes them; the profile then reloads.\n")
  if not all then cecho("  <grey>'all' also takes one character's state: rotation, tome, cooldowns, levels, foe notes.<reset>\n") end
end

local function reload()
  if type(resetProfile) == "function" then
    tempTimer(0.2, function() resetProfile() end)
  else
    say("restart the profile now, before changing anything, for the new choices to show.")
  end
end

function I.confirm(src, all, p)
  local undo = home() .. "/" .. I.UNDO
  if lfs and lfs.mkdir then pcall(lfs.mkdir, undo) end
  for _, f in ipairs(I.files(true)) do os.remove(undo .. "/" .. f) end
  os.remove(undo .. "/" .. I.COLOURS)
  local absent, n = {}, 0
  local function take(f, s)
    local mine = home() .. "/" .. f
    local m = read(mine)
    if m then write(undo .. "/" .. f, m) else absent[#absent + 1] = f end
    if write(mine, s) then n = n + 1 end
  end
  for _, list in ipairs({ p.changed, p.new }) do
    for _, f in ipairs(list) do take(f, read(src.dir .. "/" .. f)) end
  end
  local t = I.colours(src.dir)
  if t then
    local m = read(home() .. "/" .. I.COLOURS)
    if m then write(undo .. "/" .. I.COLOURS, m) else absent[#absent + 1] = I.COLOURS end
    pcall(table.save, home() .. "/" .. I.COLOURS, t)
    n = n + 1
  end
  write(undo .. "/absent.txt", table.concat(absent, "\n"))
  say("took " .. n .. " setting file(s) from " .. src.name .. ". The profile reloads to use them; "
    .. "'nanny import undo' puts back what was here.")
  reload()
end

function I.undo()
  local undo = home() .. "/" .. I.UNDO
  local absent = read(undo .. "/absent.txt")
  if not absent then say("nothing to undo.") return end
  local all = I.files(true)
  all[#all + 1] = I.COLOURS
  for _, f in ipairs(all) do
    local b = read(undo .. "/" .. f)
    if b then write(home() .. "/" .. f, b) ; os.remove(undo .. "/" .. f) end
  end
  for f in absent:gmatch("[^\n]+") do os.remove(home() .. "/" .. f) end
  os.remove(undo .. "/absent.txt")
  say("the settings from before the import are back. The profile reloads.")
  reload()
end

-- nanny import [<profile> [all] [confirm] | undo]
function I.cmd(rest)
  rest = (rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if rest:lower() == "undo" then return I.undo() end
  local confirm, all = false, false
  while true do
    local head, last = rest:match("^(.-)%s+(%a+)$")
    last = last and last:lower()
    if last == "confirm" then confirm, rest = true, head
    elseif last == "all" then all, rest = true, head
    else break end
  end
  local want = rest:lower()
  local srcs = I.sources()
  if want == "" then
    if #srcs == 0 then say("no other profile has NannyBasics settings.") return end
    say("profiles with NannyBasics settings ('nanny import <name>' shows what it would take):")
    for _, s in ipairs(srcs) do cecho("  <yellow>" .. s.name .. "<reset>\n") end
    return
  end
  local pick, many = nil, {}
  for _, s in ipairs(srcs) do
    if s.name:lower() == want then pick = s break end
    if s.name:lower():find(want, 1, true) then many[#many + 1] = s end
  end
  pick = pick or (#many == 1 and many[1]) or nil
  if not pick then
    if #many > 1 then
      local t = {}
      for _, s in ipairs(many) do t[#t + 1] = s.name end
      say("'" .. want .. "' matches " .. table.concat(t, ", ") .. "; say which.")
    else
      say("no profile with NannyBasics settings called '" .. want .. "'. 'nanny import' lists them.")
    end
    return
  end
  local p = I.plan(pick, all)
  if confirm then I.confirm(pick, all, p) else I.show(pick, all, p) end
end

N.verbs = N.verbs or {}
N.verbs.import = I.cmd
