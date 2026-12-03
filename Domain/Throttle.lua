local _, ns = ...

local Throttle = {}
ns.Throttle = Throttle

local Bucket = {}
Bucket.__index = Bucket

function Throttle.Bucket(capacity, refill)
  return setmetatable({ capacity = capacity, refill = refill, tokens = capacity, at = nil }, Bucket)
end

function Bucket:Fill(now)
  if self.at then
    local gained = (now - self.at) / self.refill
    if gained > 0 then self.tokens = math.min(self.capacity, self.tokens + gained) end
  end
  self.at = now
end

function Bucket:Take(now)
  self:Fill(now)
  if self.tokens >= 1 then
    self.tokens = self.tokens - 1
    return true
  end
  return false
end

local Cooldown = {}
Cooldown.__index = Cooldown

function Throttle.Cooldown(seconds)
  return setmetatable({ seconds = seconds, last = {} }, Cooldown)
end

function Cooldown:Ready(key, now)
  local last = self.last[key]
  return last == nil or now - last >= self.seconds
end

function Cooldown:Mark(key, now)
  self.last[key] = now
end

function Cooldown:Take(key, now)
  if not self:Ready(key, now) then return false end
  self:Mark(key, now)
  return true
end

local Gate = {}
Gate.__index = Gate

function Throttle.Gate(gap, perKey, limit)
  return setmetatable({ gap = gap, cooldown = Throttle.Cooldown(perKey), limit = limit or 20, pending = {},
    lastSent = nil }, Gate)
end

function Gate:Push(key, item, now)
  if not self.cooldown:Ready(key, now) then return false, "cooldown" end
  for _, entry in ipairs(self.pending) do
    if entry.key == key then return false, "pending" end
  end
  if #self.pending >= self.limit then return false, "full" end
  self.cooldown:Mark(key, now)
  self.pending[#self.pending + 1] = { key = key, item = item }
  return true
end

function Gate:Pop(now)
  if #self.pending == 0 then return nil end
  if self.lastSent and now - self.lastSent < self.gap then return nil end
  self.lastSent = now
  local entry = table.remove(self.pending, 1)
  return entry.item, entry.key
end

function Gate:Size()
  return #self.pending
end
