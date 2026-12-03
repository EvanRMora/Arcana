local _, ns = ...

local Data = ns.Data

local Parser = {}
ns.Parser = Parser

Parser.DEFAULTS = {
  portal = { "port", "ports", "portal", "portals", "porting", "teleport", "tele", "tp", "prt", "portl", "protal",
    "potal", "portla", "poratl", "porrt", "prot" },
  water = { "water", "waters", "watter", "wtaer", "watr", "wter", "wtr", "drink", "drinks", "h2o", "wat3r" },
  food = { "food", "foods", "bread", "breads", "muffin", "muffins", "cinnamon", "sourdough", "pumpernickel", "rye",
    "foood", "fod" },
  buy = { "wtb", "lf", "need", "needs", "needing", "looking", "buying", "buy", "want", "wanting", "lfport", "wtbport" },
  ask = { "any", "anyone", "any1", "anybody", "someone", "somebody", "some1", "who", "can", "could", "pls", "plz",
    "please", "pl0x", "tip", "tipping", "pay", "paying", "will", "much", "price", "cost" },
  sell = { "wts", "selling", "sell", "sells", "offering", "wts:" },
  promo = { "taxi", "service", "services", "cheap", "free", "available", "avail", "open", "pst", "whisper", "w", "pm",
    "standing", "accepting", "tips", "all", "cities", "customers", "clients", "buyers", "every", "offer" },
  ignore = {},
}

local SELLER_QUESTION = { any = true, anyone = true, any1 = true, anybody = true, someone = true, somebody = true,
  who = true, is = true, u = true, you = true, ur = true, ya = true, some1 = true, still = true }
local SELLER_TARGET = { work = true, customers = true, customer = true, clients = true, buyers = true, business = true }
local OFFER_LEAD = { anyone = true, any1 = true, anybody = true, who = true, ppl = true, people = true,
  u = true, you = true, ya = true }
local CHATTER = { bugged = true, bug = true, bugs = true, broken = true, know = true, knows = true, learn = true,
  learned = true, trainer = true, trainers = true, quest = true, how = true, where = true, why = true, when = true,
  work = true, works = true, working = true, lag = true, lagging = true, stuck = true, nerf = true, nerfed = true,
  died = true, wipe = true, clicked = true, cast = true, casting = true, rank = true, ranks = true,
  macro = true, addon = true, keybind = true, cd = true, cooldown = true }
local PORTAL_BEFORE_BLOCK = { dark = true, demon = true, demonic = true, fel = true, ritual = true }
local PORTAL_AFTER_BLOCK = { room = true, trainer = true, trainers = true, spell = true, spells = true,
  quest = true, stone = true, bug = true, bugged = true, broke = true, broken = true, closed = true, collapsed = true }
local NOT_WATER = { breathing = true, breath = true, walking = true, walk = true, elemental = true,
  elementals = true, ele = true, elixir = true, potion = true, pot = true, totem = true, shield = true, flask = true,
  essence = true, globe = true, holy = true, fishing = true, underwater = true, deep = true, bottled = true,
  sample = true, samples = true, swim = true, refreshing = true, pouch = true, juice = true, dew = true }
local NOT_FOOD = { pet = true, buff = true, buffs = true, cooking = true, cook = true, recipe = true, recipes = true,
  feast = true, fish = true, stat = true, stats = true, raw = true, cooked = true, meat = true, wolf = true,
  spider = true, boar = true, chicken = true }
local LFG_HARD = { lfm = true, lfg = true, lf1m = true, lf2m = true, lf3m = true, lf4m = true, lf5m = true,
  lfr = true, lfw = true }
local LFG_SOFT = { tank = true, healer = true, healers = true, heals = true, heal = true, dps = true, group = true,
  grp = true, raid = true, run = true, runs = true, dungeon = true, sm = true, strat = true, strath = true,
  scholo = true, scholomance = true, ubrs = true, lbrs = true, brd = true, zf = true, mara = true, dm = true,
  rfc = true, wc = true, sfk = true, bfd = true, stocks = true, gnomer = true, rfk = true, rfd = true, ulda = true,
  st = true, ony = true, mc = true, bwl = true, zg = true, aq = true, aq20 = true, aq40 = true, cath = true,
  lib = true, gy = true, arm = true, arms = true, deadmines = true, vc = true, quests = true, questing = true,
  farm = true, farming = true, boost = true, boosting = true, arena = true, bg = true, wsg = true, ab = true,
  av = true, duo = true, pvp = true, guild = true, dalaranrun = true }
