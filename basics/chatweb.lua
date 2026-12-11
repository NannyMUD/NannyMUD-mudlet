-- chatweb.lua: a tab's messages drawn as HTML in a label over its console, set in the system's
-- font with a few pixels between messages; 'nanny chat html on|off'. The console underneath
-- keeps getting every message, so switching back loses nothing.

NannyBasics = NannyBasics or {}
local N = NannyBasics

N.WEB_SHOW = 80               -- messages drawn at most
N.WEB_STEP = 3                -- messages a notch of the mouse wheel steps back or forward

function N.web_file() return getMudletHomeDir() .. "/nanny_chathtml.txt" end
if N.webOn == nil then
  local fh = io.open(N.web_file(), "r")
  -- on from the start; only a saved 'off' turns it off
  N.webOn = not (fh and fh:read("*l") == "off")
  if fh then fh:close() end
end

local function esc(s)
  return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function hex(c) return string.format("#%02x%02x%02x", c[1], c[2], c[3]) end

local function colour(name)
  return N.chan_colour and hex(N.chan_colour(name)) or "#dbdee1"
end

local function shown(t)
  return t.web and (t.name == N.current or N.split[t.name])
end

local function top(t) return t.web end

-- min-width: with one, Qt's size hint is the text's height at that width, not at its own guess
function N.web_css(w, h)
  local bg = N.DISCORD_BG
  return "background-color: " .. hex(bg) .. "; color: #dbdee1; font-family: '" .. N.UI_FONT ..
    "'; font-size: " .. (N.CHAT_FONT or 10) .. "pt; padding: 2px 12px 6px 10px;" ..
    (w and (" min-width: " .. w .. "px;") or "") ..
    " qproperty-alignment: 'AlignLeft | AlignBottom'; qproperty-wordWrap: true;" ..
    " qproperty-openExternalLinks: true; qproperty-textInteractionFlags: 'LinksAccessibleByMouse';" ..
    (N.pane_art_css and N.pane_art_css("chat", w, h) or "")
end

-- Qt aligns to the bottom only what fits and cuts off the end of what does not, so only the
-- newest that fit are drawn: measured with the label's size hint, or where Mudlet has none,
-- guessed from the font, generously.
N.WEB_PAD_X, N.WEB_PAD_Y, N.WEB_INDENT, N.WEB_GAP = 22, 8, 15, 9
function N.web_size(t)
  local w, h
  pcall(function() w, h = t.con:get_width(), t.con:get_height() end)
  w = (type(w) == "number" and w > 0) and w or 400
  h = (type(h) == "number" and h > 0) and h or 300
  return w, h
end

-- the height the label's text takes at its width, or nil where Mudlet cannot say
function N.web_measure(t, html)
  if type(getLabelSizeHint) ~= "function" then return nil end
  local w, h = N.web_size(t)
  if t.webMinW ~= w or t.webMinH ~= h then
    t.webMinW, t.webMinH = w, h
    pcall(function() t.web:setStyleSheet(N.web_css(w, h)) ; t.web:resize("100%", "100%") end)
  end
  pcall(echo, t.web.name, html)
  local ok, _, h = pcall(getLabelSizeHint, t.web.name)
  return ok and type(h) == "number" and h or nil
end

function N.web_metrics(t)
  local ok, cw, lh = pcall(calcFontSize, N.CHAT_FONT or 10, N.UI_FONT)
  if not ok or type(cw) ~= "number" then cw, lh = 8, 16 end
  lh = math.ceil((lh or 16) * 1.1)
  local w, h = N.web_size(t)
  local cpl = math.max(10, math.floor((w - N.WEB_PAD_X - N.WEB_INDENT) / cw))
  return cpl, lh, h - N.WEB_PAD_Y
end

