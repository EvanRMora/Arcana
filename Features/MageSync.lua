local _, ns = ...

local L = ns.L
local Sync = ns.Sync
local Customers = ns.Customers

local Mage = {}
ns.MageSync = Mage

local CLAIM_TTL = 600
local claims = {}
local peers = {}
local outbound
local inbound = {}
local registered = false
local stats = { sent = 0, dropped = 0, ignored = 0, received = 0 }

local function now()
  return ns.Clock()
end

local function channel()
  local pick = ns.settings.sync.channel
  if pick == "party" then
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
    return nil
  end
  if ns.InGuild() then return "GUILD" end
  return nil
end

function Mage.Enabled()
  return ns.Feature("sync")
end

function Mage.Register()
  if registered then return true end
  registered = ns.RegisterPrefix(Sync.PREFIX)
  return registered
end

function Mage.Send(message)
  if not Mage.Enabled() or not message then return false end
  outbound = outbound or ns.Throttle.Bucket(4, 2)
  if not outbound:Take(now()) then
    stats.dropped = stats.dropped + 1
    return false
  end
  local target = channel()
  if not target then return false end
  Mage.Register()
  local ok = ns.SendAddon(Sync.PREFIX, message, target)
  if ok then stats.sent = stats.sent + 1 end
  return ok
end

function Mage.Hello()
  return Mage.Send(Sync.Hello(ns.Version()))
end

function Mage.Claim(name)
  if not name then return false end
  return Mage.Send(Sync.Claim(ns.ShortName(name)))
end

function Mage.Release(name)
  if not name then return false end
  return Mage.Send(Sync.Release(ns.ShortName(name)))
end

function ns.SyncClaimed(key)
  if not Mage.Enabled() or not key then return false end
  local claim = claims[key]
  if not claim then return false end
  if now() - claim.at > CLAIM_TTL then
    claims[key] = nil
    return false
  end
  return true, claim.by
end

local function allowed(sender)
  local key = ns.Key(sender)
  if not key then return false end
  local bucket = inbound[key]
  if not bucket then
    bucket = ns.Throttle.Bucket(5, 2)
    inbound[key] = bucket
  end
  return bucket:Take(now())
end

function Mage.OnMessage(prefix, message, _, sender)
  if prefix ~= Sync.PREFIX or not Mage.Enabled() then return end
  sender = ns.Text(sender)
  message = ns.Text(message)
  if not sender or not message then
    stats.ignored = stats.ignored + 1
    return
  end
  local me = ns.UnitFullName("player")
  if me and (ns.Key(ns.ShortName(sender)) == ns.Key(ns.ShortName(me)) or ns.Key(sender) == ns.Key(me)) then return end
  if not allowed(sender) then
    stats.ignored = stats.ignored + 1
    return
  end
  local msg = Sync.Decode(message)
  if not msg then
    stats.ignored = stats.ignored + 1
    return
  end
  stats.received = stats.received + 1
  local who = ns.ShortName(sender) or sender
  if msg.kind == "hello" then
    local known = peers[who]
    peers[who] = { version = msg.version, proto = msg.proto, at = now() }
    if not known then Mage.Hello() end
    if msg.proto > Sync.PROTO and not Mage.warned then
      Mage.warned = true
      ns.Print(string.format(L["%s runs a newer Arcana sync (%s). Update when you can."], who, msg.version))
    end
    return
  end
  local key = ns.Key(msg.name)
  if msg.kind == "claim" then
    claims[key] = { by = who, at = now() }
    local c = Customers.Find(msg.name)
    if c and c ~= Customers.Active() and c.status == "new" then
      Customers.Remove(c)
      ns.Print(string.format(L["%s took %s."], who, msg.name))
    end
  elseif msg.kind == "release" then
    local claim = claims[key]
    if claim and claim.by == who then claims[key] = nil end
  end
end

function Mage.Peers()
  local list = {}
  for name, info in pairs(peers) do list[#list + 1] = { name = name, version = info.version } end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

function Mage.Stats()
  return stats
end

function Mage.Reset()
  claims, peers, inbound, outbound = {}, {}, {}, nil
  stats = { sent = 0, dropped = 0, ignored = 0, received = 0 }
end

local claimed = {}

ns.On("ARCANA_ACTIVE", function(c)
  if not c or not Mage.Enabled() or not ns.settings.open then return end
  if claimed[c.key] then return end
  claimed[c.key] = true
  Mage.Claim(c.name)
end)

ns.On("ARCANA_DONE", function(c)
  if c and claimed[c.key] then
    claimed[c.key] = nil
    if Mage.Enabled() then Mage.Release(c.name) end
  end
end)

ns.On("CHAT_MSG_ADDON", Mage.OnMessage)

ns.On("ARCANA_READY", function()
  if Mage.Enabled() then
    Mage.Register()
    C_Timer.After(5, Mage.Hello)
  end
end)

function Mage.Toggled(on)
  if on then
    Mage.Register()
    Mage.Hello()
  end
end

ns.On("ARCANA_FEATURE", function(key, on)
  if key == "sync" then Mage.Toggled(on) end
end)
