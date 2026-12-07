-- chatfilter.lua: what the chat leaves out. A rule hides, on one channel, every message
-- ("any"), the game's own notices ("notice") or one message ("text"), in All, in the
-- channel's own tab, or in both. Set from the right-click menus, listed by 'nanny chat filter'.

NannyBasics = NannyBasics or {}
local N = NannyBasics

function N.filter_file() return getMudletHomeDir() .. "/nanny_chatfilter.txt" end

if N.chatRules == nil then
  N.chatRules = {}
  local fh = io.open(N.filter_file(), "r")
  if fh then
    for l in fh:lines() do
      local kind, scope, ch, text = l:match("^(%a+)\t(%a+)\t([^\t]+)\t?(.*)$")
      if kind then N.chatRules[#N.chatRules + 1] = { kind = kind, scope = scope, ch = ch, text = text } end
    end
    fh:close()
  end
end

function N.filter_save()
  local fh = io.open(N.filter_file(), "w")
  if not fh then return end
  for _, r in ipairs(N.chatRules) do fh:write(r.kind, "\t", r.scope, "\t", r.ch, "\t", r.text or "", "\n") end
  fh:close()
end

-- one message as a rule keeps it: who, the verb and the words, numbers left out
function N.filter_key(p)
  local who = p.notice and "" or ((p.name or "") .. ((p.verb or "") ~= "" and (" " .. p.verb) or "") .. ": ")
  return (who .. (p.body or "")):gsub("%d+", "#")
end

function N.chat_hidden(tab, ch, talker, text)
  local inAll = tab == "All"
  local p
  for _, r in ipairs(N.chatRules) do
    if r.ch == ch and (r.scope == "both" or (r.scope == "all") == inAll) then
      if r.kind == "any" then return true end
      p = p or N.chat_parts(ch, talker, text)
      if r.kind == "notice" and p.notice then return true end
      if r.kind == "text" and N.filter_key(p) == r.text then return true end
    end
  end
  return false
end

-- a new rule takes what it hides out of every tab already
function N.filter_add(kind, scope, ch, text)
  for i = #N.chatRules, 1, -1 do
    local r = N.chatRules[i]
    if r.kind == kind and r.ch == ch and (r.text or "") == (text or "") then table.remove(N.chatRules, i) end
  end
  N.chatRules[#N.chatRules + 1] = { kind = kind, scope = scope, ch = ch, text = text or "" }
  N.filter_save()
  for name, t in pairs(N.tabs or {}) do
    if t.hist then
      for i = #t.hist, 1, -1 do
        local m = t.hist[i]
        if N.chat_hidden(name, m[1], m[2], m[3]) then table.remove(t.hist, i) end
      end
    end
  end
  if N.chat_replay then N.chat_replay() end
  if N.web_refit then N.web_refit() end
end

function N.filter_del(i)
  if not N.chatRules[i] then return false end
  table.remove(N.chatRules, i)
  N.filter_save()
  return true
end

-- the channel as the menus name it
function N.filter_chan(ch, text)
  if ch == "tell" or (text and N.line_tell_partner and N.line_tell_partner(text)) then return "the conversation" end
  return "#" .. ch:gsub("^club_", "")
end

local SCOPE = { all = "in All", chan = "in its own tab", both = "everywhere" }

function N.filter_says(r)
  local what = r.kind == "any" and "every message" or (r.kind == "notice" and "the notices" or ("'" .. r.text .. "'"))
  return what .. " on #" .. r.ch .. ", " .. SCOPE[r.scope]
end

-- a message's own right-click menu: copy it, or hide it and those like it
function N.msg_menu(t, ch, talker, text)
  local p = N.chat_parts(ch, talker, text)
  local where = N.filter_chan(ch, text)
  local key = N.filter_key(p)
  local items = {
    { "Copy this message", function() pcall(setClipboardText, p.body) end },
    { "Hide this message in All", function() N.filter_add("text", "all", ch, key) end },
    { "Hide this message in " .. where, function() N.filter_add("text", "chan", ch, key) end },
    { "Hide this message in both", function() N.filter_add("text", "both", ch, key) end },
  }
  if p.notice then
    items[#items + 1] = { "Hide every notice on " .. where .. " in All", function() N.filter_add("notice", "all", ch) end }
    items[#items + 1] = { "Hide every notice on " .. where .. " in both", function() N.filter_add("notice", "both", ch) end }
  end
  return items
end

-- the body of a message in a console: a click copies it, a right-click offers the menu
function N.msg_echo(t, w, ch, talker, text, body)
  if type(echoPopup) ~= "function" then echo(w, body) ; return end
  local items = N.msg_menu(t, ch, talker, text)
  local cmds, hints = {}, { "click: copy; right-click: copy or hide" }
  for i, it in ipairs(items) do cmds[i], hints[i + 1] = it[2], it[1] end
  local ok = pcall(echoPopup, w, body, cmds, hints, true)
  if not ok then echo(w, body) end
end

-- the menu items a channel's row adds
function N.filter_tab_items(name)
  local t = N.tabs and N.tabs[name]
  if not t or t.who or name == "All" then return {} end
  local out = {}
  local function has(kind, scope)
    for _, r in ipairs(N.chatRules) do
      if r.kind == kind and r.ch == name and (not scope or r.scope == scope) then return true end
    end
  end
  if has("any", "all") then
    out[#out + 1] = { "Show in All", function() N.filter_drop("any", name) end }
  else
    out[#out + 1] = { "Leave out of All", function() N.filter_add("any", "all", name) end }
  end
  if has("notice") then
    out[#out + 1] = { "Show its notices", function() N.filter_drop("notice", name) end }
  else
    out[#out + 1] = { "Hide its notices in All", function() N.filter_add("notice", "all", name) end }
    out[#out + 1] = { "Hide its notices in both", function() N.filter_add("notice", "both", name) end }
  end
  return out
end

-- a rule taken away: what it hid is gone for good, what comes next shows
function N.filter_drop(kind, ch)
  for i = #N.chatRules, 1, -1 do
    local r = N.chatRules[i]
    if r.kind == kind and r.ch == ch then table.remove(N.chatRules, i) end
  end
  N.filter_save()
end

-- 'nanny chat filter [del <n>]', 'nanny chat all <channel> on|off'
function N.chat_filter_cmd(how, word, say)
  word = word or ""
  if how == "all" then
    local ch, onoff = word:match("^(.-)%s+(%a+)$")
    for n in pairs(N.tabs or {}) do if ch and n:lower() == ch:lower() then ch = n end end
    if not ch or (onoff ~= "on" and onoff ~= "off") then
      say("'nanny chat all <channel> off' leaves a channel out of All; 'on' brings it back.")
    elseif onoff == "off" then
      N.filter_add("any", "all", ch) ; say("#" .. ch .. " is left out of All.")
    else
      N.filter_drop("any", ch) ; say("#" .. ch .. " shows in All again.")
    end
    return
  end
  local n = tonumber(word:match("^del%s+(%d+)$") or "")
  if n then
    if N.filter_del(n) then say("filter " .. n .. " taken away; what it hid from now on shows.")
    else say("no filter " .. n .. ". 'nanny chat filter' lists them.") end
    return
  end
  if #N.chatRules == 0 then
    say("the chat hides nothing. Right-click a message or a channel in the list to hide some.")
    return
  end
  local rows = {}
  for i, r in ipairs(N.chatRules) do rows[#rows + 1] = "  " .. i .. ". " .. N.filter_says(r) end
  say("the chat hides:\n" .. table.concat(rows, "\n") .. "\n'nanny chat filter del <n>' takes one away.")
end
