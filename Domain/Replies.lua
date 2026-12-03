local _, ns = ...

local Replies = {}
ns.Replies = Replies

local PRICE_WORDS = { price = true, prices = true, pricing = true, cost = true, costs = true, charge = true,
  charging = true, rate = true, rates = true, hm = true, fee = true }
local PHRASES = { " how much ", " hw much ", " how mutch ", " what u charge ", " what do you charge " }
local NOT_PRICE = { thanks = true, thank = true, ty = true, thx = true, wts = true, selling = true }

local function words(text)
  local list = {}
  for word in string.gmatch(string.lower(text), "[%w]+") do list[#list + 1] = word end
  return list, " " .. table.concat(list, " ") .. " "
end

function Replies.AsksPrice(text)
  if type(text) ~= "string" or text == "" or #text > 120 then return false end
  local list, joined = words(text)
  if #list == 0 or #list > 12 then return false end
  for _, word in ipairs(list) do
    if NOT_PRICE[word] then return false end
  end
  for _, phrase in ipairs(PHRASES) do
    if string.find(joined, phrase, 1, true) then return true end
  end
  for _, word in ipairs(list) do
    if PRICE_WORDS[word] then return true end
  end
  return false
end

function Replies.Waiting(list, customer)
  local ahead = 0
  for _, c in ipairs(list) do
    if c ~= customer and c.status ~= "done" and c.seen and customer.seen and c.seen <= customer.seen then
      ahead = ahead + 1
    end
  end
  return ahead + 1
end

function Replies.WaitMinutes(position, perCustomer)
  local seconds = math.max(0, position - 1) * (perCustomer or 60)
  return math.max(1, math.ceil(seconds / 60))
end
