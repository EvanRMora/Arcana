local _, ns = ...

local L = ns.L
local Data = ns.Data
local Flow = ns.Flow
local Money = ns.Money
local Templates = ns.Templates
local Customers = ns.Customers

local Service = {}
ns.Service = Service

Service.TEMPLATES = {
  quote = "Hi {name}! Portal to {city} is {price}. Sending an invite, trade me once you're in.",
  ask = "Hi {name}! Portals are {price}. Where to? I have {cities}.",
  supply = "Hi {name}! {goods} for {price}. Open a trade with me and it goes right in.",
  mage = "Hi {name}! Mage here. Portals {portalPrice} ({cities}), water and food {supplyPrice} a stack. "
    .. "What do you need?",
  short = "Got {paid}, it's {price}. {missing} more please.",
  thanks = "Thanks {name}, safe travels!",
  ad = "WTS Portals to {cities}, {portalPrice} each. /w me \"inv\" for an instant invite.",
  adSupplies = "WTS Mage water and food, {supplyPrice} a stack. /w me and trade.",
  queue = "You're #{position} in line, {wait}. I'll whisper you when it's your turn.",
  price = "Portals {portalPrices}. Water and food {supplyPrice} a stack. Whisper a city and I'll invite you.",
  busy = "brb, back in a few min. You're on my list.",
}

local MIN_AD_GAP = 30
local lastAd = 0
local trade = { open = false }
local lastCast = {}

function Service.Template(key)
  local custom = ns.settings.whispers[key]
  if type(custom) == "string" and custom ~= "" then return custom end
  return L[Service.TEMPLATES[key]] or Service.TEMPLATES[key]
end