local MAGE = { mage = true, mages = true, magi = true, magus = true, maeg = true, mag = true }
local INVITE = { inv = true, invite = true, invites = true, ["inv?"] = true, invplz = true, invpls = true }
local THANKS = { ty = true, thx = true, thanks = true, thank = true, tyvm = true, tyty = true }
local FROM = { from = true, frm = true, in_ = true, at = true, leaving = true }
local LEAD = { to = true, ["2"] = true, port = true, ports = true, portal = true, portals = true, tp = true,
  tele = true, teleport = true, porting = true, for_ = true, into = true }
local TAIL = { pls = true, plz = true, please = true, asap = true, now = true }
local LEVEL_WORD = { lvl = true, lv = true, level = true, l = true, lvel = true }
local TOP = { top = true, best = true, highest = true, max = true, maxed = true }
local STACK_WORD = { stack = true, stacks = true, stax = true, stck = true, stk = true }
local RANK_LEVEL = { [1] = true, [5] = true, [15] = true, [25] = true, [35] = true, [45] = true, [55] = true,
  [60] = true }
local JOINED = {
  { " thunder bluff ", " thunderbluff " },
  { " under city ", " undercity " },
  { " storm wind ", " stormwind " },
  { " iron forge ", " ironforge " },
  { " dal aran ", " dalaran " },
  { " four winds ", " fourwinds " },
  { " sweet roll ", " sweetroll " },
  { " sweet rolls ", " sweetroll " },
  { " cinnamon roll ", " cinnamon " },
  { " how much ", " much " },
  { " how many ", " much " },
}
local NO_GUESS = { under = true, storm = true, thunder = true, water = true, order = true, story = true,
  bread = true, forget = true, forgot = true, forger = true, dragon = true, garden = true, organ = true,
  morning = true, warrior = true, darling = true, darnit = true, orange = true, origin = true }

local function set(list, into)
  into = into or {}
  for _, word in ipairs(list or {}) do
    if type(word) == "string" and word ~= "" then into[string.lower(word)] = true end
  end
  return into
end

