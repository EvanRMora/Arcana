local _, ns = ...

local L = ns.L
local Data = ns.Data
local Flow = ns.Flow

local Customers = {}
ns.Customers = Customers

local list = {}
local byKey = {}
local lastAdded = {}
local active
local parser

local SOURCES = {
  CHAT_MSG_SAY = "say",
  CHAT_MSG_YELL = "yell",
  CHAT_MSG_CHANNEL = "channel",
  CHAT_MSG_WHISPER = "whisper",
  CHAT_MSG_GUILD = "guild",
}

local function words(text)
  local out = {}
  for word in string.gmatch(text or "", "[^,%s]+") do out[#out + 1] = word end
  return out
end

function Customers.RebuildParser()
  local k = ns.settings.keywords
  parser = ns.Parser.New({
    portal = words(k.portal),
    water = words(k.water),
    food = words(k.food),
    buy = words(k.buy),
    sell = words(k.sell),
    ignore = (function()
      local out = {}
      for phrase in string.gmatch(k.ignore or "", "[^,]+") do
        phrase = string.gsub(phrase, "^%s+", "")
        phrase = string.gsub(phrase, "%s+$", "")
        if phrase ~= "" then out[#out + 1] = phrase end
      end
      return out
    end)(),
  })
end

function Customers.Parser()
  if not parser then Customers.RebuildParser() end
  return parser
end

function Customers.All()
  return list
end

function Customers.Count()
  return #list
end

function Customers.Find(name)
  local key = ns.Key(ns.ShortName(name))
  return key and byKey[key] or nil
end

function Customers.Active()
  if active and byKey[active.key] ~= active then active = nil end
  return active
end

local busy = false

function Customers.Busy()
  return busy and ns.Feature("busy")
end

function Customers.SetBusy(on)
  busy = on and true or false
  ns.Fire("ARCANA_BUSY", busy)
  ns.Changed()
end

local batch

function Customers.Batch()
  return batch
end

function Customers.StartBatch(dest, members)
  if batch then ns.Flow.BatchDisband(batch) end
  batch = ns.Flow.NewBatch(dest, members, 4)
  batch.all = {}
  for i, c in ipairs(batch.members) do batch.all[i] = c end
  if batch.members[1] then Customers.SetActive(batch.members[1]) end
  ns.Fire("ARCANA_BATCH", batch)
  ns.Changed()
  return batch
end

function Customers.EndBatch()
  if not batch then return end
  local all = batch.all or batch.members
  ns.Flow.BatchDisband(batch)
  batch = nil
  for _, c in ipairs(all) do
    if c.status == "done" or c.thanked then Customers.Remove(c) end
  end
  ns.Changed()
end

function Customers.SetActive(customer)
  active = customer
  ns.Fire("ARCANA_ACTIVE", customer)
  ns.Changed()
end

function Customers.IsBlocked(name)
  local key = ns.Key(ns.ShortName(name))
  return key ~= nil and ns.db.blocked[key] ~= nil
end

function Customers.Block(name)
  local short = ns.ShortName(name)
  local key = ns.Key(short)
  if not key then return end
  ns.db.blocked[key] = { name = short, time = ns.Now() }
  local customer = byKey[key]
  if customer then Customers.Remove(customer) end
  ns.Changed()
end

function Customers.Unblock(name)
  local key = ns.Key(ns.ShortName(name))
  if key then ns.db.blocked[key] = nil end
  ns.Changed()
end

function Customers.Remove(customer)
  for i = #list, 1, -1 do
    if list[i] == customer then table.remove(list, i) end
  end
  byKey[customer.key] = nil
  if active == customer then
    active = nil
    ns.Fire("ARCANA_ACTIVE", nil)
  end
  ns.Changed()
end

function Customers.Clear()
  list, byKey, active = {}, {}, nil
  ns.Fire("ARCANA_ACTIVE", nil)
  ns.Changed()
end

local function factionOf(race)
  return race and Data.RACE_FACTION[race] or nil
end

local function placeOf(source, channel, guid)
  if guid and ns.GuidNearby(guid) then return L["nearby"], 1 end
  if source == "say" then return L["in range"], 1 end
  if source == "yell" then return L["close"], 2 end
  if source == "whisper" then return L["whisper"], 3 end
  if source == "guild" then return L["guild"], 4 end
  local zone = channel and string.match(channel, "%-%s*(.+)$")
  if zone == "City" then zone = ns.Zone() end
  if zone and zone ~= "" then return zone, 3 end
  return channel or "", 5
end

function Customers.Add(name, request, info)
  info = info or {}
  local short = ns.ShortName(name)
  local key = ns.Key(short)
  if not key then return nil, "noname" end
  if Customers.IsBlocked(short) then return nil, "blocked" end
  local now = ns.Clock()
  local existing = byKey[key]
  if existing then
    Flow.Merge(existing, request, now)
    existing.text = info.text or existing.text
    existing.place, existing.rank = info.place or existing.place, info.rank or existing.rank
    ns.Changed()
    return existing, "merged"
  end
  local cooldown = (ns.settings.cooldown or 10) * 60
  if not info.manual and info.source ~= "whisper" and lastAdded[key] and now - lastAdded[key] < cooldown then
    return nil, "cooldown"
  end
  if #list >= (ns.settings.maxQueue or 30) then return nil, "full" end
  if not info.manual and ns.SyncClaimed and ns.SyncClaimed(key) then return nil, "claimed" end
  local customer = Flow.New(short, request, now)
  customer.fullName = name
  customer.text = info.text
  customer.source = info.source
  customer.place, customer.rank = info.place, info.rank
  customer.class, customer.race = info.class, info.race
  customer.faction = factionOf(info.race)
  customer.history = ns.ledger:History(short)
  list[#list + 1] = customer
  byKey[key] = customer
  lastAdded[key] = now
  ns.ledger:Seen(short, ns.Now(), info.class)
  if not Customers.Active() and not Customers.Busy() then active = customer end
  ns.Fire("ARCANA_ADDED", customer)
  ns.Changed()
  return customer, "added"
end

function Customers.Event(customer, event, data)
  if not customer then return end
  Flow.Event(customer, event, data, ns.Clock())
  if customer.status == "done" then
    ns.Fire("ARCANA_DONE", customer)
  end
  ns.Changed()
end

function Customers.Next()
  local current = Customers.Active()
  local best
  for _, customer in ipairs(list) do
    if customer ~= current and customer.status ~= "done" then
      if not best or customer.seen < best.seen then best = customer end
    end
  end
  Customers.SetActive(best or current)
  return best
end

function Customers.Sorted()
  local sorted = {}
  for i = 1, #list do sorted[i] = list[i] end
  table.sort(sorted, function(a, b)
    if a == active then return true end
    if b == active then return false end
    if (a.rank or 5) ~= (b.rank or 5) then return (a.rank or 5) < (b.rank or 5) end
    return a.seen < b.seen
  end)
  return sorted
end

local function expire()
  local now = ns.Clock()
  local limit = (ns.settings.expire or 10) * 60
  local changed = false
  for i = #list, 1, -1 do
    local c = list[i]
    local stale = c.status == "new" and now - c.updated > limit
    local finished = c.status == "done" and now - c.updated > 20
    if (stale or finished) and c ~= active then
      byKey[c.key] = nil
      table.remove(list, i)
      changed = true
    end
  end
  if changed then ns.Changed() end
end

local playerKey
local function isSelf(name)
  playerKey = playerKey or ns.Key(ns.ShortName(ns.UnitFullName("player")))
  return ns.Key(ns.ShortName(name)) == playerKey
end

local function listening(source, channel)
  local listen = ns.settings.listen
  if source == "channel" then
    local lower = string.lower(channel or "")
    if string.find(lower, "trade", 1, true) then return listen.trade end
    if string.find(lower, "general", 1, true) then return listen.general end
    if string.find(lower, "lookingforgroup", 1, true) or string.find(lower, "lfg", 1, true) then return listen.lfg end
    return listen.general
  end
  return listen[source]
end

function Customers.OnChat(event, text, sender, _, channel, _, _, _, _, _, _, _, guid)
  if not ns.settings.open then return end
  local source = SOURCES[event]
  text, sender = ns.Text(text), ns.Text(sender)
  if not source or not text or not sender or isSelf(sender) then return end
  if not listening(source, channel) then return end
  local whisper = source == "whisper"
  local request, reason = Customers.Parser():Classify(text, { whisper = whisper, channel = channel })
  if not request then
    ns.Fire("ARCANA_SEEN", sender, text, reason)
    return
  end
  if whisper and not ns.settings.autoAddWhispers and not Customers.Find(sender) then return end
  if request.kind == "portal" and request.from and request.from ~= ns.Spells.Here() and ns.Spells.Here() then
    ns.Fire("ARCANA_SEEN", sender, text, "elsewhere")
    return
  end
  local class, race = ns.GuidInfo(guid)
  local place, rank = placeOf(source, ns.Text(channel), guid)
  local customer, why = Customers.Add(sender, request, {
    text = text, source = source, place = place, rank = rank, class = class, race = race,
  })
  ns.Fire("ARCANA_SEEN", sender, text, why)
  if customer and why == "added" then ns.Ping() end
end

for event in pairs(SOURCES) do
  ns.On(event, function(...) Customers.OnChat(event, ...) end)
end

ns.On("ARCANA_LOADED", function()
  Customers.RebuildParser()
  C_Timer.NewTicker(15, expire)
end)

ns.On("ARCANA_FEATURE", function(key, on)
  if key == "busy" and not on and busy then Customers.SetBusy(false) end
  if key == "batch" and not on then Customers.EndBatch() end
end)