local function goods(c)
  local parts = {}
  if (c.water or 0) > 0 then
    parts[#parts + 1] = c.water == 1 and L["a stack of water"] or string.format(L["%d stacks of water"], c.water)
  end
  if (c.food or 0) > 0 then
    parts[#parts + 1] = c.food == 1 and L["a stack of food"] or string.format(L["%d stacks of food"], c.food)
  end
  return table.concat(parts, L[" and "])
end

function Service.PortalPrices()
  local prices = ns.settings.prices
  local parts, overrides = {}, {}
  for _, spell in ipairs(ns.Spells.Portals()) do
    local own = prices.dest and prices.dest[spell.city.key]
    if own and own > 0 and own ~= prices.portal then
      overrides[#overrides + 1] = spell.city.short .. " " .. Money.Short(own)
    else
      parts[#parts + 1] = spell.city.short
    end
  end
  local text = Money.Short(prices.portal)
  if #parts > 0 then text = text .. " (" .. table.concat(parts, ", ") .. ")" end
  if #overrides > 0 then text = text .. ", " .. table.concat(overrides, ", ") end
  return text
end

function Service.Values(c, extra)
  local prices = ns.settings.prices
  local due = c and Flow.Price(c, prices) or prices.portal
  local city = c and c.dest and Data.CITY[c.dest]
  local paid = c and c.paid or 0
  return {
    name = c and c.name or "",
    city = city and city.name or "",
    cities = Templates.List(ns.Spells.Destinations(), L[" and "]),
    price = Money.Short(due),
    portalPrice = Money.Short(prices.portal),
    supplyPrice = Money.Short(prices.water),
    goods = c and goods(c) or "",
    paid = Money.Short(paid),
    missing = Money.Short(math.max(0, due - paid)),
    zone = ns.Zone(),
    portalPrices = Service.PortalPrices(),
    position = extra and extra.position or 1,
    wait = extra and extra.wait or "",
  }
end

function Service.Render(key, c, extra)
  local text = Templates.Pick(Service.Template(key), function(n) return math.random(n) end)
  return Templates.Fill(text or "", Service.Values(c, extra))
end

function Service.WhisperKey(c)
  if c.kind == "portal" then return c.dest and "quote" or "ask" end
  if c.kind == "water" or c.kind == "food" then return "supply" end
  return "mage"
end

function Service.Whisper(c, key)
  if not c then return end
  local text = Service.Render(key or Service.WhisperKey(c), c)
  if ns.Whisper(text, c.fullName or c.name) then Customers.Event(c, "whispered") end
end

function Service.Invite(c)
  if not c then return end
  if IsInGroup() and not ns.IsLeader() then
    ns.Print(L["You are not the group leader."])
    return
  end
  ns.Invite(c.fullName or c.name)
  Customers.Event(c, "invited")
end

function Service.Thank(c)
  if not c then return end
  ns.Whisper(Service.Render("thanks", c), c.fullName or c.name)
  if c.inGroup and ns.IsLeader() then ns.Uninvite(c.fullName or c.name) end
  Customers.Event(c, "thanked")
end

function Service.Short(c)
  if not c then return end
  ns.Whisper(Service.Render("short", c), c.fullName or c.name)
  Customers.Event(c, "asked_short")
end

function Service.Done(c)
  if not c then return end
  Customers.Event(c, "done")
  Customers.Remove(c)
  Customers.Next()
end

function Service.TradeOpen()
  return trade.open
end

function Service.TradeCustomer()
  if not trade.open then return nil end
  return trade.customer
end

local function freeTradeSlot()
  for slot = 1, Data.TRADE_SLOTS do
    if not ns.TradeSlotItem(slot) then return slot end
  end
  return nil
end

local function placedOf(kind)
  local count = 0
  for slot = 1, Data.TRADE_SLOTS do
    local item, n = ns.TradeSlotItem(slot)
    local entry = item and Data.ConjuredByItem(item)
    if entry and entry.kind == kind then count = count + n end
  end
  return count
end

local function pickStack(kind, level, used)
  for i = #Data.CONJURE[kind], 1, -1 do
    local entry = Data.CONJURE[kind][i]
    if not level or entry.level <= level then
      for _, stack in ipairs(ns.BagStacks(entry.item)) do
        local id = stack.bag .. ":" .. stack.slot
        if not stack.locked and not used[id] then
          used[id] = true
          return stack, entry
        end
      end
    end
  end
  return nil
end

function Service.Fill(c)
  c = c or Service.TradeCustomer()
  if not trade.open or not c then return end
  local used, steps = {}, 0
  local function step()
    steps = steps + 1
    if not trade.open or steps > 12 then return end
    for _, kind in ipairs({ "water", "food" }) do
      local wanted = (c[kind] or 0) * Data.STACK
      if wanted > 0 and placedOf(kind) < wanted then
        local slot = freeTradeSlot()
        if not slot then return end
        local stack = pickStack(kind, c.level, used)
        if not stack then
          ns.Print(string.format(L["No %s left in your bags. Conjure more."], L[kind]))
          return
        end
        ns.PutInTrade(stack.bag, stack.slot, slot)
        C_Timer.After(0.25, step)
        return
      end
    end
    Customers.Event(c, "filled")
  end
  step()
end

function Service.RecordTrade(c, amount)
  local prices = ns.settings.prices
  local due = math.max(0, Flow.Price(c, prices) - (c.paid or 0))
  Customers.Event(c, "trade_done", { amount = amount, price = Flow.Price(c, prices) })
  local service = c.kind
  if service == "mage" then service = "other" end
  ns.ledger:Record({ time = ns.Now(), name = c.name, service = service, dest = c.dest, price = due, paid = amount,
    class = c.class })
  c.history = ns.ledger:History(c.name)
  ns.Session.Add(amount, math.max(0, amount - due))
  if c.short and c.short > 0 then
    ns.Print(string.format(L["%s paid %s, %s short."], c.name, Money.Short(amount), Money.Short(c.short)))
  elseif amount > 0 then
    ns.Print(string.format(L["%s paid %s (tip %s)."], c.name, Money.Short(amount), Money.Short(c.tip or 0)))
  end
end

ns.On("TRADE_SHOW", function()
  trade = { open = true, offered = 0, name = ns.TradePartner() }
  local c = trade.name and Customers.Find(trade.name)
  if not c and trade.name and ns.settings.open then
    c = Customers.Add(trade.name, { kind = "mage" }, { manual = true, source = "trade", place = L["trade"], rank = 1 })
  end
  trade.customer = c
  if c then
    Customers.SetActive(c)
    Customers.Event(c, "trade_open")
  end
  ns.Changed()
end)

ns.On("TRADE_MONEY_CHANGED", function()
  if not trade.open then return end
  trade.offered = ns.TradeTargetMoney()
  if trade.customer then Customers.Event(trade.customer, "trade_money", { amount = trade.offered }) end
end)

ns.On("TRADE_ACCEPT_UPDATE", function()
  if not trade.open then return end
  trade.offered = ns.TradeTargetMoney()
  trade.accepting = true
end)

local function finishTrade()
  local c = trade.customer
  local amount = trade.offered or 0
  trade = { open = false }
  if c then Service.RecordTrade(c, amount) end
  ns.Changed()
end

ns.On("UI_INFO_MESSAGE", function(_, message)
  if trade.customer and ns.Text(message) and message == ERR_TRADE_COMPLETE then finishTrade() end
end)

ns.On("TRADE_CLOSED", function()
  C_Timer.After(0.5, function()
    if trade.open and trade.customer then
      Customers.Event(trade.customer, "trade_cancel")
      trade = { open = false }
      ns.Changed()
    elseif trade.open then
      trade = { open = false }
      ns.Changed()
    end
  end)
end)

ns.On("TRADE_REQUEST_CANCEL", function()
  if trade.customer then Customers.Event(trade.customer, "trade_cancel") end
  trade = { open = false }
  ns.Changed()
end)

ns.On("GROUP_ROSTER_UPDATE", function()
  local present = ns.GroupNames()
  for _, c in ipairs(Customers.All()) do
    local here = present[c.key] ~= nil
    if here and not c.inGroup then
      Customers.Event(c, "joined")
    elseif not here and c.inGroup then
      Customers.Event(c, "left")
    end
  end
end)

local function systemPattern(format)
  if type(format) ~= "string" then return nil end
  local pattern = string.gsub(format, "([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
  pattern = string.gsub(pattern, "%%%%s", "(.+)")
  return "^" .. pattern .. "$"
end

local declined, busy

ns.On("CHAT_MSG_SYSTEM", function(text)
  text = ns.Text(text)
  if not text then return end
  declined = declined or systemPattern(ERR_DECLINE_GROUP_S)
  busy = busy or systemPattern(ERR_ALREADY_IN_GROUP_S)
  local name, note = nil, nil
  if declined then name = string.match(text, declined) end
  if name then
    note = L["declined"]
  elseif busy then
    name = string.match(text, busy)
    note = L["in a group"]
  end
  local c = name and Customers.Find(name)
  if c then
    Customers.Event(c, "declined")
    c.note = note
  end
end)

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spell)
  if ns.IsSecret(unit) or unit ~= "player" then return end
  spell = ns.Number(spell)
  local info = spell and ns.Spells.CityOfSpell(spell)
  if not info or not info.portal then return end
  lastCast[info.city] = ns.Clock()
  for _, c in ipairs(Customers.All()) do
    if c.inGroup and (c.dest == info.city or (not c.dest and Flow.WantsPortal(c))) then
      Customers.Event(c, "cast", { dest = info.city })
    end
  end
end)

function Service.PortalOpen(city)
  return city and lastCast[city] and ns.Clock() - lastCast[city] < 60
end

function Service.AdText()
  local lines = {}
  local custom = Templates.Lines(ns.settings.ads.lines)
  if #custom > 0 then
    lines = custom
  else
    if ns.Spells.HasPortals() then lines[#lines + 1] = Service.Template("ad") end
    if ns.settings.ads.supplies and ns.Spells.Conjure("water") then
      lines[#lines + 1] = Service.Template("adSupplies")
    end
  end
  if #lines == 0 then return nil end
  return Templates.Fill(lines[math.random(#lines)], Service.Values(nil))
end

function Service.AdReadyIn()
  local gap = math.max(MIN_AD_GAP, ns.settings.ads.interval or 120)
  return math.max(0, gap - (ns.Clock() - lastAd))
end

function Service.PostAd()
  local wait = Service.AdReadyIn()
  if wait > 0 then
    ns.Print(string.format(L["Next ad in %d s."], math.ceil(wait)))
    return false
  end
  local text = Service.AdText()
  if not text then
    ns.Print(L["Nothing to advertise yet."])
    return false
  end
  local target = ns.settings.ads.channel
  local ok
  if target == "say" or target == "yell" then
    ok = ns.SendPublic(text, string.upper(target))
  else
    local id = ns.ChannelId(target)
    if not id then
      ns.Print(string.format(L["You are not in the %s channel."], target))
      return false
    end
    ok = ns.SendPublic(text, "CHANNEL", id)
  end
  if ok then lastAd = ns.Clock() end
  ns.Changed()
  return ok
end

function Service.Split(kind)
  kind = kind or "water"
  if ns.InCombat() then return end
  local stack = pickStack(kind, nil, {})
  local size = math.max(1, math.min(19, ns.settings.stackSize or 5))
  if not stack or stack.count <= size then
    ns.Print(L["No stack large enough to split."])
    return
  end
  local bag, slot = ns.FreeBagSlot()
  if not bag then
    ns.Print(L["No free bag slot."])
    return
  end
  if not ns.CursorEmpty() then return end
  pcall(C_Container.SplitContainerItem, stack.bag, stack.slot, size)
  pcall(C_Container.PickupContainerItem, bag, slot)
end

function Service.ConjuredStock()
  local out = {}
  for _, kind in ipairs({ "water", "food", "gem" }) do
    for _, entry in ipairs(Data.CONJURE[kind]) do
      local count = ns.ItemCount(entry.item)
      if count > 0 then out[#out + 1] = { entry = entry, count = count } end
    end
  end
  return out
end

function Service.StockOf(kind)
  local total = 0
  for _, entry in ipairs(Data.CONJURE[kind] or {}) do total = total + ns.ItemCount(entry.item) end
  return total
end

ns.On("BAG_UPDATE_DELAYED", ns.Changed)