local function distance(a, b)
  local previous = {}
  for j = 0, #b do previous[j] = j end
  for i = 1, #a do
    local current = { [0] = i }
    local letter = string.byte(a, i)
    for j = 1, #b do
      local cost = letter == string.byte(b, j) and 0 or 1
      current[j] = math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
    end
    previous = current
  end
  return previous[#b]
end

local function normalize(message)
  local text = string.lower(message)
  text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
  text = string.gsub(text, "|r", "")
  text = string.gsub(text, "|h.-|h%[(.-)%]|h", " [%1] ")
  text = string.gsub(text, "%[(.-)%]", function(name)
    if string.find(name, "^conjured ") then return " " .. name .. " " end
    return " itemlink "
  end)
  text = string.gsub(text, "'", "")
  text = string.gsub(text, "(%w)%s+%-+%s+(%a)", "%1 to %2")
  text = string.gsub(text, "[%-=]*>+", " to ")
  text = string.gsub(text, "\226\128[\147\148]", " to ")
  text = string.gsub(text, "(%a)/(%a)", "%1 %2")
  text = string.gsub(text, "(%d+)%s*x%s", " x%1 ")
  text = " " .. string.gsub(text, "[^%w]+", " ") .. " "
  for _, pair in ipairs(JOINED) do text = string.gsub(text, pair[1], pair[2]) end
  local words = {}
  for word in string.gmatch(text, "%S+") do words[#words + 1] = word end
  return words, text
end

local function buildAliases()
  local alias, weak, full = {}, {}, {}
  for _, city in ipairs(Data.CITIES) do
    for _, word in ipairs(city.words) do alias[word] = city.key end
    for _, word in ipairs(city.weak or {}) do weak[word] = city.key end
    full[#full + 1] = { word = city.words[1], key = city.key }
  end
  return alias, weak, full
end

local ALIAS, WEAK, FULL = buildAliases()

local GLUE_HEAD = { "wtb", "lf", "port", "portal", "tp" }
local UNSERVED = { theramore = true, stonard = true, shatt = true, shattrath = true, silvermoon = true,
  smc = true, exodar = true, exo = true, booty = true, bb = true, moonglade = true, fourwinds = true,
  gadgetzan = true, ratchet = true, menethil = true, auberdine = true, kara = true, karazhan = true,
  dm = true, everlook = true }
local HARD_CHATTER = { train = true, training = true, trainer = true, learn = true, irl = true, think = true }
local ROLE = { tank = true, healer = true, healers = true, heals = true, heal = true, dps = true }
local STATE_VERB = { is = true, was = true, are = true, were = true }
local OFFER = { " i can port", " can port to ", " i can do ", " i can make ", " doing port", " porting to ",
  " porting for ",
  " for tips", " tips welcome", " tips only", " for hire", " mage here", " have water", " let me know" }
local ASKER = { any = true, anyone = true, any1 = true, anybody = true, someone = true, somebody = true, who = true }

local function unglue(words)
  local out = {}
  for _, word in ipairs(words) do
    local split
    for _, head in ipairs(GLUE_HEAD) do
      local rest = #word > #head and string.sub(word, 1, #head) == head and string.sub(word, #head + 1)
      if rest then
        local tail = string.match(rest, "^2(%a+)$") or rest
        if ALIAS[tail] or WEAK[tail] or tail == "port" or tail == "portal" then
          split = { head, tail }
          if string.sub(rest, 1, 1) == "2" then split = { head, "to", tail } end
          if tail == "port" or tail == "portal" then split = { head, tail } end
          break
        end
        local inner = string.match(tail, "^port(%a+)$")
        if inner and (ALIAS[inner] or WEAK[inner]) then
          split = { head, "port", inner }
          break
        end
      end
    end
    if split then
      for _, part in ipairs(split) do out[#out + 1] = part end
    else
      out[#out + 1] = word
    end
  end
  return out
end

local function offered(text, words, message)
  for _, phrase in ipairs(OFFER) do
    local at = string.find(text, phrase, 1, true)
    if at then
      local before = string.sub(text, 1, at)
      local asked = false
      for word in string.gmatch(before, "%S+") do
        if ASKER[word] then asked = true end
      end
      if not asked then return true end
    end
  end
  if words[1] == "need" or words[1] == "want" then
    local q = string.find(message, "?", 1, true)
    if q then
      for _, word in ipairs(words) do
        if word == "w" or word == "whisper" or word == "pm" then return true end
      end
    end
  end
  return false
end

local function guessCity(word)
  local length = #word
  if length < 5 or NO_GUESS[word] then return nil end
  local found
  for _, entry in ipairs(FULL) do
    local target = entry.word
    local allowed = #target >= 10 and 2 or 1
    local prefix = length >= 5 and length < #target and string.sub(target, 1, length) == word
    if prefix or (math.abs(length - #target) <= allowed and distance(word, target) <= allowed) then
      if found and found ~= entry.key then return nil end
      found = entry.key
    end
  end
  return found
end

local function lookup(word)
  if word == "in" then return "in_" end
  if word == "for" then return "for_" end
  return word
end

local Instance = {}
Instance.__index = Instance

function Parser.New(extra)
  extra = extra or {}
  local self = setmetatable({}, Instance)
  self.portal = set(extra.portal, set(Parser.DEFAULTS.portal))
  self.water = set(extra.water, set(Parser.DEFAULTS.water))
  self.food = set(extra.food, set(Parser.DEFAULTS.food))
  self.buy = set(extra.buy, set(Parser.DEFAULTS.buy))
  self.ask = set(Parser.DEFAULTS.ask)
  self.sell = set(extra.sell, set(Parser.DEFAULTS.sell))
  self.promo = set(Parser.DEFAULTS.promo)
  self.ignore = {}
  for _, phrase in ipairs(extra.ignore or {}) do
    if type(phrase) == "string" and phrase ~= "" then self.ignore[#self.ignore + 1] = string.lower(phrase) end
  end
  return self
end

function Instance:CityAt(words, i, serviceSeen)
  local word = words[i]
  local key = ALIAS[word]
  if key then return key end
  key = WEAK[word]
  if key then
    local before, after = words[i - 1], words[i + 1]
    if before and LEAD[lookup(before)] then return key end
    if before and FROM[lookup(before)] then return key end
    if after == nil or TAIL[after] or after == "to" then return key end
    if i == 1 and after and (self.portal[after] or ALIAS[after]) then return key end
    return nil
  end
  if serviceSeen then return guessCity(word) end
  return nil
end

function Instance:PortalWordAt(words, i)
  if not self.portal[words[i]] then return false end
  local before, after = words[i - 1], words[i + 1]
  if before and PORTAL_BEFORE_BLOCK[before] then return false end
  if after and PORTAL_AFTER_BLOCK[after] then return false end
  return true
end

local function numberToken(word)
  return tonumber(word)
end

function Instance:Supplies(words, result)
  local waterBlocked, foodBlocked = false, false
  for _, word in ipairs(words) do
    if NOT_WATER[word] then waterBlocked = true end
    if NOT_FOOD[word] then foodBlocked = true end
  end
  for i, word in ipairs(words) do
    local kind
    if self.water[word] then kind = "water" end
    if self.food[word] or word == "sweetroll" then kind = "food" end
    for _, entry in ipairs(Data.CONJURE.water) do
      if word == entry.word and entry.level >= 15 then
        result.waterLevel = result.waterLevel or entry.level
      end
    end
    for _, entry in ipairs(Data.CONJURE.food) do
      if word == entry.word or (word == "sweetroll" and entry.word == "sweet") then
        result.foodLevel = result.foodLevel or entry.level
      end
    end
    if kind == "water" and not waterBlocked then result.water = true end
    if kind == "food" and not foodBlocked then result.food = true end
    if kind and ((kind == "water" and not waterBlocked) or (kind == "food" and not foodBlocked)) then
      local before, before2 = words[i - 1], words[i - 2]
      local n = before and numberToken(before)
      if before and STACK_WORD[before] then n = before2 and numberToken(before2) or 1 end
      if n then
        if before and STACK_WORD[before] then
          result.stacks = math.min(n, Data.TRADE_SLOTS)
        elseif RANK_LEVEL[n] then
          result.level = result.level or math.min(n, 55)
        elseif n <= Data.TRADE_SLOTS then
          result.stacks = n
        else
          result.stacks = math.min(Data.TRADE_SLOTS, math.ceil(n / Data.STACK))
        end
      end
    end
    local lv = string.match(word, "^lv?l?(%d+)$") or string.match(word, "^(%d+)lv?l?$")
    if lv then result.level = result.level or tonumber(lv) end
    local nextNumber = numberToken(words[i + 1] or "")
    if LEVEL_WORD[word] and nextNumber then result.level = result.level or nextNumber end
    if TOP[word] then result.level = result.level or Data.MAX_LEVEL end
    local count = string.match(word, "^x(%d+)$") or string.match(word, "^(%d+)x$")
      or string.match(word, "^(%d+)stacks?$")
    if count then result.stacks = math.min(tonumber(count), Data.TRADE_SLOTS) end
    if STACK_WORD[word] and not result.stacks then
      local n = numberToken(words[i - 1] or "")
      result.stacks = n and math.min(n, Data.TRADE_SLOTS) or 1
    end
  end
  if result.level and result.level > Data.MAX_LEVEL then result.level = nil end
  if result.water then result.level = result.level or result.waterLevel end
  result.waterLevel = nil
end

function Instance:Classify(message, context)
  context = context or {}
  if type(message) ~= "string" or message == "" then return nil, "empty" end
  local lowered = string.lower(message)
  for _, phrase in ipairs(self.ignore) do
    if string.find(lowered, phrase, 1, true) then return nil, "ignored" end
  end
  local words, text = normalize(message)
  words = unglue(words)
  if #words == 0 then return nil, "empty" end
  if not context.whisper and offered(text, words, message) then return nil, "seller" end
  local whisper = context.whisper == true
  local question = string.find(message, "?", 1, true) ~= nil

  local firstBuy, firstSell, strongBuy, asks, promo = nil, nil, false, question, 0
  local lfgHard, lfgSoft, chatter, mage, invite, thanks = false, false, false, false, false, false
  for i, word in ipairs(words) do
    if self.buy[word] then
      local before, after = words[i - 1], words[i + 1]
      if word == "lf" and after and SELLER_TARGET[after] then
        firstSell = firstSell or i
      elseif (word == "need" or word == "want" or word == "needs" or word == "wants") and before
        and OFFER_LEAD[before] then
        firstSell = firstSell or i
      else
        strongBuy = true
        firstBuy = firstBuy or i
      end
    end
    if self.ask[word] then asks = true end
    if self.sell[word] then
      local before = words[i - 1]
      local asked = before and SELLER_QUESTION[before]
      for k = math.max(1, i - 4), i - 1 do
        if SELLER_QUESTION[words[k]] then asked = true end
      end
      if asked then
        asks = true
        firstBuy = firstBuy or i
      else
        firstSell = firstSell or i
      end
    end
    if self.promo[word] then promo = promo + 1 end
    if LFG_HARD[word] or string.match(word, "^lf%dm$") then lfgHard = true end
    if LFG_SOFT[word] then lfgSoft = true end
    if CHATTER[word] then chatter = true end
    if MAGE[word] then mage = true end
    if INVITE[word] then invite = true end
    if THANKS[word] then thanks = true end
  end

  if firstSell and (not firstBuy or firstSell < firstBuy) then return nil, "seller" end
  if firstSell then
    for k = firstSell + 1, #words do
      if self.portal[words[k]] or self.water[words[k]] or self.food[words[k]] then return nil, "seller" end
    end
  end
  if lfgHard then return nil, "lfg" end
  local whisperCtx = context.whisper == true
  local role, served, unserved, hard = false, false, false, false
  for i, word in ipairs(words) do
    if ROLE[word] then role = true end
    if HARD_CHATTER[word] then hard = true end
    if UNSERVED[word] then unserved = true end
    if ALIAS[word] then served = true end
    if i == 1 and (self.water[word] or self.portal[word]) and STATE_VERB[words[2] or ""] then hard = true end
  end
  if hard and not whisperCtx then return nil, "chatter" end
  if unserved and not served then return nil, "unserved" end
  if role and not whisperCtx then return nil, "lfg" end

  local result = { portal = false, water = false, food = false }
  local serviceSeen = false
  for i = 1, #words do
    if self:PortalWordAt(words, i) then
      result.portal = true
      serviceSeen = true
    end
  end
  self:Supplies(words, result)
  if result.water or result.food then serviceSeen = true end

  local cities = {}
  for i = 1, #words do
    local key = self:CityAt(words, i, serviceSeen or whisper)
    if key and (#cities == 0 or cities[#cities].key ~= key or cities[#cities].index ~= i - 1) then
      cities[#cities + 1] = { key = key, index = i }
    end
  end
  for _, city in ipairs(cities) do
    local before = words[city.index - 1]
    if before and FROM[lookup(before)] then city.origin = true end
  end
  if #cities >= 2 then
    for n = 1, #cities - 1 do
      local a, b = cities[n], cities[n + 1]
      local between = true
      for k = a.index + 1, b.index - 1 do
        local w = words[k]
        if w ~= "to" and w ~= "2" then between = false end
      end
      if between and b.index > a.index + 1 and not a.origin then
        a.origin = true
        result.arrow = true
      end
    end
  end
  for _, city in ipairs(cities) do
    if city.origin then
      result.from = result.from or city.key
    elseif not result.dest then
      result.dest = city.key
    end
  end

  if result.arrow and result.dest then
    result.portal = true
    serviceSeen = true
  end

  if not serviceSeen and whisper and result.dest and #words <= 6 then
    result.portal = true
    serviceSeen = true
  end

  if not serviceSeen then
    if mage and result.dest and (strongBuy or asks or whisper) and not lfgSoft then
      result.portal = true
    elseif mage and (strongBuy or asks or whisper) and not lfgSoft and #words <= 8 then
      result.mage = true
    elseif whisper and invite and not thanks then
      result.mage = true
    elseif result.dest and asks and #words <= 4 then
      result.portal = true
    else
      return nil, "no-service"
    end
  end

  if chatter and not strongBuy and not (whisper and (invite or result.dest)) then return nil, "chatter" end
  if thanks and not strongBuy and not asks and not invite then return nil, "thanks" end

  local intent = strongBuy or asks or whisper or result.arrow or invite
  if not intent and #words <= 4 and (result.dest or result.water or result.food) then intent = true end
  if not intent then
    if promo > 0 then return nil, "seller" end
    return nil, "no-intent"
  end
  if promo >= 2 and not strongBuy and not whisper then return nil, "seller" end
  if result.mage and lfgSoft then return nil, "lfg" end

  if not result.portal and not whisper and #words > 12 then return nil, "too-long" end
  if result.portal then
    result.kind = "portal"
  elseif result.water then
    result.kind = "water"
  elseif result.food then
    result.kind = "food"
  else
    result.kind = "mage"
  end
  if result.foodLevel and not result.water then result.level = result.level or result.foodLevel end
  result.foodLevel = nil
  if result.dest and result.from == result.dest then result.from = nil end
  return result
end

local default
function Parser.Classify(message, context)
  default = default or Parser.New()
  return default:Classify(message, context)
end
