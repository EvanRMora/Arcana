local _, ns = ...

local Ledger = ns.Ledger

local Session = {}
ns.Session = Session

local started = time()
local openSince
local openSeconds = 0
local earned, tips = 0, 0

function Session.Add(amount, tip)
  earned = earned + (amount or 0)
  tips = tips + (tip or 0)
end

function Session.SetOpen(open)
  local now = time()
  if open and not openSince then
    openSince = now
  elseif not open and openSince then
    openSeconds = openSeconds + (now - openSince)
    openSince = nil
  end
end

function Session.OpenSeconds()
  return openSeconds + (openSince and (time() - openSince) or 0)
end

function Session.Started()
  return started
end

function Session.Earned()
  return earned, tips
end

function Session.Range(which)
  local now = time()
  if which == "session" then return started, now + 1 end
  if which == "today" then return Ledger.DayStart(now), now + 1 end
  if which == "week" then return Ledger.DayStart(now) - 6 * Ledger.DAY, now + 1 end
  return 0, now + 1
end

function Session.Summary(which)
  local from, to = Session.Range(which)
  local summary = ns.ledger:Summary(from, to)
  local seconds
  if which == "session" then
    seconds = math.max(Session.OpenSeconds(), 0)
  else
    seconds = Session.ActiveSeconds(from, to)
  end
  summary.perHour = Ledger.PerHour(summary.total, seconds)
  summary.seconds = seconds
  return summary
end

function Session.ActiveSeconds(from, to)
  local stamps = {}
  ns.ledger:Each(from, to, function(sale) stamps[#stamps + 1] = sale.t end)
  table.sort(stamps)
  local total, gap = 0, 20 * 60
  for i = 2, #stamps do
    local delta = stamps[i] - stamps[i - 1]
    if delta < gap then total = total + delta end
  end
  if #stamps > 0 then total = total + 5 * 60 end
  return total
end

ns.On("PLAYER_LOGOUT", function()
  Session.SetOpen(false)
end)
