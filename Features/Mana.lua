local _, ns = ...

local L = ns.L
local Data = ns.Data

local Mana = {}
ns.Mana = Mana

Mana.EVOCATION = 12051
Mana.MISSING_REPEAT = 300

local state = { evo = nil, gem = nil, missingAt = nil }

local function toast(text)
  if ns.Toolkit and ns.Toolkit.Toast then ns.Toolkit.Toast(text, 5) end
  ns.Fire("ARCANA_MANA", text)
end

local function gemInBags()
  for i = #Data.CONJURE.gem, 1, -1 do
    local entry = Data.CONJURE.gem[i]
    if ns.ItemCount(entry.item) > 0 then return entry end
  end
  return nil
end

local function gemKnown()
  for _, entry in ipairs(Data.CONJURE.gem) do
    if ns.SpellKnown(entry.spell) then return true end
  end
  return false
end

function Mana.Check()
  if not ns.Feature("mana") or not ns.settings.open or ns.InCombat() then
    state.evo, state.gem = nil, nil
    return
  end
  if ns.SpellKnown(Mana.EVOCATION) then
    local ready = ns.Ready(ns.SpellCooldown(Mana.EVOCATION))
    if ready and state.evo == false then toast(L["Evocation is ready."]) end
    state.evo = ready
  end
  local gem = gemInBags()
  if gem then
    state.missingAt = nil
    local ready = ns.Ready(ns.ItemCooldown(gem.item))
    if ready and state.gem == false then toast(L["Mana gem is ready."]) end
    state.gem = ready
  elseif gemKnown() then
    state.gem = nil
    local t = ns.Clock()
    if not state.missingAt or t - state.missingAt >= Mana.MISSING_REPEAT then
      state.missingAt = t
      toast(L["No mana gem in your bags. Conjure one."])
    end
  end
end

function Mana.Reset()
  state = { evo = nil, gem = nil, missingAt = nil }
end

ns.On("ARCANA_LOADED", function() C_Timer.NewTicker(5, Mana.Check) end)
ns.On("SPELL_UPDATE_COOLDOWN", function() C_Timer.After(0.2, Mana.Check) end)
