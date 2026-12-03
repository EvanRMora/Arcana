local root = arg and arg[1] or "."
local ns = {}

local function load(path)
  local chunk, err = loadfile(root .. "/" .. path)
  if not chunk then error(err) end
  chunk("Arcana", ns)
end

load("Domain/Data.lua")
load("Domain/Parser.lua")
load("Domain/Money.lua")
load("Domain/Templates.lua")
load("Domain/Ledger.lua")
load("Domain/Flow.lua")
load("Domain/Throttle.lua")
load("Domain/Replies.lua")
load("Domain/Sync.lua")

local passed, failed = 0, 0
local failures = {}

local function check(name, ok, detail)
  if ok then
    passed = passed + 1
  else
    failed = failed + 1
    failures[#failures + 1] = name .. (detail and ("  " .. detail) or "")
  end
end

local function describe(result, reason)
  if not result then return "nil (" .. tostring(reason) .. ")" end
  return string.format("%s dest=%s from=%s level=%s stacks=%s water=%s food=%s", tostring(result.kind),
    tostring(result.dest), tostring(result.from), tostring(result.level), tostring(result.stacks),
    tostring(result.water), tostring(result.food))
end

local CASES = {
  { "WTB port to Orgrimmar", "portal", { dest = "orgrimmar" } },
  { "wtb port org", "portal", { dest = "orgrimmar" } },
  { "LF portal to UC", "portal", { dest = "undercity" } },
  { "lf port to if", "portal", { dest = "ironforge" } },
  { "port to if?", "portal", { dest = "ironforge" } },
  { "any mage port to SW? will tip", "portal", { dest = "stormwind" } },
  { "anyone porting to thunder bluff", "portal", { dest = "thunderbluff" } },
  { "need a port to darn pls", "portal", { dest = "darnassus" } },
  { "LF mage port Darnassus", "portal", { dest = "darnassus" } },
  { "WTB portal stormwind", "portal", { dest = "stormwind" } },
  { "UC > OG", "portal", { dest = "orgrimmar", from = "undercity" } },
  { "uc -> tb anyone?", "portal", { dest = "thunderbluff", from = "undercity" } },
  { "need port from org to uc", "portal", { dest = "undercity", from = "orgrimmar" } },
  { "lf tp to ironforge", "portal", { dest = "ironforge" } },
  { "wtb port to orgrimar plz", "portal", { dest = "orgrimmar" } },
  { "WTB PORT TO UNDERCITY", "portal", { dest = "undercity" } },
  { "LF port Thunderbluff paying 1g", "portal", { dest = "thunderbluff" } },
  { "can someone port me to stormwind", "portal", { dest = "stormwind" } },
  { "need port", "portal", { dest = nil } },
  { "lf mage portal", "portal", { dest = nil } },
  { "wtb port to iron forge", "portal", { dest = "ironforge" } },
  { "wtb port ironforg", "portal", { dest = "ironforge" } },
  { "need water", "water", {} },
  { "WTB mage water", "water", {} },
  { "lf mage water and food", "water", { water = true, food = true } },
  { "need mage food", "food", {} },
  { "wtb 2 stacks of water", "water", { stacks = 2 } },
  { "anyone selling water?", "water", {} },
  { "LF lvl 45 water", "water", { level = 45 } },
  { "wtb crystal water x3", "water", { level = 55, stacks = 3 } },
  { "need 55 water", "water", { level = 55 } },
  { "lf watter pls", "water", {} },
  { "wtb sweet rolls", "food", { level = 45 } },
  { "any mage for water?", "water", {} },
  { "LF mage", "mage", {} },
  { "anyone a mage around?", "mage", {} },
  { "need a mage pls", "mage", {} },
  { "lf teleport to dalaran", "portal", { dest = "dalaran" } },
  { "WTB port to Dal", "portal", { dest = "dalaran" } },
  { "WTS port to org 1g", nil },
  { "WTS portals to all cities, whisper me", nil },
  { "Selling water and food, cheap, pst", nil },
  { "Mage portals available, tips appreciated", nil },
  { "portal is bugged", nil },
  { "anyone know if the dark portal is open", nil },
  { "where is the portal trainer in org", nil },
  { "LFM SM cath need tank and mage", nil },
  { "lf2m strat live, need mage", nil },
  { "LF mage for ZF run", nil },
  { "org is so laggy tonight", nil },
  { "wtb water breathing potion", nil },
  { "lf elixir of water walking", nil },
  { "lol that mage just died", nil },
  { "thanks for the port", nil },
  { "WTB [Linen Cloth] x20", nil },
  { "lf customers for portals to uc tb org", nil },
  { "anyone need a port? mage in org, uc/tb", nil },
  { "need port, last one was bugged", "portal", { dest = nil } },
  { "is anyone selling ports to tb?", "portal", { dest = "thunderbluff" } },
  { "WTB pet food", nil },
  { "wtb stratholme holy water", nil },
  { "how do i learn portal spells", nil },
  { "wtb port 2 uc", "portal", { dest = "undercity" } },
  { "LF someone to port me to org, will tip 50s", "portal", { dest = "orgrimmar" } },
  { "need water for my raid, 5 stacks", "water", { stacks = 5 } },
  { "Port to TB? Paying 1g", "portal", { dest = "thunderbluff" } },
  { "WTS water 20s/stack", nil },
  { "anyone need water? mage here", nil },
  { "UC port pls", "portal", { dest = "undercity" } },
  { "wtb arcane powder", nil },
  { "LF guild", nil },
  { "if you need a port wisp me", nil },
  { "the portal to org is right over there by the bank", nil },
  { "stormwind portal pls", "portal", { dest = "stormwind" } },
  { "ty for the port!", nil },
  { "WTB Mage port to Org from Uc", "portal", { dest = "orgrimmar", from = "undercity" } },
  { "lf port to sw from if", "portal", { dest = "stormwind", from = "ironforge" } },
  { "LFM BRD, need mage for water lol", nil },
  { "how much for water?", "water", {} },
  { "anybody selling mage food", "food", {} },
  { "mage pls port me org", "portal", { dest = "orgrimmar" } },
  { "port me to undercty pls", "portal", { dest = "undercity" } },
  { "lf port to darnasus", "portal", { dest = "darnassus" } },
  { "wtb 3 stacks of water, crystal pls", "water", { stacks = 3, level = 55 } },
  { "|cffffd000[Rune of Portals]|r wts 5", nil },
  { "WTB [Conjured Crystal Water]", "water", { level = 55 } },
  { "lf summon to org", nil },
  { "if anyone has a port that would be great", "portal", { dest = nil } },
}

local WHISPERS = {
  { "port org pls", "portal", { dest = "orgrimmar" } },
  { "uc", "portal", { dest = "undercity" } },
  { "inv", "mage", {} },
  { "how much for tb?", "portal", { dest = "thunderbluff" } },
  { "can u port me to thunder bluff", "portal", { dest = "thunderbluff" } },
  { "2 stacks water pls", "water", { stacks = 2 } },
  { "got lvl 55 water?", "water", { level = 55 } },
  { "ty!", nil },
  { "hey whats up", nil },
}

local function run(list, context, label)
  for _, case in ipairs(list) do
    local text, expect, fields = case[1], case[2], case[3] or {}
    local result, reason = ns.Parser.Classify(text, context)
    local name = label .. ": " .. text
    if expect == nil then
      check(name, result == nil, "expected nil, got " .. describe(result, reason))
    else
      local ok = result ~= nil and result.kind == expect
      if ok then
        for key, value in pairs(fields) do
          if result[key] ~= value then ok = false end
        end
      end
      check(name, ok, "expected " .. expect .. ", got " .. describe(result, reason))
    end
  end
end

run(CASES, { channel = "Trade" }, "chat")
run(WHISPERS, { whisper = true }, "whisper")

local function corpus(name)
  local chunk, err = loadfile(root .. "/tests/corpus/" .. name)
  if not chunk then error(err) end
  return chunk()
end

local function score(list, context)
  local tp, fp, fn, exact = 0, 0, 0, 0
  for _, case in ipairs(list) do
    local result = ns.Parser.Classify(case[1], context)
    local want = case[2]
    if want and result then tp = tp + 1 end
    if not want and result then fp = fp + 1 end
    if want and not result then fn = fn + 1 end
    local ok = (want == nil and result == nil) or (want ~= nil and result ~= nil and result.kind == want)
    if ok and want then
      for key, value in pairs(case[3] or {}) do
        if result[key] ~= value then ok = false end
      end
    end
    if ok then exact = exact + 1 end
  end
  return tp, fp, fn, exact
end

local CORPUS = {
  { "corpus.lua", { channel = "Trade" }, "corpus chat" },
  { "corpus_whispers.lua", { whisper = true }, "corpus whisper" },
  { "heldout.lua", { channel = "Trade" }, "heldout" },
}
for _, set in ipairs(CORPUS) do
  local list = corpus(set[1])
  run(list, set[2], set[3])
  local tp, fp, fn, exact = score(list, set[2])
  local precision = tp + fp > 0 and tp / (tp + fp) or 1
  local recall = tp + fn > 0 and tp / (tp + fn) or 1
  print(string.format("%s: %d lines, precision %.3f, recall %.3f, exact %d", set[3], #list, precision, recall,
    exact))
end

local custom = ns.Parser.New({ portal = { "gateway" }, ignore = { "guild recruiting" } })
check("custom keyword", (custom:Classify("wtb gateway to org") or {}).dest == "orgrimmar")
check("custom ignore", custom:Classify("guild recruiting, also lf port to org") == nil)

local Money = ns.Money
check("money parse 1g 20s", Money.Parse("1g 20s") == 12000)
check("money parse 40", Money.Parse("40") == 4000)
check("money parse 2g", Money.Parse("2g") == 20000)
check("money parse 1.5g", Money.Parse("1.5g") == 15000)
check("money parse junk", Money.Parse("abc") == nil)
check("money text", Money.Plain(12345) == "1g 23s 45c")
check("money text zero", Money.Plain(0) == "0c")

local T = ns.Templates
check("template fill", T.Fill("{city} for {price}", { city = "Undercity", price = "40s" }) == "Undercity for 40s")
check("template unknown key kept", T.Fill("{nope} x", {}) == "{nope} x")

local DAY = 86400
local base = 1767225600
local ledger = ns.Ledger.New({ sales = {} })
ledger:Record({ time = base + 100, name = "Mira", service = "portal", dest = "orgrimmar", price = 4000, paid = 5000 })
ledger:Record({ time = base + 200, name = "Torek", service = "portal", dest = "undercity", price = 4000, paid = 4000 })
ledger:Record({ time = base + 300, name = "Mira", service = "water", price = 3000, paid = 4000 })
ledger:Record({ time = base + DAY * 2, name = "Bexa", service = "food", price = 2000, paid = 2500 })
ledger:Record({ time = base + DAY * 9, name = "Odran", service = "portal", dest = "orgrimmar", price = 4000, paid = 0 })

local all = ledger:Summary(0, base + DAY * 30)
check("ledger count", all.count == 5, "count=" .. tostring(all.count))
check("ledger total", all.total == 15500, "total=" .. tostring(all.total))
check("ledger tips", all.tips == 2500, "tips=" .. tostring(all.tips))
check("ledger tip by service", all.byService.portal.tips == 1000 and all.byService.water.tips == 1000)
check("ledger customers unique", all.customers == 4, "customers=" .. tostring(all.customers))
local top = ledger:TopTippers(0, base + DAY * 30, 3)
check("ledger top tipper", top[1] and top[1].name == "Mira" and top[1].tips == 2000)
check("ledger avg tip", all.avgTip == 500, "avg=" .. tostring(all.avgTip))
local day = ledger:Summary(base, base + DAY)
check("ledger day window", day.count == 3 and day.total == 13000)
check("ledger per hour", ns.Ledger.PerHour(13000, 1800) == 26000)
check("ledger per hour zero", ns.Ledger.PerHour(13000, 0) == 0)
local bars = ledger:Daily(base + DAY * 9 + 10, 14)
check("ledger daily length", #bars == 14)
check("ledger daily last", bars[14].total == 0 and bars[12].total == 0 and bars[14].count == 1)
check("ledger daily earlier", bars[5].total == 13000, "bar5=" .. tostring(bars[5].total))
check("ledger dest split", all.byDest.orgrimmar == 2 and all.byDest.undercity == 1)

ledger.db.sales = {}
for i = 1, 3000 do ledger:Record({ time = base + i, name = "P" .. i, service = "water", price = 1, paid = 1 }) end
check("ledger cap", #ledger.db.sales <= ns.Ledger.MAX_SALES)

local Flow = ns.Flow
local function steps(c, ctx)
  return Flow.Next(c, ctx).id
end
local prices = { portal = 4000, water = 2000, food = 2000 }

local c = Flow.New("Mira", { kind = "portal", dest = "orgrimmar" }, 0)
check("flow start whisper", steps(c, { now = 0 }) == "whisper")
Flow.Event(c, "whispered", nil, 1)
check("flow whisper status", c.status == "whispered")
check("flow then invite", steps(c, { now = 1 }) == "invite")
Flow.Event(c, "invited", nil, 2)
check("flow invited status", c.status == "invited")
check("flow wait join", steps(c, { now = 10 }) == "waitjoin")
check("flow reinvite after timeout", steps(c, { now = 40 }) == "invite")
Flow.Event(c, "joined", nil, 12)
check("flow joined", c.status == "joined" and c.inGroup)
check("flow cast next", steps(c, { now = 12 }) == "cast")
Flow.Event(c, "cast", { dest = "undercity" }, 13)
check("flow wrong portal ignored", not c.ported and c.status == "joined")
Flow.Event(c, "cast", { dest = "orgrimmar" }, 14)
check("flow ported", c.ported and c.status == "ported")
check("flow trade after port", steps(c, { now = 14 }) == "trade")
Flow.Event(c, "trade_open", nil, 15)
check("flow accept waits on player", Flow.Next(c, { now = 15, tradeOpen = true, tradeWith = true }).wait)
Flow.Event(c, "trade_money", { amount = 5500 }, 16)
Flow.Event(c, "trade_done", { price = Flow.Price(c, prices) }, 17)
check("flow paid", c.status == "paid" and c.paid == 5500)
check("flow tip attributed", c.tip == 1500 and c.short == 0)
check("flow thank next", steps(c, { now = 17 }) == "thank")
Flow.Event(c, "thanked", nil, 18)
check("flow thanked in group", c.status == "thanked")
Flow.Event(c, "left", nil, 19)
check("flow done after leaving", c.status == "done" and steps(c, { now = 19 }) == "done")

local w = Flow.New("Bexa", { kind = "water", water = true, stacks = 2 }, 0)
check("flow water price", Flow.Price(w, prices) == 4000)
Flow.Event(w, "whispered", nil, 1)
check("flow water skips invite", steps(w, { now = 1 }) == "trade")
Flow.Event(w, "trade_open", nil, 2)
check("flow water fill", steps(w, { now = 2, tradeOpen = true, tradeWith = true }) == "fill")
Flow.Event(w, "filled", nil, 3)
check("flow water accept", steps(w, { now = 3, tradeOpen = true, tradeWith = true }) == "accept")
Flow.Event(w, "trade_cancel", nil, 4)
check("flow cancel resets fill", not w.filled and w.paid == 0 and w.status == "whispered")
Flow.Event(w, "trade_open", nil, 5)
Flow.Event(w, "filled", nil, 6)
Flow.Event(w, "trade_money", { amount = 3000 }, 7)
Flow.Event(w, "trade_done", { price = Flow.Price(w, prices) }, 8)
check("flow short payment", w.short == 1000 and w.tip == 0 and w.supplied)
check("flow asks for the rest", steps(w, { now = 8 }) == "short")
Flow.Event(w, "asked_short", nil, 8)
check("flow trades again after asking", steps(w, { now = 8 }) == "trade")
Flow.Event(w, "trade_open", nil, 9)
check("flow no refill on second trade", steps(w, { now = 9, tradeOpen = true, tradeWith = true }) == "accept")
Flow.Event(w, "trade_money", { amount = 1000 }, 9)
Flow.Event(w, "trade_done", { price = Flow.Price(w, prices) }, 9)
check("flow second trade settles", w.paid == 4000 and w.short == 0 and steps(w, { now = 9 }) == "thank")
Flow.Event(w, "thanked", nil, 9)
check("flow water done without group", w.status == "done")

local d = Flow.New("Odran", { kind = "portal", dest = "undercity" }, 0)
Flow.Event(d, "whispered", nil, 1)
Flow.Event(d, "invited", nil, 2)
Flow.Event(d, "declined", nil, 3)
check("flow declined", d.status == "declined" and steps(d, { now = 4 }) == "invite")
Flow.Event(d, "invited", nil, 5)
Flow.Event(d, "joined", nil, 6)
Flow.Event(d, "left", nil, 7)
check("flow left before port", d.status == "left" and steps(d, { now = 8 }) == "thank")

local p = Flow.New("Sefi", { kind = "portal" }, 0)
Flow.Event(p, "whispered", nil, 1)
Flow.Event(p, "joined", nil, 2)
check("flow needs destination", steps(p, { now = 2 }) == "pickdest")
Flow.Merge(p, { kind = "portal", dest = "thunderbluff" }, 3)
check("flow merged dest", steps(p, { now = 3 }) == "cast")
check("flow pay first", steps(p, { now = 3, payFirst = true }) == "trade")

local m = Flow.New("Lun", { kind = "portal", dest = "stormwind" }, 0)
Flow.Event(m, "whispered", nil, 1)
Flow.Event(m, "joined", nil, 2)
Flow.Event(m, "trade_open", nil, 3)
Flow.Event(m, "trade_money", { amount = 4000 }, 4)
Flow.Event(m, "trade_done", { price = 4000 }, 5)
check("flow paid before port still casts", not m.ported and Flow.Next(m, { now = 5 }).id == "cast")
Flow.Event(m, "cast", { dest = "stormwind" }, 6)
check("flow paid then ported thanks", m.status == "paid" and m.ported and steps(m, { now = 6 }) == "thank")

local hist = ns.Ledger.New({})
hist:Record({ time = 1, name = "Mira", service = "portal", price = 4000, paid = 5000 })
hist:Record({ time = 2, name = "mira", service = "water", price = 2000, paid = 2500 })
local h = hist:History("MIRA")
check("history repeat customer", h and h.served == 2 and h.tips == 1500 and h.paid == 7500)

local hist2 = ns.Ledger.New({ customers = { mira = { name = "Mira", served = 2, paid = 9000, tips = 1000, last = 5 },
  bad = "junk" }, sales = { { t = 4, n = "Mira", s = "portal", d = "orgrimmar", p = 5000, tip = 1000 },
  { t = 5, n = "Mira", s = "water", p = 4000, tip = 0 } } })
local mh = hist2:History("Mira")
check("migrate schema", hist2.db.schema == 2)
check("migrate services", mh.services.portal == 1 and mh.services.water == 1 and mh.note == "" and mh.first == 4)
check("migrate drops junk", hist2.db.customers.bad == nil)
hist2:Note("Mira", "regular, tips well")
hist2:Record({ time = 50, name = "Torek", service = "portal", dest = "undercity", price = 4000, paid = 6000,
  class = "WARRIOR" })
hist2:Record({ time = 60, name = "Torek", service = "portal", dest = "undercity", price = 4000, paid = 6000 })
local byLast = hist2:Customers("", "last")
check("customers sort last", byLast[1].name == "Torek" and byLast[2].name == "Mira")
local byTips = hist2:Customers("", "tips")
check("customers sort tips", byTips[1].name == "Torek" and byTips[1].tips == 4000 and byTips[1].avgTip == 2000)
local byServed = hist2:Customers("", "served")
check("customers sort served", byServed[1].name == "Mira" or byServed[1].served == 2)
check("customers search note", #hist2:Customers("tips well") == 1 and hist2:Customers("tips well")[1].name == "Mira")
check("customers search class", #hist2:Customers("warrior") == 1)
check("customers blocked flag", hist2:Customers("torek", "last", { torek = {} })[1].blocked == true)
check("customers class kept", hist2:History("torek").class == "WARRIOR")
hist2:Seen("Torek", 99)
check("customers last seen", hist2:Customers("torek")[1].last == 99)

local csvLedger = ns.Ledger.New({})
csvLedger:Record({ time = 100, name = "Mira", service = "portal", dest = "orgrimmar", price = 4000, paid = 5000 })
csvLedger:Record({ time = 200, name = "Odd, Name", service = "water", price = 2500, paid = 2500 })
csvLedger:Record({ time = 900, name = "Late", service = "food", price = 2500, paid = 3000 })
local csv, rows = csvLedger:CSV(0, 500, function(t) return "D" .. t, "T" .. t end)
local csvLines = {}
for line in string.gmatch(csv, "[^\n]+") do csvLines[#csvLines + 1] = line end
check("csv header", csvLines[1] == "date,time,customer,service,destination,price,tip,total")
check("csv rows in range", rows == 2 and #csvLines == 3)
check("csv values", csvLines[2] == "D100,T100,Mira,portal,orgrimmar,0.40,0.10,0.50", csvLines[2])
check("csv quotes", csvLines[3] == "D200,T200,\"Odd, Name\",water,,0.25,0.00,0.25", csvLines[3])

local dp = { portal = 4000, water = 2000, food = 2000, dest = { undercity = 6000 }, supplyMin = 3000 }
check("dest price override", Flow.Price(Flow.New("A", { kind = "portal", dest = "undercity" }, 0), dp) == 6000)
check("dest price fallback", Flow.Price(Flow.New("A", { kind = "portal", dest = "orgrimmar" }, 0), dp) == 4000)
check("supply minimum", Flow.Price(Flow.New("A", { kind = "water", water = true }, 0), dp) == 3000)
check("supply above minimum", Flow.Price(Flow.New("A", { kind = "water", water = true, stacks = 2 }, 0), dp) == 4000)

local T2 = ns.Throttle
local bucket = T2.Bucket(1, 1)
check("bucket first", bucket:Take(0))
check("bucket blocks", not bucket:Take(0.5))
check("bucket refills", bucket:Take(1.5))
local gate = T2.Gate(1, 120)
check("gate push", gate:Push("mira", "a", 0))
check("gate same key cooldown", not gate:Push("mira", "b", 5))
check("gate other key", gate:Push("torek", "c", 0))
check("gate pop first", gate:Pop(0) == "a")
check("gate pop rate", gate:Pop(0.5) == nil)
check("gate pop second", gate:Pop(1.2) == "c")
check("gate cooldown expires", gate:Push("mira", "d", 121))

local R = ns.Replies
local PRICE_YES = { "how much", "price?", "cost?", "hm", "how much for port", "hm for uc?", "whats the price",
  "how much for water", "Prices?", "how much is a port to org" }
local PRICE_NO = { "port to org pls", "inv", "ty!", "wts port 1g", "hmm ok", "where are you", "thanks, how much was it",
  "uc", "" }
for _, line in ipairs(PRICE_YES) do check("asks price: " .. line, R.AsksPrice(line)) end
for _, line in ipairs(PRICE_NO) do check("not price: " .. line, not R.AsksPrice(line)) end
local q = { Flow.New("A", {}, 1), Flow.New("B", {}, 2), Flow.New("C", {}, 3) }
check("queue position", R.Waiting(q, q[3]) == 3 and R.Waiting(q, q[1]) == 1)
check("queue wait", R.WaitMinutes(3, 60) == 2 and R.WaitMinutes(1, 60) == 1)

local S = ns.Sync
check("sync hello", S.Decode(S.Hello("0.2.0")).version == "0.2.0")
check("sync claim", S.Decode(S.Claim("Mira")).name == "Mira" and S.Decode(S.Claim("Mira")).kind == "claim")
check("sync realm name", S.Decode("C:Mira Stormrage").name == "Mira Stormrage")
check("sync release", S.Decode("R:Mira").kind == "release")
local BAD = { "", "C:", "X:Mira", "C:M", "C:|cffMira", "C:Mira:Extra", "H:abc:1", "H:1:", "H:1:bad version!",
  "C:" .. string.rep("a", 60), "C:1234", "c:Mira", "C: Mira", string.rep("C", 300) }
for _, msg in ipairs(BAD) do check("sync rejects " .. msg:sub(1, 20), S.Decode(msg) == nil) end
check("sync rejects non string", S.Decode(42) == nil and S.Decode(nil) == nil)
check("sync bad claim name", S.Claim("|Hbad") == nil)

local bp = { portal = 4000, water = 2000, food = 2000 }
local b1 = Flow.New("Ana", { kind = "portal", dest = "orgrimmar" }, 1)
local b2 = Flow.New("Bo", { kind = "portal", dest = "orgrimmar" }, 2)
local b3 = Flow.New("Cy", { kind = "portal", dest = "orgrimmar" }, 3)
local b4 = Flow.New("Di", { kind = "portal", dest = "undercity" }, 4)
local groups = Flow.Groups({ b1, b2, b3, b4 })
check("batch groups", #groups == 1 and groups[1].dest == "orgrimmar" and #groups[1].members == 3)
local batch = Flow.NewBatch("orgrimmar", groups[1].members)
check("batch members", #batch.members == 3 and b1.batch == batch)
check("batch excludes batched", #Flow.Groups({ b1, b2, b3, b4 }) == 0)
local function bstep(ctx) local s = Flow.BatchNext(batch, ctx) return s.id, s.member end
local id, who = bstep({ now = 10 })
check("batch whisper first", id == "whisper" and who == b1)
for _, c in ipairs(batch.members) do Flow.Event(c, "whispered", nil, 10) end
id, who = bstep({ now = 11 })
check("batch invites each", id == "invite" and who == b1)
Flow.Event(b1, "invited", nil, 11)
id, who = bstep({ now = 11 })
check("batch invites next", id == "invite" and who == b2)
Flow.Event(b2, "invited", nil, 11)
Flow.Event(b3, "invited", nil, 11)
id = bstep({ now = 12 })
check("batch waits for joins", id == "waitjoin")
for _, c in ipairs(batch.members) do Flow.Event(c, "joined", nil, 13) end
id = bstep({ now = 13 })
check("batch single cast", id == "cast")
for _, c in ipairs(batch.members) do Flow.Event(c, "cast", { dest = "orgrimmar" }, 14) end
check("batch all ported", b1.ported and b2.ported and b3.ported)
id, who = bstep({ now = 14 })
check("batch trade first member", id == "trade" and who == b1)
local paidOut = { [b1] = 5000, [b2] = 4000, [b3] = 6000 }
for _, c in ipairs({ b1, b2, b3 }) do
  Flow.Event(c, "trade_open", nil, 15)
  id, who = bstep({ now = 15, tradeOpen = true, tradeWith = c })
  check("batch accept for " .. c.name, id == "accept" and who == c)
  Flow.Event(c, "trade_money", { amount = paidOut[c] }, 15)
  Flow.Event(c, "trade_done", { price = Flow.Price(c, bp) }, 16)
end
check("batch tips per person", b1.tip == 1000 and b2.tip == 0 and b3.tip == 2000)
id, who = bstep({ now = 17 })
check("batch thanks each", id == "thank" and who == b1)
for _, c in ipairs({ b1, b2, b3 }) do Flow.Event(c, "thanked", nil, 17) Flow.Event(c, "left", nil, 18) end
check("batch done", bstep({ now = 19 }) == "done")
local x1 = Flow.New("X", { kind = "portal", dest = "stormwind" }, 1)
local x2 = Flow.New("Y", { kind = "portal", dest = "stormwind" }, 2)
local xb = Flow.NewBatch("stormwind", { x1, x2 })
Flow.Event(x2, "invited", nil, 1)
Flow.Event(x2, "declined", nil, 2)
check("batch prunes declined", Flow.BatchPrune(xb) == 1 and x2.batch == nil)
Flow.BatchDisband(xb)
check("batch disband", x1.batch == nil and #xb.members == 0)

print(string.format("%d passed, %d failed", passed, failed))
for _, line in ipairs(failures) do print("FAIL " .. line) end
if failed > 0 then os.exit(1) end
