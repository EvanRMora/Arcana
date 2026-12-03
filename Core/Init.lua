local ADDON, ns = ...

ns.NAME = ADDON
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
ns.CHANGED = "ARCANA_CHANGED"

local frame = CreateFrame("Frame")
local handlers = {}
local listeners = {}

function ns.On(event, fn)
  local list = handlers[event]
  if not list then
    list = {}
    handlers[event] = list
    if not string.find(event, "^ARCANA_") then frame:RegisterEvent(event) end
  end
  list[#list + 1] = fn
end

function ns.Fire(event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do
    local ok, err = pcall(list[i], ...)
    if not ok then
      local report = geterrorhandler and geterrorhandler()
      if report then report(err) end
    end
  end
end

frame:SetScript("OnEvent", function(_, event, ...)
  ns.Fire(event, ...)
end)

local pending = false
local function flush()
  pending = false
  for i = 1, #listeners do
    local ok, err = pcall(listeners[i])
    if not ok then
      local report = geterrorhandler and geterrorhandler()
      if report then report(err) end
    end
  end
end

function ns.Listen(fn)
  listeners[#listeners + 1] = fn
end

function ns.Changed()
  if pending then return end
  pending = true
  C_Timer.After(0.05, flush)
end

ns.FEATURES = {
  { key = "customers", default = true },
  { key = "options", default = true },
  { key = "export", default = true },
  { key = "queueReply", default = false },
  { key = "priceReply", default = false },
  { key = "busy", default = false },
  { key = "batch", default = true },
  { key = "sync", default = false },
  { key = "log", default = true },
  { key = "mana", default = true },
}

local featureDefaults = {}
for _, f in ipairs(ns.FEATURES) do featureDefaults[f.key] = f.default end

function ns.Feature(key)
  return ns.settings ~= nil and ns.settings.features[key] == true
end

local DEFAULTS = {
  open = false,
  features = featureDefaults,
  prices = { portal = 4000, water = 2500, food = 2500, dest = {}, supplyMin = 0 },
  replies = { cooldown = 5, perCustomer = 60 },
  sync = { channel = "guild" },
  listen = { say = true, yell = true, trade = true, general = true, lfg = true, guild = false, whisper = true },
  cooldown = 10,
  expire = 10,
  maxQueue = 30,
  whisperFirst = true,
  payFirst = false,
  autoAddWhispers = true,
  sound = true,
  keywords = { portal = "", water = "", food = "", buy = "", sell = "", ignore = "" },
  whispers = {},
  ads = {
    lines = "",
    channel = "trade",
    interval = 120,
    supplies = true,
  },
  drink = { enabled = true, percent = 35 },
  restock = { enabled = true },
  window = { scale = 1, alpha = 0.96, locked = false },
  helper = { scale = 1, alpha = 0.96, locked = false, shown = true, compact = false },
  minimap = { hide = false },
  keys = { next = "", ad = "" },
  stackSize = 5,
}

local function fill(target, source)
  for key, value in pairs(source) do
    if type(value) == "table" then
      if type(target[key]) ~= "table" then target[key] = {} end
      fill(target[key], value)
    elseif target[key] == nil then
      target[key] = value
    end
  end
end

ns.DEFAULTS = DEFAULTS

ns.On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  ArcanaDB = type(ArcanaDB) == "table" and ArcanaDB or {}
  ArcanaDB.settings = type(ArcanaDB.settings) == "table" and ArcanaDB.settings or {}
  ArcanaDB.ledger = type(ArcanaDB.ledger) == "table" and ArcanaDB.ledger or {}
  ArcanaDB.blocked = type(ArcanaDB.blocked) == "table" and ArcanaDB.blocked or {}
  ArcanaDB.positions = type(ArcanaDB.positions) == "table" and ArcanaDB.positions or {}
  ArcanaDB.log = type(ArcanaDB.log) == "table" and ArcanaDB.log or {}
  fill(ArcanaDB.settings, DEFAULTS)
  for key, value in pairs(ArcanaDB.settings.prices.dest) do
    if type(value) ~= "number" or value <= 0 then ArcanaDB.settings.prices.dest[key] = nil end
  end
  ArcanaDB.settings.open = false
  ns.db = ArcanaDB
  ns.settings = ArcanaDB.settings
  ns.ledger = ns.Ledger.New(ArcanaDB.ledger)
  ns.Fire("ARCANA_LOADED")
end)

ns.On("PLAYER_LOGIN", function()
  ns.Fire("ARCANA_READY")
  ns.Print(ns.L["loaded. Type /arcana to open."])
end)
