local _, ns = ...

local L = ns.L
local Data = ns.Data

local Spells = {}
ns.Spells = Spells

local known = { teleports = {}, portals = {}, conjure = {}, buffs = {} }
local bySpell = {}

local function resolve(id, fallbackName)
  if ns.SpellKnown(id) then
    local name, icon = ns.SpellInfo(id)
    return { id = id, name = name or fallbackName, icon = icon }
  end
  if fallbackName then
    local name, icon, realId = ns.SpellInfo(fallbackName)
    if name and realId and ns.SpellKnown(realId) then return { id = realId, name = name, icon = icon } end
  end
  return nil
end

local function highest(ranks, baseName)
  for i = #ranks, 1, -1 do
    local entry = ranks[i]
    local id = type(entry) == "table" and entry.spell or entry
    if ns.SpellKnown(id) then
      local name, icon = ns.SpellInfo(id)
      local spell = { id = id, name = name or baseName, icon = icon, rank = i }
      if type(entry) == "table" then spell.entry = entry end
      return spell
    end
  end
  if baseName then
    local name, icon, id = ns.SpellInfo(baseName)
    if name and id then return { id = id, name = name, icon = icon } end
  end
  return nil
end

function Spells.Refresh()
  known = { teleports = {}, portals = {}, conjure = {}, buffs = {} }
  bySpell = {}
  for _, city in ipairs(Data.CITIES) do
    local tele = resolve(city.teleport, "Teleport: " .. city.name)
    if tele then
      tele.city = city
      known.teleports[#known.teleports + 1] = tele
      bySpell[tele.id] = { city = city.key, portal = false }
    end
    if city.portal then
      local portal = resolve(city.portal, "Portal: " .. city.name)
      if portal then
        portal.city = city
        known.portals[#known.portals + 1] = portal
        bySpell[portal.id] = { city = city.key, portal = true }
      end
    end
  end
  known.conjure.water = highest(Data.CONJURE.water)
  known.conjure.food = highest(Data.CONJURE.food)
  known.conjure.gem = highest(Data.CONJURE.gem)
  known.buffs.intellect = highest(Data.BUFFS.intellect)
  known.buffs.brilliance = highest(Data.BUFFS.brilliance)
  known.buffs.slowfall = highest(Data.BUFFS.slowfall)
  known.buffs.decurse = highest(Data.BUFFS.decurse)
  ns.Fire("ARCANA_SPELLS")
  ns.Changed()
end

function Spells.Portals()
  return known.portals
end

function Spells.Teleports()
  return known.teleports
end

function Spells.PortalFor(dest)
  for _, spell in ipairs(known.portals) do
    if spell.city.key == dest then return spell end
  end
  return nil
end

function Spells.Conjure(kind)
  return known.conjure[kind]
end

function Spells.ConjureRank(kind, level)
  local ranks = Data.CONJURE[kind]
  if not ranks then return nil end
  local best
  for _, entry in ipairs(ranks) do
    if ns.SpellKnown(entry.spell) and (not level or entry.level <= level) then best = entry end
  end
  return best
end

function Spells.Buff(kind)
  return known.buffs[kind]
end

function Spells.CityOfSpell(id)
  return bySpell[id]
end

function Spells.Destinations()
  local list = {}
  for _, spell in ipairs(known.portals) do list[#list + 1] = spell.city.name end
  return list
end

function Spells.HasPortals()
  return #known.portals > 0
end

function Spells.Here()
  local zone = string.lower(ns.Zone())
  for _, city in ipairs(Data.CITIES) do
    if zone ~= "" and string.find(zone, string.lower(city.name), 1, true) then return city.key end
  end
  return nil
end

function Spells.CanPort()
  if ns.ItemCount(Data.RUNE_PORTALS) > 0 then return true end
  local first = known.portals[1]
  return first ~= nil and ns.SpellUsable(first.id)
end

function Spells.Label(kind)
  return L[kind] or kind
end

ns.On("ARCANA_READY", Spells.Refresh)
ns.On("SPELLS_CHANGED", Spells.Refresh)
ns.On("PLAYER_LEVEL_UP", Spells.Refresh)
