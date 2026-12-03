local _, ns = ...

local Money = {}
ns.Money = Money

function Money.Split(copper)
  copper = math.floor(tonumber(copper) or 0)
  local gold = math.floor(copper / 10000)
  local silver = math.floor((copper % 10000) / 100)
  return gold, silver, copper % 100
end

function Money.Plain(copper)
  local gold, silver, cop = Money.Split(copper)
  local parts = {}
  if gold > 0 then parts[#parts + 1] = gold .. "g" end
  if silver > 0 then parts[#parts + 1] = silver .. "s" end
  if cop > 0 or #parts == 0 then parts[#parts + 1] = cop .. "c" end
  return table.concat(parts, " ")
end

function Money.Short(copper)
  local gold, silver = Money.Split(copper)
  if gold > 0 and silver > 0 then return gold .. "g " .. silver .. "s" end
  if gold > 0 then return gold .. "g" end
  if silver > 0 then return silver .. "s" end
  return Money.Plain(copper)
end

function Money.Parse(text)
  if type(text) ~= "string" then return nil end
  text = string.lower(text)
  local total, matched = 0, false
  for amount, unit in string.gmatch(text, "(%d+%.?%d*)%s*([gsc])") do
    local value = tonumber(amount)
    if value then
      matched = true
      if unit == "g" then
        total = total + value * 10000
      elseif unit == "s" then
        total = total + value * 100
      else
        total = total + value
      end
    end
  end
  if matched then return math.floor(total + 0.5) end
  local bare = tonumber(string.match(text, "^%s*(%d+%.?%d*)%s*$"))
  if bare then return math.floor(bare * 100 + 0.5) end
  return nil
end
