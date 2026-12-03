local script = debug.getinfo(1, "S").source:match("^@(.*)$") or "tests/load.lua"
local testsDir = script:match("^(.*)/[^/]*$") or "."
local args = {}
for _, a in ipairs(arg or {}) do
  local k, v = a:match("^%-%-(%w+)=(.*)$")
  if k then args[k] = v else args[#args + 1] = a end
end
local root = args[1] or (testsDir .. "/..")
local flavor = args.flavor or "classic_era"
local verbose = args.verbose == "1"

package.path = testsDir .. "/mock/?.lua;" .. package.path
local W = require("wow")

local started = os.clock()
local ADDON = args.addon or "Arcana"
local G = W.setup({ flavor = flavor, addon = ADDON })
local ns = {}

local results = { pass = 0, fail = 0, failures = {}, loadErrors = {} }
local function check(name, ok, detail)
  if ok then
    results.pass = results.pass + 1
    if verbose then print("ok   " .. name) end
  else
    results.fail = results.fail + 1
    local line = name .. (detail and ("  [" .. tostring(detail) .. "]") or "")
    results.failures[#results.failures + 1] = line
    print("FAIL " .. line)
  end
  return ok
end

local function step(name, fn)
  local before = #W.log.errors
  local ok, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end)
  if not ok then check(name .. " ran without error", false, err) end
  local new = {}
  for i = before + 1, #W.log.errors do new[#new + 1] = W.log.errors[i] end
  if #new > 0 then
    for _, e in ipairs(new) do check(name .. " raised no handler errors", false, e) end
  end
  return ok
end

local function status(c) return c and c.status or "nil" end

local tocName = ADDON .. ".toc"
local toc = io.open(root .. "/" .. tocName)
local tocText = toc and toc:read("*a")
if toc then toc:close() end
local savedVars = {}
if tocText then
  local sv = tocText:match("##%s*SavedVariables%s*:%s*([^\r\n]*)") or ""
  for name in sv:gmatch("[^,%s]+") do savedVars[name] = true end
  local svc = tocText:match("##%s*SavedVariablesPerCharacter%s*:%s*([^\r\n]*)") or ""
  for name in svc:gmatch("[^,%s]+") do savedVars[name] = true end
end

local function findOrphans(listedFiles)
  local listed = {}
  for _, file in ipairs(listedFiles) do listed[file:lower()] = true end
  local orphans = {}
  local finder = io.popen('cd "' .. root .. '" && find . -name "*.lua" -not -path "./tests/*" -not -path "./Libs/*" ' ..
    '-not -path "./.git/*" -not -path "./.release/*" 2>/dev/null')
  if finder then
    for path in finder:lines() do
      local rel = path:gsub("^%./", "")
      if not listed[rel:lower()] then orphans[#orphans + 1] = rel end
    end
    finder:close()
  end
  table.sort(orphans)
  return orphans
end

local tocFiles = W.readToc(root, tocName) or {}
local orphanList = findOrphans(tocFiles)
local override
if args.orphans == "1" and #orphanList > 0 then
  override = {}
  for _, f in ipairs(tocFiles) do override[#override + 1] = f end
  for _, orphan in ipairs(orphanList) do
    local dir = orphan:match("^(.*)/") or ""
    local at = #override + 1
    for i = #override, 1, -1 do
      if (override[i]:match("^(.*)/") or "") == dir then at = i + 1 break end
    end
    table.insert(override, at, orphan)
  end
  print("loading " .. #orphanList .. " files missing from the toc, each after the last toc file in its folder")
end

local loaded, meta = W.loadToc(root, tocName, ns, override)
if not loaded then
  check("toc readable", false, meta)
  print(string.format("arcana load test (%s): %d passed, %d failed", flavor, results.pass, results.fail))
  os.exit(1)
end
local fileCount, missing = 0, 0
for _, entry in ipairs(loaded) do
  if entry.error then
    if tostring(entry.error):find("No such file") or tostring(entry.error):find("cannot open") then
      missing = missing + 1
      check("toc file present: " .. entry.file, false, "listed in toc but missing on disk")
    else
      results.loadErrors[#results.loadErrors + 1] = entry
      check("load " .. entry.file, false, entry.error)
    end
  elseif not entry.skipped then
    fileCount = fileCount + 1
  end
end
check("every toc lua file loaded", fileCount + missing + #results.loadErrors == #loaded, fileCount .. "/" .. #loaded)

check("every addon lua file is listed in the toc", #orphanList == 0, table.concat(orphanList, ", "))

step("ADDON_LOADED", function() W.fire("ADDON_LOADED", ADDON) end)
check("saved variables created", type(rawget(G, "ArcanaDB")) == "table")
check("ns.settings bound", type(ns.settings) == "table")

local me = W.state.players[W.state.player]
me.faction, me.race, me.level = "Horde", "Troll", 60
W.state.zone = "Undercity"
W.state.realm = "Realm"
W.learn(11417, "Portal: Orgrimmar")
W.learn(11418, "Portal: Undercity")
W.learn(3567, "Teleport: Orgrimmar")
W.learn(10140, "Conjure Water")
W.learn(28612, "Conjure Food")
W.learn(10157, "Arcane Intellect")
W.addBagItem(0, 1, 8079, 20)
W.addBagItem(0, 2, 8079, 20)
W.addBagItem(0, 3, 17032, 5)
W.state.bags[1] = { size = 16, slots = {} }
W.state.itemNames[8079] = "Conjured Crystal Water"
W.state.itemNames[17032] = "Rune of Portals"
W.state.channels = { { id = 1, name = "General - Undercity" }, { id = 2, name = "Trade - City" } }

W.state.loggedIn = true
step("PLAYER_LOGIN", function() W.fire("PLAYER_LOGIN") end)
step("PLAYER_ENTERING_WORLD", function() W.fire("PLAYER_ENTERING_WORLD", true, false) end)
step("SPELLS_CHANGED", function() W.fire("SPELLS_CHANGED") end)
step("timers after login", function() W.advance(1) end)

local next = rawget(G, "ArcanaNextButton")
check("helper next button exists", next ~= nil)
check("helper frame exists", rawget(G, "ArcanaHelper") ~= nil)
check("main window exists", rawget(G, "ArcanaMain") ~= nil)
check("slash registered", type(G.SlashCmdList.ARCANA) == "function")
check("next button is secure", next and W.S(next).protected == true)

local portals = ns.Spells and ns.Spells.Portals and ns.Spells.Portals() or {}
check("portals detected from spellbook", #portals == 2, #portals)

local function sourceOf(file)
  local f = io.open(root .. "/" .. file)
  if not f then return "" end
  local text = f:read("*a")
  f:close()
  return text
end

local subcommands, seen = {}, {}
for _, entry in ipairs(loaded) do
  local text = sourceOf(entry.file)
  if text:find("SlashCmdList") then
    for cmd in text:gmatch('cmd%s*==%s*"([%w_]+)"') do
      if not seen[cmd] then seen[cmd] = true subcommands[#subcommands + 1] = cmd end
    end
    local pages = text:match("PAGES%s*=%s*(%b{})")
    if pages then
      for cmd in pages:gmatch("([%w_]+)%s*=") do
        if not seen[cmd] then seen[cmd] = true subcommands[#subcommands + 1] = cmd end
      end
    end
  end
end
check("slash subcommands discovered", #subcommands > 0, #subcommands)

local SLASH_ARGS = {
  price = { "portal 40s", "water 25s", "food 25s", "55s", "nonsense" },
  add = { "Walkin orgrimmar", "Walkin2" },
  block = { "Walkin2" },
  unblock = { "Walkin2" },
}
local slashRuns = 0
local function slash(line)
  local before = #W.log.errors
  local found, ok = W.slash(line)
  slashRuns = slashRuns + 1
  check("slash " .. line .. " is registered", found)
  local errs = {}
  for i = before + 1, #W.log.errors do errs[#errs + 1] = W.log.errors[i] end
  check("slash " .. line .. " runs clean", ok and #errs == 0, errs[1])
end

slash("/arcana")
slash("/arcana")
slash("/arc help")
for _, cmd in ipairs(subcommands) do
  local variants = SLASH_ARGS[cmd] or { "" }
  for _, a in ipairs(variants) do slash(("/arcana " .. cmd .. " " .. a):gsub("%s+$", "")) end
end
W.advance(1)
check("slash price portal kept", ns.settings.prices.portal == 5500 or ns.settings.prices.portal == 4000,
  ns.settings.prices.portal)
ns.settings.prices.portal = 4000
ns.settings.prices.water = 2500
ns.settings.prices.food = 2500
for _, c in ipairs(ns.Customers.All()) do ns.Customers.Remove(c) end
W.advance(1)
if ns.settings.open then slash("/arcana close") end
slash("/arcana open")
check("shop open after /arcana open", ns.settings.open == true)

local FOREVER = flavor == "forever"
local function person(first, second, extra)
  local p = extra
  p.name = first
  if FOREVER then
    p.realm = second
    p.chatName = first .. " " .. second
  else
    p.realm = nil
    p.chatName = first .. "-Realm"
  end
  W.addPlayer(p)
  W.state.players[p.chatName] = p
  W.state.players[first] = nil
  return p.chatName
end

local buyerKey = person("Buyer", "Stormborn", { class = "WARRIOR", className = "Warrior", race = "Orc",
  faction = "Horde", guid = "Player-1-0000B0B0", nearby = false })

local trail = {}
local function mark(c) trail[#trail + 1] = status(c) end

step("CHAT_MSG_CHANNEL WTB", function()
  W.fire("CHAT_MSG_CHANNEL", "WTB port to Orgrimmar", buyerKey, "", "2. Trade - City", buyerKey, "", 2, 2,
    "Trade - City", 0, 101, "Player-1-0000B0B0")
end)
W.advance(0.2)
local c = ns.Customers.Find(buyerKey)
check("buyer queued from trade chat", c ~= nil, ns.Customers.Count())
if not c then
  for _, x in ipairs(ns.Customers.All()) do print("  queued: " .. tostring(x.name)) end
end
c = c or {}
mark(c)
check("buyer is the active customer", ns.Customers.Active() == c, ns.Customers.Active() and ns.Customers.Active().name)
check("destination parsed", c.dest == "orgrimmar", c.dest)
check("class from guid", c.class == "WARRIOR", c.class)
check("chat ping played", #W.log.sounds >= 1, #W.log.sounds)

local function nextStep()
  local s = ns.Helper and ns.Helper.Step and ns.Helper.Step()
  return s and s.id
end

if ns.Helper and ns.Helper.Frame and ns.Helper.Frame() and not ns.Helper.Frame():IsShown() then
  ns.Helper.SetShown(true)
  W.advance(0.2)
end
W.advance(0.2)

check("first step is whisper", nextStep() == "whisper", nextStep())
local sentBefore = #W.log.sent
step("click next (whisper)", function() W.click(next) end)
W.advance(0.2)
local whisper = W.log.sent[sentBefore + 1]
check("whisper sent to buyer", whisper and whisper.type == "WHISPER" and whisper.target == buyerKey,
  whisper and (whisper.type .. " " .. tostring(whisper.target)))
check("whisper quotes price and city", whisper and whisper.text:find("40s") and whisper.text:find("Orgrimmar"),
  whisper and whisper.text)
mark(c)
check("status whispered", c.status == "whispered", c.status)

check("second step is invite", nextStep() == "invite", nextStep())
step("click next (invite)", function() W.click(next) end)
W.advance(0.2)
check("invite sent", #W.log.invites == 1 and W.log.invites[1].name == buyerKey, W.log.invites[1] and W.log.invites[1].name)
check("invite came from a hardware event", W.log.invites[1] and W.log.invites[1].hardware == true)
mark(c)
check("status invited", c.status == "invited", c.status)
check("step waits for join", nextStep() == "waitjoin", nextStep())

W.setGroup({ buyerKey })
step("GROUP_ROSTER_UPDATE join", function() W.fire("GROUP_ROSTER_UPDATE") end)
W.advance(0.2)
mark(c)
check("status joined", c.status == "joined" and c.inGroup == true, c.status)
check("step is cast", nextStep() == "cast", nextStep())
W.advance(1.1)
local attrs = next and W.S(next).attrs or {}
check("next button armed with Portal: Orgrimmar", attrs.type == "spell" and attrs.spell == 11417,
  tostring(attrs.type) .. " " .. tostring(attrs.spell))
step("click next (cast)", function() W.click(next) end)
check("secure click cast the portal", W.log.casts[#W.log.casts] and W.log.casts[#W.log.casts].spell == 11417)

step("UNIT_SPELLCAST_SUCCEEDED portal", function()
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-0000-0000-11417", 11417)
end)
W.advance(0.2)
mark(c)
check("status ported", c.status == "ported" and c.ported == true, c.status)
check("step is trade", nextStep() == "trade", nextStep())

local price = ns.settings.prices.portal
local tip = 50000
step("TRADE_SHOW", function() W.openTrade(buyerKey) end)
W.advance(0.2)
check("trade linked to buyer", ns.Service.TradeCustomer() == c)
step("TRADE_MONEY_CHANGED 5g tip", function()
  W.state.trade.targetMoney = price + tip
  W.fire("TRADE_MONEY_CHANGED")
end)
check("offered amount tracked", c.offered == price + tip, c.offered)
check("step is accept", nextStep() == "accept", nextStep())
step("TRADE_ACCEPT_UPDATE", function() W.fire("TRADE_ACCEPT_UPDATE", 0, 1) end)
step("TRADE_ACCEPT_UPDATE both", function() W.fire("TRADE_ACCEPT_UPDATE", 1, 1) end)
local moneyBefore = W.state.money
step("trade completes (UI_INFO_MESSAGE, TRADE_CLOSED, PLAYER_MONEY)", function() W.completeTrade() end)
W.advance(1)
check("money moved", W.state.money == moneyBefore + price + tip)
mark(c)
check("status paid", c.status == "paid", c.status)
check("paid amount", c.paid == price + tip, c.paid)
check("tip computed", c.tip == tip, c.tip)

local sales = ns.db and ns.db.ledger and ns.db.ledger.sales or {}
local sale = sales[#sales]
check("one sale in ledger", #sales == 1, #sales)
check("sale attributed to Buyer", sale and sale.n and sale.n:lower():find("^buyer") ~= nil, sale and sale.n)
check("sale tip is 5g", sale and sale.tip == tip, sale and sale.tip)
check("sale total", sale and sale.p == price + tip, sale and sale.p)
local hist = ns.ledger and ns.ledger:History(c.name)
check("customer history tips 5g", hist and hist.tips == tip, hist and hist.tips)
local tippers = ns.ledger and ns.ledger:TopTippers(0, G.time() + 1, 5) or {}
check("top tipper is Buyer with 5g", tippers[1] and tippers[1].tips == tip and tippers[1].name:lower():find("^buyer"),
  tippers[1] and (tippers[1].name .. " " .. tippers[1].tips))
local earned, sessionTips = ns.Session.Earned()
check("session earnings", earned == price + tip and sessionTips == tip, earned .. "/" .. sessionTips)
check("step is thank", nextStep() == "thank", nextStep())

W.setGroup({})
step("GROUP_ROSTER_UPDATE leave", function() W.fire("GROUP_ROSTER_UPDATE") end)
W.advance(0.2)
mark(c)
check("left group recorded", c.inGroup == false)
check("still owes a thank you", nextStep() == "thank", nextStep())
local thanksBefore = #W.log.sent
step("click next (thank)", function() W.click(next) end)
W.advance(0.2)
check("thanks whisper sent", #W.log.sent == thanksBefore + 1 and W.log.sent[#W.log.sent].type == "WHISPER")
mark(c)
check("status done", c.status == "done", c.status)
check("no uninvite once the buyer already left", #W.log.uninvites == 0, #W.log.uninvites)

local want = { "new", "whispered", "invited", "joined", "ported", "paid", "paid", "done" }
check("state trail", table.concat(trail, ">") == table.concat(want, ">"), table.concat(trail, ">"))

step("click next (done)", function() W.click(next) end)
W.advance(25)
check("finished customer leaves the queue", ns.Customers.Find(buyerKey) == nil)

local secondKey = person("Second", "Ashveil", { class = "ROGUE", race = "Undead", faction = "Horde",
  guid = "Player-1-0000C0C0" })
step("second request", function()
  W.fire("CHAT_MSG_CHANNEL", "wtb port uc", secondKey, "", "2. Trade - City", secondKey, "", 2, 2, "Trade - City",
    0, 102, "Player-1-0000C0C0")
end)
W.advance(0.2)
local c2 = ns.Customers.Find(secondKey)
check("second customer queued", c2 ~= nil)
if c2 then
  ns.Customers.SetActive(c2)
  c2.whispered = true
  c2.status = "joined"
  c2.inGroup = true
  W.setGroup({ secondKey })
  W.advance(1.1)
end

check("next button armed for Undercity before combat", W.S(next).attrs.spell == 11418, W.S(next).attrs.spell)
W.setCombat(true)
local blockedBefore = #W.log.blocked
if c2 then c2.dest = "orgrimmar" end
step("refresh in combat with new destination", function()
  ns.Changed()
  W.advance(1.1)
end)
check("secure attribute deferred in combat", W.S(next).attrs.spell == 11418, W.S(next).attrs.spell)
step("toggle main window in combat", function() W.hardware(function() ns.UI.Toggle() end) end)
step("toggle helper in combat", function() W.hardware(function() ns.Helper.Toggle() end) end)
step("slash in combat", function() W.slash("/arcana services") end)
check("no protected action blocked in combat", #W.log.blocked == blockedBefore,
  W.log.blocked[blockedBefore + 1] and (W.log.blocked[blockedBefore + 1].what .. " at " .. W.log.blocked[blockedBefore + 1].at))
local helperShownInCombat = ns.Helper.Frame():IsShown()
W.setCombat(false)
W.advance(1.1)
check("deferred secure attribute applied after combat", W.S(next).attrs.spell == 11417, W.S(next).attrs.spell)
check("deferred helper toggle applied after combat", ns.Helper.Frame():IsShown() ~= helperShownInCombat)
if not ns.Helper.Frame():IsShown() then ns.Helper.SetShown(true) W.advance(1.1) end

check("helper visible before the stale-queue case", ns.Helper.Frame():IsShown())
check("second customer active before the stale-queue case", ns.Customers.Active() == c2,
  ns.Customers.Active() and ns.Customers.Active().name)
check("button armed for Orgrimmar before the stale-queue case", W.S(next).attrs.spell == 11417, W.S(next).attrs.spell)
W.setCombat(true)
if c2 then c2.dest = "undercity" end
step("combat: destination changes", function() ns.Changed() W.advance(1.1) end)
check("combat: helper wants Undercity", nextStep() == "cast" and c2 and c2.dest == "undercity")
if c2 then c2.dest = "orgrimmar" end
step("combat: destination changes back", function() ns.Changed() W.advance(1.1) end)
W.setCombat(false)
W.advance(1.1)
check("after combat the button matches the customer's final destination", W.S(next).attrs.spell == 11417,
  "armed " .. tostring(W.S(next).attrs.spell) .. ", customer wants 11417")
if not ns.Helper.Frame():IsShown() then ns.Helper.SetShown(true) end

W.setCombat(true)
if c2 then c2.dest = "undercity" end
step("combat: change then revert, read right after combat", function() ns.Changed() W.advance(1.1) end)
if c2 then c2.dest = "orgrimmar" end
step("combat: revert", function() ns.Changed() W.advance(1.1) end)
W.setCombat(false)
local staleAtRegen = W.S(next).attrs.spell
W.advance(0.1)
check("button matches the customer within 0.1s of combat ending", W.S(next).attrs.spell == 11417,
  "armed " .. tostring(W.S(next).attrs.spell) .. ", customer wants 11417")
check("PLAYER_REGEN_ENABLED does not replay a superseded attribute", staleAtRegen == 11417,
  "regen applied " .. tostring(staleAtRegen) .. " although the customer was back on 11417")
W.advance(1.1)

step("hide helper, customer changes destination", function()
  ns.Helper.SetShown(false)
  W.advance(0.2)
  if c2 then c2.dest = "undercity" end
  ns.Changed()
  W.advance(1.1)
end)
local castsBefore = #W.log.casts
step("keybind CLICK ArcanaNextButton with helper hidden", function() W.click(next) end)
local cast = W.log.casts[castsBefore + 1]
check("keybind with hidden helper casts the active customer's portal", cast and cast.spell == 11418,
  cast and ("cast " .. tostring(cast.spell) .. ", customer wants 11418") or "nothing cast")
if c2 then c2.dest = "orgrimmar" end
ns.Helper.SetShown(true)
W.advance(1.1)
local thirdKey = person("Third", "Duskmere", { class = "PRIEST", race = "Troll", faction = "Horde",
  guid = "Player-1-0000D0D0" })
step("hidden helper, new customer becomes active", function()
  ns.Helper.SetShown(false)
  W.advance(0.2)
  W.fire("CHAT_MSG_CHANNEL", "wtb port org", thirdKey, "", "2. Trade - City", thirdKey, "", 2, 2, "Trade - City", 0,
    104, "Player-1-0000D0D0")
  W.advance(0.2)
  local c3 = ns.Customers.Find(thirdKey)
  if c3 then ns.Customers.SetActive(c3) end
  W.advance(1.1)
end)
local whispersBefore = #W.log.sent
local castsBefore3 = #W.log.casts
step("keybind next with helper hidden and a fresh customer", function() W.click(next) end)
W.advance(0.2)
local w3 = W.log.sent[whispersBefore + 1]
local stray = W.log.casts[castsBefore3 + 1]
check("keybind with hidden helper runs the fresh customer's whisper step", w3 and w3.target == thirdKey,
  w3 and ("whispered " .. tostring(w3.target)) or ("nothing sent" .. (stray and (", cast " .. tostring(stray.spell)) or "")))
local c3 = ns.Customers.Find(thirdKey)
if c3 then ns.Customers.Remove(c3) end
if c2 then ns.Customers.SetActive(c2) end

local adSent = #W.log.sent
local blockedBeforeAd = #W.log.blocked
local okNoHw = ns.Service.PostAd()
local expectedBlock = W.log.blocked[blockedBeforeAd + 1]
check("ad without hardware event is refused, not sent", okNoHw ~= true and #W.log.sent == adSent)
check("blocked public post recorded", W.log.blocked[#W.log.blocked] and
  W.log.blocked[#W.log.blocked].what:find("SendChatMessage") ~= nil)
W.advance(200)
step("ad from keybinding", function() W.hardware(function() G.Arcana.PostAd() end) end)
local ad = W.log.sent[#W.log.sent]
check("ad posted to trade channel", ad and ad.type == "CHANNEL" and tonumber(ad.target) == 2,
  ad and (ad.type .. " " .. tostring(ad.target)))
step("ad again right away", function() W.hardware(function() G.Arcana.PostAd() end) end)
check("ad rate limited", W.log.sent[#W.log.sent] == ad)

step("supplies request", function()
  W.fire("CHAT_MSG_WHISPER", "can i buy 2 stacks of water", secondKey, "", "", secondKey, "", 0, 0, "", 0, 103,
    "Player-1-0000C0C0")
end)
W.advance(0.3)
step("trade with supplies buyer", function()
  W.openTrade(secondKey)
  W.advance(0.3)
  W.hardware(function() ns.Service.Fill() end)
  W.advance(3)
end)
local placed = 0
for _, it in pairs(W.state.trade.player) do placed = placed + it.count end
check("fill put water in the trade", placed > 0, placed)
step("cancel trade", function()
  W.state.trade.open = false
  W.fire("TRADE_REQUEST_CANCEL")
  W.fire("TRADE_CLOSED")
  W.advance(1)
end)
G.ClearCursor()

step("merchant restock", function()
  W.state.merchant = { { itemID = 17032, price = 2000 }, { itemID = 17020, price = 1000 } }
  W.state.itemNames[17020] = "Arcane Powder"
  W.fire("MERCHANT_SHOW")
  W.advance(0.5)
  local restock = rawget(G, "ArcanaRestock")
  if restock and restock:IsShown() then
    for _, child in ipairs({ restock:GetChildren() }) do
      if child:GetObjectType() == "Button" then W.click(child) end
    end
  end
  W.fire("MERCHANT_CLOSED")
end)

step("drink reminder", function()
  me.mana = 500
  W.setCombat(true)
  W.setCombat(false)
  W.advance(2)
end)

step("CHAT_MSG_SYSTEM decline", function()
  W.fire("CHAT_MSG_SYSTEM", string.format(G.ERR_DECLINE_GROUP_S, secondKey))
end)
step("CVAR_UPDATE", function() W.fire("CVAR_UPDATE", "ActionButtonUseKeyDown", "0") end)
step("BAG_UPDATE_DELAYED", function() W.fire("BAG_UPDATE_DELAYED") end)
step("PLAYER_LEVEL_UP", function() W.fire("PLAYER_LEVEL_UP", 60) end)

local main = rawget(G, "ArcanaMain")
step("open each main page", function()
  if main and not main:IsShown() then W.hardware(function() ns.UI.Toggle() end) end
  for _, page in ipairs({ "queue", "customers", "services", "earnings", "log", "settings" }) do
    W.hardware(function() ns.UI.Toggle(page) end)
    W.advance(1.1)
  end
end)

local function whispersSince(n)
  local out = {}
  for i = n + 1, #W.log.sent do
    if W.log.sent[i].type == "WHISPER" then out[#out + 1] = W.log.sent[i] end
  end
  return out
end
local function clearQueue()
  if ns.Customers.Batch() then ns.Customers.EndBatch() end
  local all = {}
  for i, q in ipairs(ns.Customers.All()) do all[i] = q end
  for _, q in ipairs(all) do ns.Customers.Remove(q) end
  W.advance(0.2)
end
local function chatBuyer(key, text, guid)
  W.fire("CHAT_MSG_CHANNEL", text, key, "", "2. Trade - City", key, "", 2, 2, "Trade - City", 0, 300, guid)
end
local function whisperFrom(key, text, guid)
  W.fire("CHAT_MSG_WHISPER", text, key, "", "", key, "", 0, 0, "", 0, 301, guid)
end
local guidN = 0
local function buyer(first, second)
  guidN = guidN + 1
  local guid = string.format("Player-1-00E%05X", guidN)
  return person(first, second, { class = "MAGE", race = "Orc", faction = "Horde", guid = guid }), guid
end

for _, f in ipairs(ns.FEATURES) do
  check("feature " .. f.key .. " default " .. tostring(f.default), ns.settings.features[f.key] == f.default,
    tostring(ns.settings.features[f.key]))
end
for _, key in ipairs({ "queueReply", "priceReply", "busy", "sync" }) do
  check("feature " .. key .. " is off by default", ns.settings.features[key] == false)
end

local settingsPage = ns.UI.Page("settings")
step("open Settings > Features", function()
  W.hardware(function() ns.UI.Toggle("settings") end)
  settingsPage:Select("features")
end)
local featurePage = settingsPage.subs.features
check("features sub page lists every toggle", featurePage and featurePage.toggles and (function()
  for _, f in ipairs(ns.FEATURES) do if not featurePage.toggles[f.key] then return false end end
  return true
end)())
for _, f in ipairs(ns.FEATURES) do
  local toggle = featurePage.toggles[f.key]
  local before = ns.settings.features[f.key]
  local okFlip = step("flip feature " .. f.key, function()
    W.click(toggle)
    W.advance(0.2)
    ns.Helper.Refresh()
    ns.UI.Refresh()
    W.click(toggle)
    W.advance(0.2)
  end)
  check("feature " .. f.key .. " flips and restores", okFlip and ns.settings.features[f.key] == before)
  check("feature " .. f.key .. " has a description", toggle.desc and toggle.desc:GetText() ~= "")
end

clearQueue()
local sentOff, addonOff = #W.log.sent, #W.log.addon
step("toggles off: buyers, price asks and claims", function()
  for i = 1, 4 do
    local key, guid = buyer("Offa" .. string.char(96 + i), "Quietvale")
    chatBuyer(key, "wtb port to orgrimmar", guid)
    W.advance(0.1)
  end
  local key, guid = buyer("Pricey", "Quietvale")
  whisperFrom(key, "how much for port", guid)
  W.advance(10)
end)
check("with auto toggles off nothing is whispered", #W.log.sent == sentOff, #W.log.sent - sentOff)
check("with sync off no addon messages", #W.log.addon == addonOff, #W.log.addon - addonOff)
check("queued buyers while toggles off", ns.Customers.Count() >= 4, ns.Customers.Count())

clearQueue()
ns.settings.features.queueReply = true
local qBefore = #W.log.sent
local qKeys = {}
step("queue replies on: four buyers at once", function()
  for i = 1, 4 do
    local key, guid = buyer("Queue" .. string.char(96 + i), "Linehold")
    qKeys[i] = key
    chatBuyer(key, "wtb port to undercity", guid)
  end
end)
local firstBurst = #whispersSince(qBefore)
check("queue replies are rate limited to one at once", firstBurst <= 1, firstBurst)
W.advance(0.6)
check("queue replies at most one per second", #whispersSince(qBefore) <= 1, #whispersSince(qBefore))
W.advance(5)
local qw = whispersSince(qBefore)
check("queue replies to everyone behind the active buyer", #qw == 3, #qw)
check("queue reply names the place in line", qw[1] and qw[1].text:find("#2") ~= nil, qw[1] and qw[1].text)
check("queue reply skips the active buyer", (function()
  for _, w in ipairs(qw) do if w.target == qKeys[1] then return false end end
  return true
end)())
local qAgain = #W.log.sent
step("same buyer asks again", function()
  local q4 = ns.Customers.Find(qKeys[4])
  if q4 then ns.Customers.Remove(q4) end
  whisperFrom(qKeys[4], "port uc pls", nil)
  W.advance(5)
end)
check("queue reply is once per customer", #W.log.sent == qAgain, #W.log.sent - qAgain)
ns.settings.features.queueReply = false

clearQueue()
ns.settings.features.priceReply = true
local pBefore = #W.log.sent
local pKey = buyer("Asker", "Coinmoor")
step("price whisper", function()
  whisperFrom(pKey, "how much for port", nil)
  W.advance(2)
  whisperFrom(pKey, "price?", nil)
  W.advance(2)
end)
local pw = whispersSince(pBefore)
check("price reply sent once", #pw == 1, #pw)
check("price reply lists the portal price", pw[1] and pw[1].target == pKey and pw[1].text:find("40s") ~= nil,
  pw[1] and pw[1].text)
local pNo = #W.log.sent
step("non price whisper", function()
  local k = buyer("Plain", "Coinmoor")
  whisperFrom(k, "port to uc pls", nil)
  W.advance(2)
end)
check("price reply ignores other whispers", #W.log.sent == pNo, #W.log.sent - pNo)
ns.settings.features.priceReply = false

clearQueue()
ns.settings.features.busy = true
local helperFrame = ns.Helper.Frame()
ns.Helper.SetShown(true)
W.advance(0.2)
step("busy via keybind", function() W.hardware(function() G.Arcana.ToggleBusy() end) end)
W.advance(0.2)
ns.Helper.Refresh()
check("busy state on", ns.Customers.Busy() == true)
check("helper title shows BUSY", helperFrame.title:GetText():find("BUSY") ~= nil, helperFrame.title:GetText())
check("helper busy button shown", helperFrame.busy:IsShown())
local bBefore = #W.log.sent
local bKey, bGuid = buyer("Waiter", "Brbton")
step("buyer arrives while busy", function()
  chatBuyer(bKey, "wtb port to orgrimmar", bGuid)
  W.advance(2)
  whisperFrom(bKey, "port org pls", bGuid)
  W.advance(3)
end)
local bw = whispersSince(bBefore)
check("busy whisper sent once", #bw == 1 and bw[1].target == bKey, #bw)
check("busy holds the active slot", ns.Customers.Active() == nil)
check("busy next step waits", ns.Helper.Step().id == "busy")
step("busy off from helper button", function() W.click(helperFrame.busy) end)
W.advance(0.2)
check("busy state off", ns.Customers.Busy() == false)
ns.settings.features.busy = false

clearQueue()
ns.settings.prices.portal = 4000
ns.settings.features.batch = true
local batchKeys = {}
step("three buyers for Orgrimmar", function()
  for i, nm in ipairs({ "Anvi", "Borin", "Cela" }) do
    local key, guid = buyer(nm, "Batchford")
    batchKeys[i] = key
    chatBuyer(key, "wtb port to orgrimmar", guid)
    W.advance(0.1)
  end
  W.advance(1.1)
end)
check("batch offer shown", helperFrame.offer:IsShown() and helperFrame.offer.label:GetText():find("3 to Orgrimmar")
  ~= nil, helperFrame.offer.label:GetText())
step("start batch", function() W.click(helperFrame.offer) end)
W.advance(0.2)
local batch = ns.Customers.Batch()
check("batch started with three", batch and #batch.members == 3)
local invBefore = #W.log.invites
for _ = 1, 6 do
  step("batch next (whisper/invite)", function() W.click(next) end)
  W.advance(0.2)
end
check("batch invited all three", #W.log.invites - invBefore == 3, #W.log.invites - invBefore)
W.setGroup(batchKeys)
step("batch group joins", function() W.fire("GROUP_ROSTER_UPDATE") end)
W.advance(1.1)
check("batch step is one cast", ns.Helper.Step().id == "cast", ns.Helper.Step().id)
local castN = #W.log.casts
step("batch cast", function() W.click(next) end)
check("batch cast Portal: Orgrimmar once", #W.log.casts == castN + 1 and W.log.casts[#W.log.casts].spell == 11417)
step("batch portal lands", function() W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-0000-0000-11417", 11417) end)
W.advance(0.3)
local allPorted = true
for _, k in ipairs(batchKeys) do
  local m = ns.Customers.Find(k)
  if not (m and m.ported) then allPorted = false end
end
check("one cast ports every batch member", allPorted)
local salesBefore = #ns.db.ledger.sales
local batchTips = { 10000, 0, 20000 }
for i, k in ipairs(batchKeys) do
  step("batch trade " .. i, function()
    W.openTrade(k)
    W.advance(0.2)
    W.state.trade.targetMoney = 4000 + batchTips[i]
    W.fire("TRADE_MONEY_CHANGED")
    W.completeTrade()
    W.advance(1)
  end)
end
local sales = {}
for i = salesBefore + 1, #ns.db.ledger.sales do sales[#sales + 1] = ns.db.ledger.sales[i] end
check("batch of 3 makes 3 ledger entries", #sales == 3, #sales)
for i, sale in ipairs(sales) do
  local want = ns.ShortName(batchKeys[i])
  check("batch ledger entry " .. i .. " is " .. want, sale.n == want and sale.d == "orgrimmar", tostring(sale.n))
  check("batch ledger entry " .. i .. " tip", sale.tip == batchTips[i] and sale.p == 4000 + batchTips[i],
    tostring(sale.tip))
end
for _ = 1, 4 do
  step("batch next (thank/done)", function() W.click(next) end)
  W.advance(0.3)
end
check("batch finished", ns.Customers.Batch() == nil)
W.setGroup({})
W.fire("GROUP_ROSTER_UPDATE")
W.advance(0.3)

clearQueue()
ns.settings.features.sync = true
W.state.guild = true
local aBefore = #W.log.addon
step("sync enable sends hello", function()
  ns.MageSync.Reset()
  ns.MageSync.Toggled(true)
end)
local hello = W.log.addon[aBefore + 1]
check("sync hello on guild", hello and hello.prefix == "ArcanaSync" and hello.type == "GUILD" and
  hello.text:find("^H:1:") ~= nil, hello and hello.text)
check("sync prefix registered", W.state.prefixes.ArcanaSync == true)
local burstBefore = #W.log.addon
step("sync burst of claims", function()
  for i = 1, 12 do ns.MageSync.Claim("Burst" .. string.char(96 + i)) end
end)
local burst = #W.log.addon - burstBefore
check("sync outbound throttled", burst >= 1 and burst <= 4, burst)
W.advance(10)
local other = person("Othermage", "Guildhall", { class = "MAGE", race = "Troll", faction = "Horde" })
local claimKey, claimGuid = buyer("Claimed", "Syncvale")
local keepKey, keepGuid = buyer("Keeper", "Syncvale")
step("two buyers queued", function()
  chatBuyer(keepKey, "wtb port to undercity", keepGuid)
  chatBuyer(claimKey, "wtb port to undercity", claimGuid)
  W.advance(0.2)
end)
local ignoredBefore = ns.MageSync.Stats().ignored
local MALFORMED = { "", "C:", "Z:Keeper", "C:|cffff0000Keeper", "C:" .. string.rep("x", 80), "H:abc:1",
  "R:", "C:Keeper:extra", string.rep("C", 300), "C:12345" }
step("malformed sync messages", function()
  for _, m in ipairs(MALFORMED) do
    W.fire("CHAT_MSG_ADDON", "ArcanaSync", m, "GUILD", other)
    W.advance(0.6)
  end
  W.fire("CHAT_MSG_ADDON", "ArcanaSync", 42, "GUILD", other)
  W.fire("CHAT_MSG_ADDON", "OtherPrefix", "C:" .. ns.ShortName(keepKey), "GUILD", other)
end)
check("malformed sync messages ignored", ns.MageSync.Stats().ignored - ignoredBefore >= #MALFORMED,
  ns.MageSync.Stats().ignored - ignoredBefore)
check("malformed sync leaves the queue alone", ns.Customers.Find(keepKey) ~= nil and ns.Customers.Find(claimKey) ~= nil)
W.advance(12)
step("valid claim from another mage", function()
  W.fire("CHAT_MSG_ADDON", "ArcanaSync", "C:" .. ns.ShortName(claimKey), "GUILD", other)
  W.advance(0.2)
end)
check("claimed buyer dropped from queue", ns.Customers.Find(claimKey) == nil)
step("claimed buyer asks again", function()
  chatBuyer(claimKey, "wtb port to undercity pls", claimGuid)
  W.advance(0.2)
end)
check("claimed buyer not re-added", ns.Customers.Find(claimKey) == nil)
local recvBefore = ns.MageSync.Stats().received
step("sync inbound flood", function()
  for i = 1, 30 do
    W.fire("CHAT_MSG_ADDON", "ArcanaSync", "R:Flood" .. string.char(96 + (i % 26) + 1), "GUILD", other)
  end
end)
local flood = ns.MageSync.Stats().received - recvBefore
check("sync inbound throttled per sender", flood <= 6, flood)
local selfBefore = ns.MageSync.Stats().received
step("own sync echo", function()
  W.fire("CHAT_MSG_ADDON", "ArcanaSync", "C:" .. ns.ShortName(keepKey), "GUILD", ns.UnitFullName("player"))
end)
check("own sync messages skipped", ns.MageSync.Stats().received == selfBefore and ns.Customers.Find(keepKey) ~= nil)
ns.settings.features.sync = false
W.state.guild = false

local manaToasts = {}
ns.On("ARCANA_MANA", function(text) manaToasts[#manaToasts + 1] = text end)
step("mana reminders", function()
  W.learn(12051, "Evocation")
  W.learn(10054, "Conjure Mana Ruby")
  W.state.cooldowns[12051] = { W.state.clock, 480 }
  ns.Mana.Reset()
  ns.Mana.Check()
  W.state.cooldowns[12051] = nil
  W.advance(6)
end)
local sawEvo, sawGem = false, false
for _, t in ipairs(manaToasts) do
  if t:find("Evocation") then sawEvo = true end
  if t:find("No mana gem") then sawGem = true end
end
check("evocation ready alert", sawEvo)
check("mana gem missing alert", sawGem)
local gemToasts = #manaToasts
step("mana gem cooldown ends", function()
  W.addBagItem(1, 5, 8008, 1)
  W.state.itemCooldowns = { [8008] = { W.state.clock, 120 } }
  ns.Mana.Check()
  W.state.itemCooldowns = {}
  W.advance(6)
end)
check("mana gem ready alert", (function()
  for i = gemToasts + 1, #manaToasts do if manaToasts[i]:find("gem is ready") then return true end end
  return false
end)())
local closedToasts = #manaToasts
ns.settings.open = false
W.advance(12)
check("mana reminders stay quiet with the shop closed", #manaToasts == closedToasts)
ns.settings.open = true

check("options category registered", (function()
  for _, cat in ipairs(W.settingsCategories) do if cat.name == "Arcana" then return true end end
  return false
end)())
slash("/arcana options")
check("options panel opens from /arcana options", W.state.openedSettings and W.state.openedSettings.name == "Arcana")
local panel = ns.Options.Panel()
for i, b in ipairs(panel.buttons) do
  step("options panel button " .. i, function() W.click(b) end)
end
check("options panel opened the helper", ns.Helper.Frame():IsShown())
check("options panel opened settings", ns.UI.Main():IsShown())

step("customers tab", function() W.hardware(function() ns.UI.Toggle("customers") end) end)
local cpage = ns.UI.Page("customers")
check("customers tab shows buyer history", #ns.ledger:Customers("", "last") >= 4)
check("customers sorted by total tip", (function()
  local list = ns.ledger:Customers("", "tips")
  for i = 2, #list do if list[i].tips > list[i - 1].tips then return false end end
  local rank = {}
  for i, e in ipairs(list) do rank[e.name] = i end
  return rank[ns.ShortName(batchKeys[3])] < rank[ns.ShortName(batchKeys[1])]
    and rank[ns.ShortName(batchKeys[1])] < rank[ns.ShortName(batchKeys[2])]
end)())
step("customers note and block", function()
  ns.ledger:Note(ns.ShortName(batchKeys[1]), "regular")
  cpage:Refresh()
end)
check("customer note saved", ns.ledger:History(ns.ShortName(batchKeys[1])).note == "regular")

step("earnings export", function()
  W.hardware(function() ns.UI.Toggle("earnings") end)
  W.click(ns.UI.Page("earnings").export)
end)
local exportFrame = rawget(G, "ArcanaExport")
local csvText = exportFrame and exportFrame.box.edit:GetText() or ""
check("export copy box shown", exportFrame and exportFrame:IsShown())
check("export csv header", csvText:find("^date,time,customer,service,destination,price,tip,total") ~= nil)
check("export csv has batch rows", csvText:find(ns.ShortName(batchKeys[3]), 1, true) ~= nil)

check("message log captured customer whispers", #ns.Log.Lines() > 0, #ns.Log.Lines())
check("message log filters by customer", (function()
  local lines = ns.Log.Lines(ns.ShortName(pKey))
  if #lines == 0 then return false end
  for _, l in ipairs(lines) do if l.n ~= ns.ShortName(pKey) then return false end end
  return true
end)())
check("message log capped at 300", (function()
  for i = 1, 400 do ns.Log.Add("in", "Spammer", "line " .. i) end
  return #ns.Log.Lines() <= 300
end)())

ns.UI.Main():Hide()
ns.Helper.SetShown(true)
W.advance(0.2)
local gear = rawget(G, "ArcanaMenuButton")
step("gear button opens main window", function() W.click(gear) end)
local mainFrame = ns.UI.Main()
check("gear opened the main window", mainFrame:IsShown())
local reached = {}
for _, child in ipairs({ mainFrame.tabbar:GetChildren() }) do
  if W.S(child).scripts.OnClick then
    W.click(child)
    for _, tabName in ipairs(mainFrame.tabOrder) do
      if ns.UI.Page(tabName):IsShown() then reached[tabName] = true end
    end
  end
end
for _, want in ipairs({ "queue", "customers", "services", "earnings", "log", "settings" }) do
  check("tab " .. want .. " reachable from the gear button", reached[want] == true)
end
mainFrame:Hide()
ns.Helper.SetShown(false)
slash("/arcana")
check("bare /arcana shows the helper", ns.Helper.Frame():IsShown())

local function walk(root, fn)
  local stack = { root }
  while #stack > 0 do
    local obj = table.remove(stack)
    fn(obj)
    local s = W.S(obj)
    for _, child in ipairs(s.children or {}) do stack[#stack + 1] = child end
    for _, region in ipairs(s.regions or {}) do stack[#stack + 1] = region end
  end
end
local function fits(root, label)
  local l, r = W.rect(root)
  if not l then return check(label .. " has a layout", false) end
  local bad = {}
  walk(root, function(obj)
    if obj == root then return end
    local cl, cr = W.rect(obj)
    if cl and (cr > r + 0.5 or cl < l - 0.5) then
      local s = W.S(obj)
      bad[#bad + 1] = string.format("%s %s spans %.0f..%.0f of %.0f (%s)", s.kind, s.name or "", cl - l, cr - l,
        r - l, tostring(s.text or ""):sub(1, 30))
    end
  end)
  check(label .. " children fit inside the page width", #bad == 0,
    bad[1] and (bad[1] .. (#bad > 1 and (" +" .. (#bad - 1) .. " more") or "")) or nil)
end
for _, tabName in ipairs(mainFrame.tabOrder) do fits(ns.UI.Page(tabName), "page " .. tabName) end
for _, section in ipairs(settingsPage.sections) do
  fits(settingsPage.subs[section.key], "settings " .. section.key)
end
fits(ns.Helper.Frame(), "helper window")
check("settings page is 596 wide", math.abs(settingsPage:GetWidth() - 596) < 0.5, settingsPage:GetWidth())

local touched = { enter = 0, click = 0, edit = 0 }
local skipClick = {}
skipClick[next] = true
step("hover every frame", function()
  for _, f in ipairs(W.state.frames) do
    local s = W.S(f)
    if s.scripts.OnEnter or s.hooks.OnEnter then
      W.runScript(f, "OnEnter", false)
      W.runScript(f, "OnLeave", false)
      touched.enter = touched.enter + 1
    end
  end
end)
step("edit every box", function()
  for _, f in ipairs(W.state.frames) do
    if f:GetObjectType() == "EditBox" then
      f:SetFocus()
      f:SetText(f:GetText())
      W.runScript(f, "OnEnterPressed")
      f:ClearFocus()
      W.runScript(f, "OnEscapePressed")
      touched.edit = touched.edit + 1
    end
  end
end)
step("click every plain button", function()
  for _, f in ipairs(W.state.frames) do
    local s = W.S(f)
    local kind = f:GetObjectType()
    if (kind == "Button" or kind == "CheckButton") and not s.protected and not skipClick[f]
      and (s.scripts.OnClick or s.hooks.OnClick) then
      W.click(f, "LeftButton")
      W.advance(0.05)
      touched.click = touched.click + 1
    end
  end
  W.advance(2)
end)
step("slider drag", function()
  for _, f in ipairs(W.state.frames) do
    if f:GetObjectType() == "Slider" then
      local lo, hi = f:GetMinMaxValues()
      f:SetValue(hi)
      f:SetValue(lo)
    end
  end
end)
step("drag windows", function()
  for _, f in ipairs(W.state.frames) do
    local s = W.S(f)
    if s.scripts.OnDragStart then
      W.runScript(f, "OnDragStart", "LeftButton")
      W.runScript(f, "OnDragStop")
    end
  end
end)
step("minimap and broker", function()
  local LibStub = rawget(G, "LibStub")
  local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
  local obj = ldb and ldb:GetDataObjectByName(ADDON)
  if obj then
    if obj.OnTooltipShow then obj.OnTooltipShow(G.GameTooltip) end
    if obj.OnClick then
      W.hardware(obj.OnClick, nil, "LeftButton")
      W.hardware(obj.OnClick, nil, "RightButton")
    end
  end
end)
local bindingsFile = io.open(root .. "/Bindings.xml")
if bindingsFile then
  local xml = bindingsFile:read("*a")
  bindingsFile:close()
  local count = 0
  for battrs, body in xml:gmatch("<Binding%s+([^>]-[^/])>(.-)</Binding>") do
    local bname = battrs:match('name="([^"]+)"')
    count = count + 1
    check("binding " .. bname .. " has a label", rawget(G, "BINDING_NAME_" .. bname) ~= nil)
    local chunk, err = loadstring(body, "Bindings.xml:" .. bname)
    if not chunk then
      check("binding " .. bname .. " compiles", false, err)
    else
      setfenv(chunk, G)
      local before = #W.log.errors
      W.hardwareCall(chunk, "down")
      W.advance(0.3)
      check("binding " .. bname .. " runs clean", #W.log.errors == before, W.log.errors[before + 1])
    end
  end
  for battrs in xml:gmatch("<Binding%s+([^>]-)/>") do
    local bname = battrs:match('name="([^"]+)"')
    local frameName = bname:match("^CLICK ([^:]+)")
    count = count + 1
    check("binding " .. bname .. " has a label", rawget(G, "BINDING_NAME_" .. bname) ~= nil)
    if frameName then
      local target = rawget(G, frameName)
      check("binding " .. bname .. " targets an existing button", target ~= nil and target:GetObjectType() == "Button")
    end
  end
  local header = xml:match('header="([^"]+)"')
  if header then check("binding header label", rawget(G, "BINDING_HEADER_" .. header) ~= nil) end
  check("Bindings.xml parsed", count > 0, count)
end
check("restock buy button bought reagents", #W.log.buys > 0, #W.log.buys)
step("logout", function() W.fire("PLAYER_LOGOUT") end)
check("hover/click sweep covered widgets", touched.enter > 20 and touched.click > 20,
  touched.enter .. " hovered, " .. touched.click .. " clicked, " .. touched.edit .. " edited")

local allowedNew = {}
for name in pairs(savedVars) do allowedNew[name] = true end
local leaks, leakSeen = {}, {}
for _, g in ipairs(W.log.newGlobals) do
  local n = tostring(g.name)
  local ok = allowedNew[n] or n:find("^SLASH_") or n:find("^BINDING_") or n == ADDON
  if not ok and not leakSeen[n] then
    leakSeen[n] = true
    leaks[#leaks + 1] = n .. " (" .. g.at .. ")"
  end
end
check("no stray global writes", #leaks == 0, table.concat(leaks, ", "))

check("no unknown widget methods", #W.log.unknownMethods == 0,
  W.log.unknownMethods[1] and (W.log.unknownMethods[1].msg .. " at " .. W.log.unknownMethods[1].at))
local hardBlocks = {}
for _, b in ipairs(W.log.blocked) do
  if b ~= expectedBlock then hardBlocks[#hardBlocks + 1] = b end
end
check("every RegisterEvent name exists in " .. flavor, #W.log.badEvents == 0,
  W.log.badEvents[1] and (W.log.badEvents[1].name .. " at " .. W.log.badEvents[1].at))
check("no protected actions blocked", #hardBlocks == 0, hardBlocks[1] and (hardBlocks[1].what .. " at " .. hardBlocks[1].at))

local function uniq(list, key)
  local out, seenK = {}, {}
  for _, e in ipairs(list) do
    local k = e[key] .. " @ " .. e.at
    if not seenK[k] then seenK[k] = true out[#out + 1] = e end
  end
  return out
end

print("")
print(string.format("== flavor %s, %d toc files, %d slash runs", flavor, #loaded, slashRuns))
local absent = {}
for _, e in ipairs(uniq(W.log.nilGlobals, "name")) do
  if not savedVars[e.name] then absent[#absent + 1] = e end
end
if #absent > 0 then
  print("-- globals read but nil in " .. flavor .. " (guarded probes are fine, unguarded ones are bugs):")
  for _, e in ipairs(absent) do
    print(string.format("   %-40s %s%s", e.name, e.at, e.real and "  (real API, mock lacks it)" or ""))
  end
end
local stubs = uniq(W.log.stubbed, "what")
if #stubs > 0 then
  print("-- real APIs the mock only stubs (returned nothing):")
  for _, e in ipairs(stubs) do print(string.format("   %-40s %s", e.what, e.at)) end
end
if #W.log.warnings > 0 then
  print("-- warnings:")
  for _, e in ipairs(uniq(W.log.warnings, "what")) do print("   " .. e.what .. " " .. e.at) end
end
if #W.log.errors > 0 then
  print("-- error handler saw " .. #W.log.errors .. " errors (first lines):")
  local seenE = {}
  for _, e in ipairs(W.log.errors) do
    local first = e:match("^[^\n]*")
    if not seenE[first] then seenE[first] = true print("   " .. first) end
  end
end
print(string.format("arcana load test (%s): %d passed, %d failed, %.2fs", flavor, results.pass, results.fail,
  os.clock() - started))
os.exit(results.fail == 0 and 0 or 1)
