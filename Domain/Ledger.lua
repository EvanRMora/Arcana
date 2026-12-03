local _, ns = ...

local Ledger = {}
Ledger.__index = Ledger
ns.Ledger = Ledger

Ledger.MAX_SALES = 2000
Ledger.DAY = 86400

Ledger.SCHEMA = 2

function Ledger.NewCustomer(name)
  return { name = name, served = 0, paid = 0, tips = 0, services = {}, note = "" }
end

function Ledger.FixCustomer(h, name)
  h.name = type(h.name) == "string" and h.name or name
  h.served = tonumber(h.served) or 0
  h.paid = tonumber(h.paid) or 0
  h.tips = tonumber(h.tips) or 0
  if type(h.services) ~= "table" then h.services = {} end
  if type(h.note) ~= "string" then h.note = "" end
  return h
end

function Ledger.Migrate(db)
  db.sales = type(db.sales) == "table" and db.sales or {}
  db.customers = type(db.customers) == "table" and db.customers or {}
  local version = tonumber(db.schema) or 1
  if version < 2 then
    for key, h in pairs(db.customers) do
      if type(h) ~= "table" then
        db.customers[key] = nil
      else
        Ledger.FixCustomer(h, key)
      end
    end
    for _, sale in ipairs(db.sales) do
      local h = sale.n and db.customers[string.lower(sale.n)]
      if h then
        h.services[sale.s or "portal"] = (h.services[sale.s or "portal"] or 0) + 1
        if not h.first or (sale.t and sale.t < h.first) then h.first = sale.t end
      end
    end
  end
  db.schema = Ledger.SCHEMA
  return db
end

function Ledger.New(db)
  Ledger.Migrate(db)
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
    pr = price,
    tip = math.max(0, paid - price),
  }
  if entry.n then
    local key = string.lower(entry.n)
    local history = self.db.customers[key]
    if not history then
      history = Ledger.NewCustomer(entry.n)
      self.db.customers[key] = history
    end
    Ledger.FixCustomer(history, entry.n)
    history.served = history.served + 1
    history.paid = history.paid + paid
    history.tips = history.tips + entry.tip
    history.last = entry.t
    history.first = history.first or entry.t
    if sale.class then history.class = sale.class end
    history.services[entry.s] = (history.services[entry.s] or 0) + 1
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

function Ledger:Note(name, text)
  if not name then return end
  local key = string.lower(name)
  local h = self.db.customers[key]
  if not h then
    h = Ledger.NewCustomer(name)
    self.db.customers[key] = h
  end
  h.note = string.sub(tostring(text or ""), 1, 200)
end

local SORTS = {
  last = function(a, b) return (a.last or 0) > (b.last or 0) end,
  tips = function(a, b) return (a.tips or 0) > (b.tips or 0) end,
  served = function(a, b) return (a.served or 0) > (b.served or 0) end,
}

function Ledger:Customers(query, sortBy, blocked)
  local list = {}
  query = query and string.lower(query) or ""
  for key, h in pairs(self.db.customers) do
    local hay = string.lower((h.name or key) .. " " .. (h.note or "") .. " " .. (h.class or ""))
    if query == "" or string.find(hay, query, 1, true) then
      local row = {
        key = key, name = h.name or key, class = h.class, served = h.served or 0, paid = h.paid or 0,
        tips = h.tips or 0, last = Ledger.LastSeen(h), note = h.note or "", services = h.services or {},
        blocked = blocked and blocked[key] ~= nil or false,
      }
      row.avgTip = row.served > 0 and math.floor(row.tips / row.served + 0.5) or 0
      list[#list + 1] = row
    end
  end
  local cmp = SORTS[sortBy or "last"] or SORTS.last
  table.sort(list, function(a, b)
    if cmp(a, b) then return true end
    if cmp(b, a) then return false end
    return a.key < b.key
  end)
  return list
end

local function csvField(value)
  local text = tostring(value == nil and "" or value)
  if string.find(text, "[,\"\r\n]") then text = "\"" .. string.gsub(text, "\"", "\"\"") .. "\"" end
  return text
end

function Ledger:CSV(from, to, format, money)
  local stamp = date or os.date
  format = format or function(t) return stamp("%Y-%m-%d", t), stamp("%H:%M:%S", t) end
  money = money or function(v) return string.format("%.2f", v / 10000) end
  local lines = { "date,time,customer,service,destination,price,tip,total" }
  self:Each(from, to, function(sale)
    local day, clock = format(sale.t)
    local price = sale.pr or math.max(0, (sale.p or 0) - (sale.tip or 0))
    lines[#lines + 1] = table.concat({ csvField(day), csvField(clock), csvField(sale.n), csvField(sale.s),
      csvField(sale.d), csvField(money(price)), csvField(money(sale.tip or 0)), csvField(money(sale.p or 0)) }, ",")
  end)
  return table.concat(lines, "\n"), #lines - 1
end

function Ledger:Seen(name, t, class)
  local h = name and self.db.customers[string.lower(name)]
  if not h then return end
  h.seen = t
  if class then h.class = class end
end

function Ledger.LastSeen(h)
  if not h then return nil end
  local last, seen = h.last or 0, h.seen or 0
  local best = math.max(last, seen)
  return best > 0 and best or nil
end
