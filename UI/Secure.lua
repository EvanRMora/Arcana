local _, ns = ...

local Secure = {}
ns.Secure = Secure

local queue, order = {}, {}

function Secure.Run(name, action)
  if InCombatLockdown() then
    if not queue[name] then order[#order + 1] = name end
    queue[name] = action
    return false
  end
  queue[name] = nil
  action()
  return true
end

ns.On("PLAYER_REGEN_ENABLED", function()
  local names = order
  order = {}
  for _, name in ipairs(names) do
    local action = queue[name]
    queue[name] = nil
    if action then action() end
  end
  ns.Changed()
end)

function Secure.KeyDownMode()
  if GetCVarBool then return GetCVarBool("ActionButtonUseKeyDown") == true end
  return false
end

local registered = {}

function Secure.Register(button)
  registered[#registered + 1] = button
  button:RegisterForClicks(Secure.KeyDownMode() and "AnyDown" or "AnyUp")
end

ns.On("CVAR_UPDATE", function()
  Secure.Run("clicks", function()
    for _, button in ipairs(registered) do
      button:RegisterForClicks(Secure.KeyDownMode() and "AnyDown" or "AnyUp")
    end
  end)
end)

function Secure.SetSpell(button, spellId)
  Secure.Run("spell:" .. tostring(button), function()
    if spellId then
      button:SetAttribute("type", "spell")
      button:SetAttribute("spell", spellId)
    else
      button:SetAttribute("type", nil)
      button:SetAttribute("spell", nil)
    end
  end)
end
