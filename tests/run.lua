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

print(string.format("%d passed, %d failed", passed, failed))
for _, line in ipairs(failures) do print("FAIL " .. line) end
if failed > 0 then os.exit(1) end
