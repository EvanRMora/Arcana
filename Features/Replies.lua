local _, ns = ...

local L = ns.L
local Replies = ns.Replies
local Customers = ns.Customers
local Service = ns.Service

local AutoReply = {}
ns.AutoReply = AutoReply

local gate
local toldQueue, toldBusy = {}, {}

local function cooldown()
  return math.max(1, ns.settings.replies.cooldown or 5) * 60
end

local function outbox()
  if not gate or gate.cooldown.seconds ~= cooldown() then
    local old = gate
    gate = ns.Throttle.Gate(1, cooldown(), 20)
    if old then gate.cooldown.last = old.cooldown.last end
  end
  return gate
end

function AutoReply.Pump()
  if not gate then return end
  local item = gate:Pop(ns.Clock())
  if item then ns.Whisper(item.text, item.to) end
end

function AutoReply.Queue(key, to, text)
  if not key or not to or not text or text == "" then return false end
  local ok = outbox():Push(key, { to = to, text = text }, ns.Clock())
  if ok then AutoReply.Pump() end
  return ok
end

function AutoReply.Pending()
  return gate and gate:Size() or 0
end

local function waitText(position)
  local minutes = Replies.WaitMinutes(position, ns.settings.replies.perCustomer)
  return string.format(L["about %d min"], minutes)
end

local function asksPrice(text)
  return ns.Feature("priceReply") and Replies.AsksPrice(text)
end

function AutoReply.OnAdded(c)
  if not ns.settings.open or not c or c.source == "manual" or c.source == "trade" then return end
  if Customers.Busy() then
    if toldBusy[c.key] then return end
    toldBusy[c.key] = true
    AutoReply.Queue(c.key, c.fullName or c.name, Service.Render("busy", c))
    return
  end
  if not ns.Feature("queueReply") or toldQueue[c.key] then return end
  if c.source == "whisper" and asksPrice(c.text) then return end
  local position = Replies.Waiting(Customers.All(), c)
  if position <= 1 and Customers.Active() == c then return end
  toldQueue[c.key] = true
  AutoReply.Queue(c.key, c.fullName or c.name, Service.Render("queue", c,
    { position = position, wait = waitText(position) }))
end

function AutoReply.OnWhisper(text, sender)
  if not ns.settings.open or not ns.Feature("priceReply") then return end
  text, sender = ns.Text(text), ns.Text(sender)
  if not text or not sender or not Replies.AsksPrice(text) then return end
  local key = ns.Key(ns.ShortName(sender))
  if not key or Customers.IsBlocked(sender) then return end
  AutoReply.Queue(key, sender, Service.Render("price", Customers.Find(sender)))
end

function AutoReply.ResetBusy()
  toldBusy = {}
end

ns.On("ARCANA_ADDED", AutoReply.OnAdded)
ns.On("CHAT_MSG_WHISPER", AutoReply.OnWhisper)
ns.On("ARCANA_BUSY", function(on) if on then AutoReply.ResetBusy() end end)
ns.On("ARCANA_LOADED", function() C_Timer.NewTicker(0.5, AutoReply.Pump) end)
