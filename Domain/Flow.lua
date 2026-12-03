local _, ns = ...

local Flow = {}
ns.Flow = Flow

Flow.REINVITE_AFTER = 30
Flow.STATUS = {
  new = "new",
  whispered = "whispered",
  invited = "invited",
  joined = "joined",
  ported = "ported",
  paid = "paid",
  thanked = "thanked",
  done = "done",
  declined = "declined",
  left = "left",
}

function Flow.New(name, request, now)
  request = request or {}
  return {
    name = name,
    key = string.lower(name or ""),
    kind = request.kind or "portal",
    dest = request.dest,
    from = request.from,
    water = request.water and (request.stacks or 1) or 0,
    food = request.food and (request.stacks or 1) or 0,
    level = request.level,
    seen = now,
    updated = now,
    status = "new",
    paid = 0,
    tip = 0,
  }
end

function Flow.WantsPortal(c)
  return c.kind == "portal" or (c.kind == "mage" and c.dest ~= nil)
end

function Flow.WantsSupplies(c)
  return (c.water or 0) > 0 or (c.food or 0) > 0
end

function Flow.Merge(c, request, now)
  if request.dest then c.dest = request.dest end
  if request.from then c.from = request.from end
  if request.kind == "portal" and c.kind ~= "portal" then c.kind = "portal" end
  if request.water then c.water = math.max(c.water or 0, request.stacks or 1) end
  if request.food then c.food = math.max(c.food or 0, request.stacks or 1) end
  if request.level then c.level = request.level end
  if c.kind == "mage" and (request.water or request.food) then c.kind = request.water and "water" or "food" end
  c.updated = now
end

function Flow.Price(c, prices)
  local total = 0
  if Flow.WantsPortal(c) then total = total + (prices.portal or 0) end
  total = total + (c.water or 0) * (prices.water or 0)
  total = total + (c.food or 0) * (prices.food or 0)
  return total
end

local function stamp(c, now)
  c.updated = now or c.updated
end

local handlers = {}

function handlers.whispered(c)
  c.whispered = true
  if c.status == "new" then c.status = "whispered" end
end

function handlers.invited(c, _, now)
  c.invitedAt = now
  if c.status == "new" or c.status == "whispered" or c.status == "declined" then c.status = "invited" end
end

function handlers.declined(c)
  if c.status == "invited" then c.status = "declined" end
  c.invitedAt = nil
end

function handlers.joined(c)
  c.inGroup = true
  if c.status == "new" or c.status == "whispered" or c.status == "invited" or c.status == "declined" then
    c.status = "joined"
  end
end

function handlers.left(c)
  c.inGroup = false
  if c.status == "thanked" then
    c.status = "done"
  elseif c.ported or c.status == "paid" then
    c.status = c.status == "paid" and "paid" or "left"
  elseif c.status == "joined" or c.status == "invited" then
    c.status = "left"
  end
end

function handlers.cast(c, data)
  if not Flow.WantsPortal(c) then return end
  if data and data.dest and c.dest and data.dest ~= c.dest then return end
  if data and data.dest and not c.dest then c.dest = data.dest end
  if c.inGroup or (data and data.force) then
    c.ported = true
    if c.status == "joined" then c.status = "ported" end
  end
end

function handlers.trade_open(c)
  c.trading = true
  c.offered = 0
end

function handlers.filled(c)
  c.filled = true
end

function handlers.trade_money(c, data)
  c.offered = math.max(0, math.floor((data and data.amount) or 0))
end

function handlers.trade_cancel(c)
  c.trading = false
  c.offered = 0
  c.filled = nil
end

function handlers.trade_done(c, data)
  c.trading = false
  local amount = math.max(0, math.floor((data and data.amount) or c.offered or 0))
  c.paid = (c.paid or 0) + amount
  c.offered = 0
  c.traded = true
  if Flow.WantsSupplies(c) and c.filled then c.supplied = true end
  local price = (data and data.price) or 0
  c.tip = math.max(0, c.paid - price)
  c.short = math.max(0, price - c.paid)
  if c.short == 0 then c.askedShort = nil end
  if c.status ~= "thanked" and c.status ~= "done" then c.status = "paid" end
end

function handlers.asked_short(c)
  c.askedShort = true
end

function handlers.thanked(c)
  c.thanked = true
  if c.inGroup then
    c.status = "thanked"
  else
    c.status = "done"
  end
end

function handlers.done(c)
  c.status = "done"
end

function Flow.Event(c, event, data, now)
  local handler = handlers[event]
  if not handler then return false end
  handler(c, data, now)
  stamp(c, now)
  return true
end

local function step(id, wait)
  return { id = id, wait = wait == true }
end

function Flow.Next(c, ctx)
  ctx = ctx or {}
  local now = ctx.now or 0
  if c.status == "done" then return step("done") end
  if not c.whispered and not ctx.skipWhisper then return step("whisper") end
  local portal = Flow.WantsPortal(c)
  local supplies = Flow.WantsSupplies(c)
  if ctx.tradeOpen and ctx.tradeWith then
    if supplies and not c.filled and not c.supplied then return step("fill") end
    return step("accept", true)
  end
  if portal and not c.ported then
    if not c.inGroup then
      if c.status == "left" then return step("thank") end
      if c.invitedAt and now - c.invitedAt < Flow.REINVITE_AFTER then return step("waitjoin", true) end
      return step("invite")
    end
    if ctx.payFirst and not c.traded then return step("trade") end
    if not c.dest then return step("pickdest", true) end
    return step("cast")
  end
  if not c.traded or ((c.short or 0) > 0 and c.askedShort) then
    if portal and c.status == "left" then return step("thank") end
    return step("trade")
  end
  if (c.short or 0) > 0 and not c.askedShort then return step("short") end
  if not c.thanked then return step("thank") end
  return step("done")
end