local function lines_of(text, cpl)
  return math.max(1, math.ceil(#text * 1.15 / cpl))
end

function N.web_ensure(t)
  if not N.webOn then
    if top(t) then pcall(function() top(t):hide() end) end
    t.webPaused = nil
    return
  end
  -- a label an earlier build put in a scroll box is set aside, the box with it
  if t.webBox then
    pcall(function() t.webBox:hide() end)
    t.webBox, t.web = nil, nil
  end
  if not t.web then
    local name = "NChatWeb_" .. t.name:gsub("[^%w]", "_") .. "_3"
    t.web = Geyser.Label:new({ name = name, x = 0, y = 0, width = "100%", height = "100%" }, t.con)
    t.webOff = 0
    pcall(setLabelWheelCallback, name, function(ev) N.web_wheel(t, ev) end)
  end
  -- wired each time, so a reload's new functions take over
  pcall(function() t.web:setClickCallback(function(ev) N.web_click(t, ev) end) end)
  pcall(function() t.web:setMoveCallback(function(ev) N.web_drag(t, ev) end) end)
  pcall(function() t.web:setReleaseCallback(function(ev) N.web_release(t, ev) end) end)
  t.webMinW, t.webMinH = nil, nil
  pcall(function() t.web:setStyleSheet(N.web_css()) end)
  t.webPaused = nil
  pcall(function() top(t):show() ; t.web:show() end)
  pcall(raiseWindow, top(t).name)
  t.webDirty = true
  if shown(t) then N.web_render(t) end
end

-- up steps back to older messages, down to newer
function N.web_wheel(t, ev)
  local dy = type(ev) == "table" and (ev.angleDeltaY or (type(ev.angleDelta) == "table" and ev.angleDelta.y)) or 0
  dy = tonumber(dy) or 0
  if dy == 0 then return end
  local n = #(t.hist or {})
  local off = (t.webOff or 0) + (dy > 0 and N.WEB_STEP or -N.WEB_STEP)
  t.webOff = math.max(0, math.min(off, math.max(0, n - 1)))
  N.web_render(t)
end

-- a label's text cannot be selected in Mudlet: a right-click copies it instead
function N.web_text(t, from, last)
  local h, out = t.hist or {}, {}
  for i = math.max(1, from), math.min(#h, last) do
    local m = h[i]
    local p = N.chat_parts(m[1], m[2], m[3])
    local who = p.emote and "" or (p.name .. (p.verb ~= "" and (" " .. p.verb) or "") .. ": ")
    out[#out + 1] = "[" .. tostring(m[4]) .. "] " .. who .. p.body
  end
  return table.concat(out, "\n")
end

function N.web_copy(t, all)
  local h = t.hist or {}
  local last = #h - (t.webOff or 0)
  local from = all and 1 or (t.webFirst or math.max(1, last - N.WEB_SHOW + 1))
  pcall(setClipboardText, N.web_text(t, from, last))
end

-- ---- selecting by hand: a press and a drag mark letters, the release copies them; a click
-- clears the mark ----

-- where each drawn message's words start, from the top of the label: the label is aligned to
-- the bottom, so they start where the text from them on, measured, starts
function N.web_tops(t)
  local v = t.webView
  if not v or type(getLabelSizeHint) ~= "function" then return nil end
  local _, H = N.web_size(t)
  local tops = {}
  for k = v.first, #v.ms do
    local h = N.web_measure(t, N.web_html(t, v.ms, k, v.from, v.off, true))
    if not h then return nil end
    tops[k] = H - h + 2
  end
  N.web_draw(t)
  return tops
end

-- the message and the byte a point falls on: above all of them the first one's start, below a
-- message's last line (or in the next one's header) its end
local function spot(t, x, y)
  local v, tops = t.webView, t.webTops
  if not (v and tops and type(y) == "number") then return nil end
  for k = #v.ms, v.first, -1 do
    if tops[k] and y >= tops[k] then
      local m = v.ms[k]
      local body, lines = m.p.body, m.lines
      local _, lh = N.web_textw("x", m.p.emote)
      if not (lines and lh and lh > 0) then return k, 1 end
      local li = math.floor((y - tops[k]) / lh) + 1
      if li > #lines then return k, #body + 1 end
      return k, N.web_col(body, lines[li], (x or 0) - N.WEB_TEXT_X - N.WEB_INDENT, m.p.emote)
    end
  end
  return v.first, 1
end

function N.web_draw(t)
  local v = t.webView
  if v then pcall(echo, t.web.name, N.web_html(t, v.ms, v.first, v.from, v.off)) end
end

-- the selection, start before end: the history index and byte of each, the end's byte excluded
function N.web_sel_range(t)
  local s = t.webSel
  if not s then return nil end
  local ia, ib
  for i, m in ipairs(t.hist or {}) do
    if m == s.a.m then ia = i end
    if m == s.b.m then ib = i end
  end
  if not (ia and ib) then return nil end
  local ca, cb = s.a.c, s.b.c
  if ia > ib or (ia == ib and ca > cb) then ia, ib, ca, cb = ib, ia, cb, ca end
  return ia, ca, ib, cb
end

-- what the selection copies: within one message its letters; across several a line each, with
-- the time and who said it
function N.web_sel_text(t)
  local ia, ca, ib, cb = N.web_sel_range(t)
  if not ia then return nil end
  local function body(i) local m = t.hist[i] ; return N.chat_parts(m[1], m[2], m[3]) end
  if ia == ib then return body(ia).body:sub(ca, cb - 1) end
  local out = {}
  for i = ia, ib do
    local m, p = t.hist[i], body(i)
    local s = p.body:sub(i == ia and ca or 1, i == ib and cb - 1 or -1)
    local who = p.emote and "" or (p.name .. (p.verb ~= "" and (" " .. p.verb) or "") .. ": ")
    out[#out + 1] = "[" .. tostring(m[4]) .. "] " .. who .. s
  end
  return table.concat(out, "\n")
end

function N.web_press(t, ev)
  t.webTops = N.web_tops(t)
  local k, c = spot(t, ev.x, ev.y)
  local v = t.webView
  if not k then
    t.webSel, t.webDrag = nil, false
  else
    t.webSel = { a = { m = v.ms[k].m, c = c }, b = { m = v.ms[k].m, c = c } }
    t.webDrag, t.webMoved = true, false
  end
  N.web_draw(t)
end

function N.web_drag(t, ev)
  if not (t.webDrag and type(ev) == "table") then return end
  if not t.webTops then t.webTops = N.web_tops(t) end
  local k, c = spot(t, ev.x, ev.y)
  local v = t.webView
  if k and v.ms[k] then
    local b = t.webSel.b
    if v.ms[k].m ~= b.m or c ~= b.c then
      t.webSel.b, t.webMoved = { m = v.ms[k].m, c = c }, true
      N.web_draw(t)
    end
  end
end

function N.web_release(t, ev)
  if not t.webDrag then return end
  t.webDrag = false
  local s = t.webSel
  if not s then return end
  -- a click without a drag marks nothing
  if not t.webMoved or (s.a.m == s.b.m and s.a.c == s.b.c) then
    t.webSel = nil
    N.web_draw(t)
    return
  end
  local text = N.web_sel_text(t)
  if text and text ~= "" then pcall(setClipboardText, text) end
end

function N.web_click(t, ev)
  if type(ev) == "table" and ev.button == "LeftButton" then return N.web_press(t, ev) end
  if not (type(ev) == "table" and ev.button == "RightButton") then return end
  if type(MudletBorders) == "table" and MudletBorders.popup then
    local items = {
      { "Select text (console view)", function() N.web_pause(t, true) end },
      { "Copy what is shown", function() N.web_copy(t, false) end },
      { "Copy all " .. #(t.hist or {}) .. " kept", function() N.web_copy(t, true) end },
    }
    if N.msg_menu and #(t.hist or {}) > 0 then
      items[#items + 1] = { "Copy or hide a message ...", function() N.web_pick(t) end }
    end
    MudletBorders.popup(items)
  end
end

-- a label cannot tell which message was clicked: the newest few shown, to pick one from
N.WEB_PICK = 10
function N.web_pick(t)
  local h, items, seen = t.hist or {}, {}, {}
  local last = #h - (t.webOff or 0)
  for i = last, math.max(1, t.webFirst or 1), -1 do
    local m = h[i]
    local p = N.chat_parts(m[1], m[2], m[3])
    local label = (p.notice and "" or (p.name .. ": ")) .. p.body
    if not seen[label] then
      seen[label] = true
      if #label > 60 then label = label:sub(1, 57) .. "..." end
      items[#items + 1] = { label, function() MudletBorders.popup(N.msg_menu(t, m[1], m[2], m[3])) end }
      if #items >= N.WEB_PICK then break end
    end
  end
  MudletBorders.popup(items)
end

-- the console underneath, where text can be selected and copied from Mudlet's own right-click
-- menu (a script cannot read a mouse selection); a click on any tab brings the html back
function N.web_pause(t, on)
  t.webPaused = on or nil
  if not top(t) then return end
  if on then
    pcall(function() top(t):hide() end)
  elseif N.webOn then
    pcall(function() top(t):show() ; t.web:show() end)
    pcall(raiseWindow, top(t).name)
    N.web_render(t)
  end
end

local function header(t, p, ch, at, first)
  local out = { "<div style='margin-top: ", first and "0" or "9", "px;'>",
    "<span style='color: ", colour(p.name), ";'>&#9679;</span>&nbsp;",
    "<b style='color: ", colour(p.name), ";'>", esc(p.name), "</b>" }
  local dim = "<span style='color: #80848e;'>"
  if p.me then out[#out + 1] = dim .. "&nbsp;(you)</span>" end
  if p.verb ~= "" then out[#out + 1] = dim .. "&nbsp;" .. esc(p.verb) .. "</span>" end
  local tagName = p.tag and p.tag:sub(2, -2)
  if (t.name == "All" or p.tag) and tagName ~= p.name then
    out[#out + 1] = "&nbsp;&nbsp;<span style='color: " .. colour(ch) .. ";'>" .. esc(p.tag or ("#" .. ch)) .. "</span>"
  end
  out[#out + 1] = "&nbsp;&nbsp;<span style='color: #80848e; font-size: " .. math.max(7, (N.CHAT_FONT or 10) - 2) ..
    "pt;'>" .. esc(at) .. "</span></div>"
  return table.concat(out)
end

local SEL = "<span style='background-color: #34416a; color: #ffffff;'>"

-- a message's words: in the lines it was broken into, with bytes sa to sb - 1 marked
local function body_html(body, lines, sa, sb)
  if not lines then
    if sa and sa < sb then return SEL .. N.web_links(esc(body)) .. "</span>" end
    return N.web_links(esc(body))
  end
  local out = {}
  for i, ln in ipairs(lines) do
    local s, e = ln[1], ln[2]
    if sa and sa < sb and sb > s and sa <= e then
      local a, b = math.max(sa, s), math.min(sb - 1, e)
      out[i] = N.web_links(esc(body:sub(s, a - 1))) .. SEL .. esc(body:sub(a, b)) .. "</span>" ..
               N.web_links(esc(body:sub(b + 1, e)))
    else
      out[i] = N.web_links(esc(body:sub(s, e)))
    end
  end
  return table.concat(out, "<br>")
end

local function line(p, lines, sa, sb)
  local my = N.st and N.st.name
  local named = my and not p.me and (" " .. p.body:lower() .. " "):find("%f[%w]" .. my:lower() .. "%f[%W]")
  local style = "margin-left: " .. N.WEB_INDENT .. "px;" .. (lines and " white-space: pre;" or "")
  if named then style = style .. " background-color: #3a3322; color: #f0c870;"
  elseif p.emote then style = style .. " color: #b5bac1;"
  else style = style .. " color: #dbdee1;" end
  if p.emote then style = style .. " font-style: italic;" end
  return "<div style='" .. style .. "'>" .. body_html(p.body, lines, sa, sb) .. "</div>"
end

-- ---- the words' own lines: measured in a label of their own, so a point can be a letter ----

N.WEB_TEXT_X = 10              -- the label's left padding; the indent comes on top
N.WEB_SAFE = 4                 -- pixels kept free at a line's end against rounding

local function meter()
  if N.webMeter then return N.webMeter end
  if type(getLabelSizeHint) ~= "function" or type(Geyser) ~= "table" then return nil end
  local ok, l = pcall(function() return Geyser.Label:new({ name = "NChatMeasure", x = 0, y = 0, width = 1, height = 1 }) end)
  if not ok or not l then return nil end
  pcall(function() l:show() ; lowerWindow("NChatMeasure") end)
  N.webMeter, N.webMeterSig = l, nil
  return l
end

-- the width of a piece of text in the chat's font, and the height of a line; nil where Mudlet
-- cannot measure
function N.web_textw(s, italic)
  local l = meter()
  if not l then return nil end
  local sig = tostring(N.UI_FONT) .. "|" .. tostring(N.CHAT_FONT or 10)
  if N.webMeterSig ~= sig then
    N.webMeterSig, N.webW, N.webWrapC, N.webLineH = sig, {}, {}, nil
    pcall(function() l:setStyleSheet("background-color: rgba(0,0,0,0); color: rgba(0,0,0,0); font-family: '" ..
      N.UI_FONT .. "'; font-size: " .. (N.CHAT_FONT or 10) .. "pt; padding: 0px; margin: 0px; qproperty-wordWrap: false;") end)
  end
  local key = (italic and "i" or "n") .. s
  local w = N.webW[key]
  if w then return w, N.webLineH end
  pcall(echo, l.name, "<span style='white-space: pre;" .. (italic and " font-style: italic;" or "") .. "'>" .. esc(s) .. "</span>")
  local ok, pw, ph = pcall(getLabelSizeHint, l.name)
  if not (ok and type(pw) == "number") then return nil end
  N.webW[key] = pw
  if not N.webLineH and s ~= "" and type(ph) == "number" then N.webLineH = ph end
  return pw, N.webLineH
end

-- the start of each letter from byte s to byte e + 1 (a letter may be several bytes)
local function starts(body, s, e)
  local out = {}
  for j = s, e + 1 do
    local b = body:byte(j)
    if not b or b < 0x80 or b >= 0xC0 then out[#out + 1] = j end
  end
  return out
end

-- the most of body[s..] that fits in w pixels, at least one letter: its last byte
local function fit(body, s, e, w, italic)
  local st = starts(body, s, e)
  local lo, hi = 2, #st
  while lo < hi do
    local mid = math.floor((lo + hi + 1) / 2)
    if (N.web_textw(body:sub(s, st[mid] - 1), italic) or 0) <= w then lo = mid else hi = mid - 1 end
  end
  return st[lo] - 1
end

-- a message's words broken at spaces into lines no wider than avail, the way they are drawn:
-- a list of { first byte, last byte }. Nil where Mudlet cannot measure.
function N.web_wrap(body, italic, avail)
  if not N.web_textw(" ", italic) then return nil end
  N.webWrapC = N.webWrapC or {}
  local key = (italic and "i" or "n") .. avail .. "|" .. body
  if N.webWrapC[key] then return N.webWrapC[key] end
  local lines, ls, le, lw, gap = {}, nil, nil, 0, 0
  for a, word, b, sp in body:gmatch("()(%S+)()(%s*)") do
    local ww = N.web_textw(word, italic)
    if ls and lw + gap + ww <= avail then
      le, lw = b - 1, lw + gap + ww
    else
      if ls then lines[#lines + 1] = { ls, le } end
      ls = a
      -- a word wider than a line is cut where it fills one
      while ww > avail and b - 1 > ls do
        local cut = fit(body, ls, b - 2, avail, italic)
        lines[#lines + 1] = { ls, cut }
        ls = cut + 1
        ww = N.web_textw(body:sub(ls, b - 1), italic)
      end
      le, lw = b - 1, ww
    end
    gap = #sp > 0 and N.web_textw(sp, italic) or 0
  end
  if not ls then lines[1] = { 1, #body } else lines[#lines + 1] = { ls, le } end
  N.webWrapC[key] = lines
  return lines
end

-- the byte before which a point x pixels into a line falls, nearest letter edge
function N.web_col(body, ln, x, italic)
  local s, e = ln[1], ln[2]
  if x <= 0 then return s end
  local st = starts(body, s, e)
  local lo, hi = 1, #st
  while lo < hi do
    local mid = math.floor((lo + hi + 1) / 2)
    if (N.web_textw(body:sub(s, st[mid] - 1), italic) or 0) <= x then lo = mid else hi = mid - 1 end
  end
  if lo < #st then
    local w0 = N.web_textw(body:sub(s, st[lo] - 1), italic) or 0
    local w1 = N.web_textw(body:sub(s, st[lo + 1] - 1), italic) or 0
    if x - w0 > w1 - x then lo = lo + 1 end
  end
  return st[lo]
end

-- web addresses as links (in text already escaped, so an & is &amp; and stays in the address)
function N.web_links(s)
  return (s:gsub("(https?://[%w%-%._~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+)", function(url)
    local trail = url:match("[%.,;:!%?%)]+$") or ""
    url = url:sub(1, #url - #trail)
    return "<a href='" .. url:gsub("'", "%%27") .. "' style='color: #00a8fc;'>" .. url .. "</a>" .. trail
  end))
end

-- the messages that may be drawn, each taken apart once, and whether it starts a group
function N.web_msgs(t)
  local h = t.hist or {}
  local off = math.min(t.webOff or 0, math.max(0, #h - 1))
  local last = #h - off
  local from = math.max(1, last - N.WEB_SHOW + 1)
  local ms, lastKey, lastSecs = {}, nil, nil
  for i = from, last do
    local m = h[i]
    local secs = m[5] or 0
    local p = N.chat_parts(m[1], m[2], m[3])
    local key = p.name .. "|" .. p.verb .. "|" .. (p.tag or m[1])
    ms[#ms + 1] = { m = m, p = p, ch = m[1], at = m[4], head = key ~= lastKey or secs - (lastSecs or 0) > N.GROUP_GAP }
    lastKey, lastSecs = key, secs
  end
  return ms, from, off
end

-- the room a message's words have across the label
function N.web_avail(t)
  local w = N.web_size(t)
  return w - N.WEB_TEXT_X - 12 - N.WEB_INDENT - N.WEB_SAFE
end

-- the html from the k-th of them on; the first drawn always has its header, unless `bare`
-- (measuring where a message's own words start)
function N.web_html(t, ms, k0, from, off, bare)
  local out = {}
  if from + k0 - 1 == 1 and t.cmd and N.intro_text and not bare then
    out[1] = "<div style='color: #80848e;'>" .. esc(N.intro_text(t)) .. "</div>"
  end
  local ia, ca, ib, cb = N.web_sel_range(t)
  local avail = N.web_avail(t)
  for k = k0, #ms do
    local m = ms[k]
    local head = (k == k0) and not bare or (k ~= k0 and m.head)
    if head then out[#out + 1] = header(t, m.p, m.ch, m.at, #out == 0) end
    if m.avail ~= avail then m.avail, m.lines = avail, N.web_wrap(m.p.body, m.p.emote, avail) end
    local i = from + k - 1
    local sa, sb
    if ia and i >= ia and i <= ib then
      sa = (i == ia) and ca or 1
      sb = (i == ib) and cb or #m.p.body + 1
    end
    out[#out + 1] = line(m.p, m.lines, sa, sb)
  end
  if off > 0 then
    out[#out + 1] = "<div style='margin-top: 6px; color: #80848e; font-size: 8pt;'>&#9660; " .. off ..
      " newer; the wheel brings them back</div>"
  end
  return table.concat(out)
end

-- where Mudlet cannot measure: the newest that fit by a generous guess
function N.web_guess(t, ms, off)
  local cpl, lh, room = N.web_metrics(t)
  local headH = lh + N.WEB_GAP
  room = room - (off > 0 and lh or 0)
  local used, first = 0, #ms
  for k = #ms, 1, -1 do
    local cost = lines_of(ms[k].p.body, cpl) * lh
    if used + cost + headH > room and k < #ms then break end
    used = used + cost + (ms[k].head and headH or 0)
    first = k
  end
  return first
end

function N.web_render(t)
  if not (t.web and N.webOn) then return end
  t.webDirty = false
  local ms, from, off = N.web_msgs(t)
  if #ms == 0 then
    t.webView = nil
    pcall(echo, t.web.name, N.web_html(t, ms, 1, from, off))
    return
  end
  local _, room = N.web_size(t)
  local fits = function(k) local h = N.web_measure(t, N.web_html(t, ms, k, from, off)) ; return h and h <= room, h end
  local ok1, h1 = fits(1)
  local first
  if h1 == nil then
    first = N.web_guess(t, ms, off)
  elseif ok1 then
    first = 1
  else
    -- the fewest dropped from the front: the newest always drawn, even when it alone is too tall
    local lo, hi = 2, #ms
    while lo < hi do
      local mid = math.floor((lo + hi) / 2)
      if fits(mid) then hi = mid else lo = mid + 1 end
    end
    first = lo
  end
  t.webFirst = from + first - 1
  t.webView, t.webTops = { ms = ms, first = first, from = from, off = off }, nil
  N.web_draw(t)
end

-- a message has been kept in the tab's history: draw it if the tab is in sight
function N.web_put(t)
  if not (t.web and N.webOn) then return end
  -- scrolled back, the view stays on the messages you are reading
  if (t.webOff or 0) > 0 then t.webOff = t.webOff + 1 end
  if shown(t) then N.web_render(t) else t.webDirty = true end
end

function N.web_select(name)
  -- leaving the console view by any tab: those in the chat pane go back to the html
  for n, o in pairs(N.tabs or {}) do
    if o.webPaused and not N.split[n] then N.web_pause(o, false) end
  end
  local t = N.tabs and N.tabs[name]
  if not (t and t.web and N.webOn) then return end
  if t.webDirty then N.web_render(t) end
end

-- a new size fits another number of messages
function N.web_refit()
  for _, t in pairs(N.tabs or {}) do
    if t.web and N.webOn then
      if shown(t) then N.web_render(t) else t.webDirty = true end
    end
  end
end

function N.web_set(on)
  N.webOn = on and true or false
  local fh = io.open(N.web_file(), "w")
  if fh then fh:write(N.webOn and "on" or "off", "\n") ; fh:close() end
  for _, t in pairs(N.tabs or {}) do N.web_ensure(t) end
end

-- after a reload: tabs that exist already get their label
for _, t in pairs(N.tabs or {}) do pcall(N.web_ensure, t) end
