local _, ns = ...

local Data = {}
ns.Data = Data

Data.STACK = 20
Data.TRADE_SLOTS = 6
Data.MAX_LEVEL = 60

Data.RUNE_TELEPORT = 17031
Data.RUNE_PORTALS = 17032
Data.ARCANE_POWDER = 17020
Data.LIGHT_FEATHER = 17056

Data.REAGENTS = {
  { item = 17031, key = "runeTeleport", name = "Rune of Teleportation", target = 10 },
  { item = 17032, key = "runePortals", name = "Rune of Portals", target = 10 },
  { item = 17020, key = "arcanePowder", name = "Arcane Powder", target = 20 },
  { item = 17056, key = "lightFeather", name = "Light Feather", target = 10 },
}

Data.CITIES = {
  {
    key = "stormwind", name = "Stormwind", short = "SW", faction = "Alliance",
    teleport = 3561, portal = 10059,
    words = { "stormwind", "stormwin", "stromwind", "stormwhind", "stormw", "storm", "sw", "stw" },
  },
  {
    key = "ironforge", name = "Ironforge", short = "IF", faction = "Alliance",
    teleport = 3562, portal = 11416,
    words = { "ironforge", "ironforg", "ironfoge", "ironfroge", "iron", "forge", "ifo" },
    weak = { "if" },
  },
  {
    key = "darnassus", name = "Darnassus", short = "Darn", faction = "Alliance",
    teleport = 3565, portal = 11419,
    words = { "darnassus", "darnasus", "darnassis", "darnasis", "darnas", "darna", "darn", "dar", "teldrassil",
      "teldrasil" },
  },
  {
    key = "orgrimmar", name = "Orgrimmar", short = "Org", faction = "Horde",
    teleport = 3567, portal = 11417,
    words = { "orgrimmar", "orgrimar", "ogrimmar", "ogrimar", "orgrimm", "orgrim", "orgri", "ogri", "ogrim", "orgr",
      "org", "ogg", "og", "orgi" },
  },
  {
    key = "undercity", name = "Undercity", short = "UC", faction = "Horde",
    teleport = 3563, portal = 11418,
    words = { "undercity", "undercit", "undercty", "undrcity", "under", "uc" },
  },
  {
    key = "thunderbluff", name = "Thunder Bluff", short = "TB", faction = "Horde",
    teleport = 3566, portal = 11420,
    words = { "thunderbluff", "thunderbuff", "thunderblufff", "thunder", "bluff", "tb" },
  },
  {
    key = "dalaran", name = "Dalaran", short = "Dal", faction = "Both",
    teleport = 1297659,
    words = { "dalaran", "dalaren", "dalarn", "dala", "dal", "dall", "dalla" },
  },
}

Data.CITY = {}
for _, city in ipairs(Data.CITIES) do Data.CITY[city.key] = city end

Data.CONJURE = {
  water = {
    { spell = 5504, item = 5350, level = 1, name = "Conjured Water", word = "conjured" },
    { spell = 5505, item = 2288, level = 5, name = "Conjured Fresh Water", word = "fresh" },
    { spell = 5506, item = 2136, level = 15, name = "Conjured Purified Water", word = "purified" },
    { spell = 6127, item = 3772, level = 25, name = "Conjured Spring Water", word = "spring" },
    { spell = 10138, item = 8077, level = 35, name = "Conjured Mineral Water", word = "mineral" },
    { spell = 10139, item = 8078, level = 45, name = "Conjured Sparkling Water", word = "sparkling" },
    { spell = 10140, item = 8079, level = 55, name = "Conjured Crystal Water", word = "crystal" },
  },
  food = {
    { spell = 587, item = 5349, level = 1, name = "Conjured Muffin", word = "muffin" },
    { spell = 597, item = 1113, level = 5, name = "Conjured Bread", word = "bread" },
    { spell = 990, item = 1114, level = 15, name = "Conjured Rye", word = "rye" },
    { spell = 6129, item = 1487, level = 25, name = "Conjured Pumpernickel", word = "pumpernickel" },
    { spell = 10144, item = 8075, level = 35, name = "Conjured Sourdough", word = "sourdough" },
    { spell = 10145, item = 8076, level = 45, name = "Conjured Sweet Roll", word = "sweet" },
    { spell = 28612, item = 22895, level = 55, name = "Conjured Cinnamon Roll", word = "cinnamon" },
  },
  gem = {
    { spell = 759, item = 5514, level = 28, name = "Mana Agate" },
    { spell = 3552, item = 5513, level = 38, name = "Mana Jade" },
    { spell = 10053, item = 8007, level = 48, name = "Mana Citrine" },
    { spell = 10054, item = 8008, level = 58, name = "Mana Ruby" },
  },
}

Data.BUFFS = {
  intellect = { 1459, 1460, 1461, 10156, 10157 },
  brilliance = { 23028 },
  slowfall = { 130 },
  decurse = { 475 },
}

Data.SPELL_NAMES = {
  water = "Conjure Water",
  food = "Conjure Food",
  intellect = "Arcane Intellect",
  brilliance = "Arcane Brilliance",
  slowfall = "Slow Fall",
  decurse = "Remove Lesser Curse",
}

Data.RACE_FACTION = {
  Human = "Alliance", Dwarf = "Alliance", NightElf = "Alliance", Gnome = "Alliance",
  Orc = "Horde", Scourge = "Horde", Undead = "Horde", Tauren = "Horde", Troll = "Horde",
}

local byItem = {}
for kind, ranks in pairs(Data.CONJURE) do
  for rank, entry in ipairs(ranks) do
    entry.kind, entry.rank = kind, rank
    byItem[entry.item] = entry
  end
end

function Data.ConjuredByItem(item)
  return item and byItem[item] or nil
end

function Data.BestRankFor(kind, level, has)
  local ranks = Data.CONJURE[kind]
  if not ranks then return nil end
  level = level or Data.MAX_LEVEL
  for i = #ranks, 1, -1 do
    local entry = ranks[i]
    if entry.level <= level and (not has or has(entry)) then return entry end
  end
  return nil
end

function Data.CitiesFor(faction)
  local list = {}
  for _, city in ipairs(Data.CITIES) do
    if city.faction == faction or city.faction == "Both" then list[#list + 1] = city end
  end
  return list
end
