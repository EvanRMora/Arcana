local _, ns = ...

local Customers = ns.Customers

local Log = {}
ns.Log = Log

Log.MAX = 300

local function store()
  return ns.db and ns.db.log
end

function Log.Add(dir, who, text)
  local lines = store()
  if not lines or not ns.Feature("log") then return end
  who, text = ns.Text(who), ns.Text(text)
  if not who or not text then return end
  lines[#lines + 1] = { t = ns.Now(), d = dir, n = ns.ShortName(who) or who, m = string.sub(text, 1, 255) }
  local extra = #lines - Log.MAX
  if extra > 0 then
    for _ = 1, extra do table.remove(lines, 1) end
  end
  ns.Fire("ARCANA_LOG")
end

function Log.Lines(filter)
  local out = {}
  local key = filter and filter ~= "" and string.lower(filter) or nil
  for _, line in ipairs(store() or {}) do
    if not key or string.find(string.lower(line.n or ""), key, 1, true) then out[#out + 1] = line end
  end
  return out
end

function Log.Names()
  local seen, names = {}, {}
  for _, line in ipairs(store() or {}) do
    local key = line.n and string.lower(line.n)
    if key and not seen[key] then
      seen[key] = true
      names[#names + 1] = line.n
    end
  end
  table.sort(names)
  return names
end

function Log.Clear()
  if ns.db then ns.db.log = {} end
  ns.Fire("ARCANA_LOG")
end

local function relevant(name)
  return ns.settings.open or Customers.Find(name) ~= nil
end

ns.On("CHAT_MSG_WHISPER", function(text, sender)
  sender = ns.Text(sender)
  if sender and relevant(sender) then Log.Add("in", sender, text) end
end)

ns.On("CHAT_MSG_WHISPER_INFORM", function(text, target)
  target = ns.Text(target)
  if target and relevant(target) then Log.Add("out", target, text) end
end)

ns.On("ARCANA_SEEN", function(sender, text, why)
  if why == "added" or why == "merged" or why == "claimed" then
    local c = Customers.Find(sender)
    if c and c.source == "whisper" then return end
    Log.Add("chat", sender, text)
  end
end)
