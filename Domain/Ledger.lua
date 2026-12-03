local _, ns = ...

local Ledger = {}
Ledger.__index = Ledger
ns.Ledger = Ledger

Ledger.MAX_SALES = 2000
Ledger.DAY = 86400

function Ledger.New(db)
  db.sales = db.sales or {}
  db.customers = db.customers or {}
  return setmetatable({ db = db }, Ledger)
end

function Ledger:History(name)
  return name and self.db.customers[string.lower(name)] or nil
end

function Ledger.DayStart(t)
  return t - (t % Ledger.DAY)
end

function Ledger:Record(sale)
  local paid = math.max(0, math.floor(sale.paid or 0))
  local price = math.max(0, math.floor(sale.price or 0))
  local entry = {
    t = sale.time,
    n = sale.name,
    s = sale.service or "portal",
    d = sale.dest,
    p = paid,
    tip = math.max(0, paid - price),
  }
  if entry.n then
    local key = string.lower(entry.n)
    local history = self.db.customers[key]
    if not history then
      history = { name = entry.n, served = 0, paid = 0, tips = 0 }
      self.db.customers[key] = history
    end
    history.served = history.served + 1
    history.paid = history.paid + paid
    history.tips = history.tips + entry.tip
    history.last = entry.t
  end
  local sales = self.db.sales
  sales[#sales + 1] = entry
  if #sales > Ledger.MAX_SALES then
    local drop = #sales - Ledger.MAX_SALES
    local fresh = {}
    for i = drop + 1, #sales do fresh[#fresh + 1] = sales[i] end
    self.db.sales = fresh
  end
  return entry
end

function Ledger:Each(from, to, fn)
  for _, sale in ipairs(self.db.sales) do
    if sale.t >= from and sale.t < to then fn(sale) end
  end
end

function Ledger:Summary(from, to)
  local out = { total = 0, tips = 0, count = 0, tipped = 0, customers = 0, byService = {}, byDest = {} }
  local seen = {}
  self:Each(from, to, function(sale)
    out.total = out.total + sale.p
    out.tips = out.tips + sale.tip
    out.count = out.count + 1
    if sale.tip > 0 then out.tipped = out.tipped + 1 end
    local key = sale.n and string.lower(sale.n)
    if key and not seen[key] then
      seen[key] = true
      out.customers = out.customers + 1
    end
    local bucket = out.byService[sale.s]
    if not bucket then
      bucket = { total = 0, tips = 0, count = 0 }
      out.byService[sale.s] = bucket
    end
    bucket.total = bucket.total + sale.p
    bucket.tips = bucket.tips + sale.tip
    bucket.count = bucket.count + 1
    if sale.d then out.byDest[sale.d] = (out.byDest[sale.d] or 0) + 1 end
  end)
  out.avgTip = out.count > 0 and math.floor(out.tips / out.count + 0.5) or 0
  return out
end

function Ledger:TopTippers(from, to, limit)
  local totals, names = {}, {}
  self:Each(from, to, function(sale)
    if sale.n and sale.tip > 0 then
      local key = string.lower(sale.n)
      totals[key] = (totals[key] or 0) + sale.tip
      names[key] = sale.n
    end
  end)
  local list = {}
  for key, tips in pairs(totals) do list[#list + 1] = { name = names[key], tips = tips } end
  table.sort(list, function(a, b)
    if a.tips ~= b.tips then return a.tips > b.tips end
    return a.name < b.name
  end)
  while #list > (limit or 5) do table.remove(list) end
  return list
end

function Ledger:Daily(now, days)
  local today = Ledger.DayStart(now)
  local bars = {}
  for i = days - 1, 0, -1 do
    local from = today - i * Ledger.DAY
    local summary = { total = 0, count = 0, from = from }
    self:Each(from, from + Ledger.DAY, function(sale)
      summary.total = summary.total + sale.p
      summary.count = summary.count + 1
    end)
    bars[#bars + 1] = summary
  end
  return bars
end

function Ledger.PerHour(total, seconds)
  if not seconds or seconds < 60 then return 0 end
  return math.floor(total * 3600 / seconds + 0.5)
end

function Ledger:Reset()
  self.db.sales = {}
end
