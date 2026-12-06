-- xmlcore: proven tags cut, each class's text told to listeners, lines handed on once cut.
-- The colours are NannyBasics' (basics/tests/test_xmlcolours.lua).
-- Run: luajit analysis/test_xml.lua      (from the client dir)
dofile("analysis/engine_load.lua")
local X = NannyXml

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end
local function span(sps, class)
  for _, s in ipairs(sps) do if s[3] == class then return s end end
end

X.stack, X.open = {}, {}
-- "A " + "boar" + " is here." once cut
local _, _, sp = X.plan("A <monster>boar</monster> is here.")
local s = span(sp, "monster")
eq(s and s[1] == 2 and s[2] == 4, true, "a monster's name: where it stands once the tags are gone")

-- nested: the outer class first
_, _, sp = X.plan("<long>A hall. <misc_in_long>A sword</misc_in_long> lies here.</long>")
eq(sp[1][3] == "long" and sp[2][3] == "misc_in_long", true, "outer class first, inner after")
eq(sp[2][1] == 8 and sp[2][2] == 7, true, "...the inner span on the cut line")

-- a class open across lines: the middle line has no tag but is a span all the same
_, _, sp = X.plan("<long>A long hall")
eq(#X.stack == 1 and X.stack[1] == "long", true, "an open class is carried to the next line")
_, _, sp = X.plan("with pillars on both sides")
eq(span(sp, "long") and span(sp, "long")[2], 26, "a line inside it is a span whole")
_, _, sp = X.plan("and a door.</long> Hm.")
eq(span(sp, "long") and span(sp, "long")[2], 11, "the close ends it mid-line")
eq(#X.stack, 0, "...and nothing is open after")

-- game text naming a known class ("shield <player>: ...") stays open only until the prompt
X.known.player = true
X.plan("shield <player>: cast shield around player")
eq(#X.stack, 1, "a known name in game text opens its class")
X.prompt()
_, _, sp = X.plan("You hit the boar.")
eq(#sp, 0, "...and the prompt ends it, so the next line is not painted")
X.known.player = nil

-- game text with angle brackets is not a class
_, _, sp = X.plan("give <item> to <player>")
eq(#sp, 0, "no proven pair: no span")
X.open = {}

-- whole elements come back with their attributes
local _, empty, _, _, wholes = X.plan('<sound class="combat/default/hit_3*" kind="sound"/>')
eq(empty and wholes[1][1] == "sound" and wholes[1][2]:find("hit_3", 1, true) ~= nil, true,
   "a sound tag: the line is empty, the tag handed on with its attributes")

-- strip: listeners hear each class, line readers get the line, an empty line goes
local heard, lines, deleted = {}, {}, 0
X.listen("t", function(class, text) heard[#heard + 1] = class .. ":" .. text end)
X.on_line("t", function(info) lines[#lines + 1] = info end)
selectSection = function() return true end
replace = function() end
deselect = function() end
deleteLine = function() deleted = deleted + 1 end
line = "<monster>A troll.</monster>" ; X.strip()
eq(heard[1], "monster:A troll.", "a listener hears the class and its text")
eq(#lines == 1 and lines[1].text, "A troll.", "a line reader gets the line once cut")
line = '<sound class="miss"/>' ; X.strip()
eq(deleted, 1, "a line left blank is deleted")
line = "no tags here" ; X.strip()
eq(#lines, 2, "an untagged line outside any class is left alone")
X.listen("t", nil) ; X.on_line("t", nil)

-- a new class opened on one line and closed on the next: the open is cut back on its own line
local buf, cur = {}, 0
local sel
getLineNumber = function() return cur end
moveCursor = function(_, y) cur = y return buf[y] ~= nil end
moveCursorEnd = function() cur = #buf end
selectSection = function(x, n) sel = { cur, x, n } return true end
getSelection = function() return buf[sel[1]]:sub(sel[2] + 1, sel[2] + sel[3]) end
replace = function(t) local l = buf[sel[1]] ; buf[sel[1]] = l:sub(1, sel[2]) .. t .. l:sub(sel[2] + sel[3] + 1) end
local function show(l) buf[#buf + 1] = l ; cur = #buf ; line = l ; X.strip() end
show("<club_dyers_low>[Dyers] Ilse lost connection to")
show("a gagged line in between")
table.remove(buf, 2)                        -- a trigger deleted it
show("    NannyMUD.</club_dyers_low>")
eq(buf[1], "[Dyers] Ilse lost connection to", "the open tag goes once the next line proves it")
eq(buf[2], "    NannyMUD.", "...and the close on its own line")
eq(cur, #buf, "the cursor is back on the line being read")
moveCursor, moveCursorEnd, getSelection, getLineNumber = nil, nil, nil, nil

-- å, ä and ö are two bytes but one console column: the cuts and spans are in columns
local cuts, spansAt = {}, {}
selectSection = function(x, n) cuts[#cuts + 1] = x .. "+" .. n return true end
X.on_line("t", function(info) spansAt = info.spans end)
line = "<said>Jobbigt när hans script går sönder...</said>" ; X.strip()
X.on_line("t", nil)
eq(cuts[1], "43+7", "the close after ä, å and ö is cut at its column")
eq(cuts[2], "0+6", "...the open at the start")
eq(spansAt[1] and (spansAt[1][1] .. "+" .. spansAt[1][2]), "0+37", "...and the span is counted in columns")
eq(X.col("ö🙂x", 6), 3, "a 4-byte character is two columns, as Mudlet counts them")
cuts = {}
line = "Dewynjr says: <said>snart kommer du tyvärr förlora stadens gunst :)</said>" ; X.strip()
eq(cuts[1], "67+7", "a say opened mid-line: the close after ä and ö is cut at its column")
eq(cuts[2], "14+6", "...the open after the name")
cuts = {}
getCurrentLine = function() return line:gsub("Ã¤", "ä"):gsub("Ã¶", "ö") end
line = "Dewynjr says: <said>snart kommer du tyvÃ¤rr fÃ¶rlora stadens gunst :)</said>" ; X.strip()
getCurrentLine = nil
eq(cuts[1], "67+7", "an encoding repair before us: the close is cut where the console has it")
selectSection = function() return true end
replace = function() end

-- untag: a channel message from GMCP, tags cut, its own brackets kept, nothing learned
local stack = #X.stack
eq(X.untag("<club_tailors_low>(>Tailors Info<) Ilse enters.</club_tailors_low>"),
   "(>Tailors Info<) Ilse enters.", "untag: a pair in the text is cut, the text's own <> stay")
eq(X.untag("give <item> to <player>"), "give <item> to <player>", "untag: no proof, no cut")
eq(X.known.club_tailors_low, nil, "untag learns no names")
local club = "<Body Builders_low>[BB] Gruff joined the club!</Body Builders_low>"
eq(X.untag(club), "[BB] Gruff joined the club!", "a class with a space in its name is cut from a channel message")
local _, _, csp, ctext = X.plan(club)
eq(ctext, "[BB] Gruff joined the club!", "...and from a line")
eq(csp[1] and csp[1][3], "Body Builders_low", "...the class named in full")
X.known["Body Builders_low"] = nil
eq(X.untag('<sound class="a b"/>x'), "x", "a tag with attributes keeps its short name")
eq(#X.stack, stack, "...and leaves the console's open classes alone")

print(string.format("test_xml: %d check(s), %d failure(s)", checks, fail))
os.exit(fail > 0 and 1 or 0)
