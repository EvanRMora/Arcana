local root = arg and arg[1] or "."

local function noop() end
local handlers = {}
local timers = {}
local frames = {}
local combat = false
local now = 1000
local money = 500000

local function makeObject(kind)
  local obj = { __kind = kind, __scripts = {}, __attrs = {}, __shown = true, __points = 0, __text = "" }
  local proxy
  local mt = {}
  mt.__index = function(_, key)
    local special = {
      SetScript = function(_, name, fn) obj.__scripts[name] = fn end,
      HookScript = function(_, name, fn)
        local old = obj.__scripts[name]
        obj.__scripts[name] = function(...) if old then old(...) end fn(...) end
      end,
      GetScript = function(_, name) return obj.__scripts[name] end,
      RegisterEvent = function(_, event) handlers[event] = handlers[event] or {} table.insert(handlers[event], proxy) end,
      SetAttribute = function(_, k, v)
        if combat and obj.__secure then error("SetAttribute on secure frame in combat") end
        obj.__attrs[k] = v
      end,
      GetAttribute = function(_, k) return obj.__attrs[k] end,
      Show = function()
        if combat and obj.__secureTree then error("Show of a frame holding secure buttons in combat") end
        obj.__shown = true
        if obj.__scripts.OnShow then obj.__scripts.OnShow(proxy) end
      end,
      Hide = function()
        if combat and obj.__secureTree then error("Hide of a frame holding secure buttons in combat") end
        obj.__shown = false
      end,
      SetShown = function(self, v) if v then self:Show() else self:Hide() end end,
      IsShown = function() return obj.__shown end,
      IsVisible = function() return obj.__shown end,
      CreateTexture = function() return makeObject("Texture") end,
      CreateFontString = function() return makeObject("FontString") end,
      SetText = function(_, t) obj.__text = t end,
      GetText = function() return obj.__text end,
      GetWidth = function() return 300 end,
      GetHeight = function() return 20 end,
      GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
      GetCenter = function() return 100, 100 end,
      GetEffectiveScale = function() return 1 end,
      IsEnabled = function() return true end,
      HasFocus = function() return false end,
      IsMouseOver = function() return false end,
      GetParent = function() return obj.__parent end,
    }
    if special[key] then return special[key] end
    return noop
  end
  proxy = setmetatable({}, mt)
  return proxy, obj
end

local function CreateFrame(kind, name, parent, template)
  local f, obj = makeObject(kind)
  obj.__parent = parent
  if template and string.find(template, "SecureActionButtonTemplate", 1, true) then
    obj.__secure = true
    local p = parent
    while p do
      local inner = getmetatable(p) and rawget(p, "__inner")
      if inner then inner.__secureTree = true end
      p = inner and inner.__parent or nil
    end
  end
  rawset(f, "__inner", obj)
  if name then _G[name] = f end
  frames[#frames + 1] = f
  return f
end

_G.CreateFrame = CreateFrame
_G.UIParent = CreateFrame("Frame", "UIParent")
_G.Minimap = CreateFrame("Frame", "Minimap")
_G.GameTooltip = CreateFrame("GameTooltip", "GameTooltip")
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) _G.__chat = (_G.__chat or 0) + 1 _G.__last = msg end }
_G.C_Timer = {
  After = function(_, fn) timers[#timers + 1] = fn end,
  NewTicker = function(_, fn) return { Cancel = noop, fn = fn } end,
}
_G.GetTime = function() return now end
_G.time = function() return 1767225600 + now end
_G.date = os.date
_G.GetLocale = function() return "enUS" end
_G.InCombatLockdown = function() return combat end
_G.geterrorhandler = function() return function(err) error(err, 0) end end
_G.UnitName = function(unit)
  if unit == "player" then return "Arcanist" end
  if unit == "party1" then return "Mira" end
  if unit == "NPC" then return "Mira" end
  return nil
end
_G.UnitFactionGroup = function() return "Horde" end
_G.UnitLevel = function() return 60 end
_G.UnitPower = function() return 1000 end
_G.UnitPowerMax = function() return 5000 end
_G.UnitIsGroupLeader = function() return true end
local inGroup = false
_G.IsInGroup = function() return inGroup end
_G.IsInRaid = function() return false end
_G.MAX_PARTY_MEMBERS = 4
_G.GetRealZoneText = function() return "Orgrimmar" end
local knownSpells = { [11417] = true, [11418] = true, [11420] = true, [3567] = true, [10140] = true, [28612] = true,
  [10157] = true, [23028] = true }
_G.C_SpellBook = { IsSpellKnown = function(id) return knownSpells[id] == true end }
_G.C_Spell = {
  GetSpellInfo = function(id) if type(id) == "number" then return { name = "Spell" .. id, iconID = 1, spellID = id } end end,
  IsSpellUsable = function() return true end,
}
local bagItems = { [8079] = 60, [17032] = 4 }
_G.C_Item = {
  GetItemCount = function(id) return bagItems[id] or 0 end,
  GetItemNameByID = function(id) return "Item" .. id end,
  GetItemIconByID = function() return 1 end,
}
_G.C_Container = {
  GetContainerNumSlots = function() return 4 end,
  GetContainerItemInfo = function(bag, slot)
    if bag == 0 and slot <= 3 then return { itemID = 8079, stackCount = 20, isLocked = false } end
    return nil
  end,
  PickupContainerItem = noop,
  SplitContainerItem = noop,
}
local sent = {}
_G.C_ChatInfo = { SendChatMessage = function(text, kind, _, target) sent[#sent + 1] = { text, kind, target } end }
local invites = {}
_G.C_PartyInfo = { InviteUnit = function(name) invites[#invites + 1] = name end, UninviteUnit = noop }
_G.GetCursorInfo = function() return nil end
_G.ClickTradeButton = noop
_G.ClearCursor = noop
_G.GetTargetTradeMoney = function() return money end
_G.GetMoney = function() return 1000000 end
_G.GetPlayerInfoByGUID = function() return "Warrior", "WARRIOR", nil, "Orc" end
_G.UnitTokenFromGUID = function() return nil end
_G.GetChannelList = function() return 1, "General - Orgrimmar", false, 2, "Trade - City", false end
_G.RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
_G.ERR_TRADE_COMPLETE = "Trade complete."
_G.ERR_DECLINE_GROUP_S = "%s declines your group invitation."
_G.ERR_ALREADY_IN_GROUP_S = "%s is already in a group."
_G.SlashCmdList = {}
_G.UISpecialFrames = {}
_G.IsShiftKeyDown = function() return false end
_G.GetCVarBool = function() return false end
_G.GetBindingKey = function() return nil end
_G.UIFrameFadeIn = noop
_G.UIFrameFadeOut = noop
_G.GetCursorPosition = function() return 0, 0 end
_G.GetMerchantNumItems = function() return 0 end

local function fire(event, ...)
  for _, f in ipairs(handlers[event] or {}) do
    local inner = rawget(f, "__inner")
    local script = inner.__scripts.OnEvent
    if script then script(f, event, ...) end
  end
end

local function flush()
  for _ = 1, 20 do
    if #timers == 0 then return end
    local run = timers
    timers = {}
    for _, fn in ipairs(run) do fn() end
  end
end

local ns = {}
local toc = io.open(root .. "/Arcana.toc"):read("*a")
local loaded = 0
for line in string.gmatch(toc, "[^\r\n]+") do
  if not string.find(line, "^##") and string.find(line, "%.lua$") then
    local path = root .. "/" .. string.gsub(line, "\\", "/")
    local chunk = assert(loadfile(path))
    chunk("Arcana", ns)
    loaded = loaded + 1
  end
end

local passed, failed = 0, 0
local function check(name, ok)
  if ok then passed = passed + 1 else failed = failed + 1 print("FAIL " .. name) end
end

check("toc files loaded", loaded >= 20)
fire("ADDON_LOADED", "Arcana")
check("saved variables", type(_G.ArcanaDB) == "table" and ns.settings ~= nil)
fire("PLAYER_LOGIN")
flush()
check("portals detected", #ns.Spells.Portals() == 3)
check("helper built", _G.ArcanaHelper ~= nil and _G.ArcanaNextButton ~= nil)

ns.settings.open = true
fire("CHAT_MSG_CHANNEL", "wtb port to uc", "Mira", "", "2. Trade - City", "", "", 0, 2, "Trade - City", 0, 1, "Player-1")
fire("CHAT_MSG_CHANNEL", "WTS port to org 1g", "Seller", "", "2. Trade - City", "", "", 0, 2, "Trade - City", 0, 2, "P2")
flush()
check("customer queued", ns.Customers.Count() == 1)
local c = ns.Customers.Active()
check("active customer", c and c.name == "Mira" and c.dest == "undercity")

local step = ns.Helper.Step()
check("first step whisper", step.id == "whisper")
rawget(_G.ArcanaNextButton, "__inner").__scripts.OnClick(_G.ArcanaNextButton, "LeftButton")
check("whisper sent", #sent == 1 and sent[1][2] == "WHISPER" and sent[1][3] == "Mira")
check("step invite", ns.Helper.Step().id == "invite")
rawget(_G.ArcanaNextButton, "__inner").__scripts.OnClick(_G.ArcanaNextButton, "LeftButton")
check("invite sent", invites[1] == "Mira")
inGroup = true
fire("GROUP_ROSTER_UPDATE")
flush()
check("joined", c.inGroup and c.status == "joined")
check("step cast", ns.Helper.Step().id == "cast")
ns.Helper.Refresh()
check("next button holds portal", rawget(_G.ArcanaNextButton, "__inner").__attrs.spell == 11418)
combat = true
local ok = pcall(function()
  ns.Customers.SetActive(c)
  ns.Helper.Refresh()
  ns.UI.Toggle()
end)
check("no secure changes in combat", ok)
combat = false
fire("PLAYER_REGEN_ENABLED")
flush()
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 11418)
check("ported", c.ported and c.status == "ported")
fire("TRADE_SHOW")
money = 5500
fire("TRADE_MONEY_CHANGED")
fire("UI_INFO_MESSAGE", 0, "Trade complete.")
fire("TRADE_CLOSED")
flush()
check("paid with tip", c.paid == 5500 and c.tip == 1500)
check("ledger entry", #ns.db.ledger.sales == 1 and ns.db.ledger.sales[1].tip == 1500)
check("step thank", ns.Helper.Step().id == "thank")
rawget(_G.ArcanaNextButton, "__inner").__scripts.OnClick(_G.ArcanaNextButton, "LeftButton")
inGroup = false
_G.UnitName = function(unit) if unit == "player" then return "Arcanist" end return nil end
fire("GROUP_ROSTER_UPDATE")
check("done", c.status == "done")

local before = #sent
ns.Service.PostAd()
check("ad posted to trade", #sent == before + 1 and sent[#sent][2] == "CHANNEL" and sent[#sent][3] == 2)
ns.Service.PostAd()
check("ad rate limited", #sent == before + 1)

ns.UI.Toggle()
for _, page in ipairs({ "queue", "services", "earnings", "settings" }) do
  local okPage, err = pcall(ns.UI.Select, page)
  check("page " .. page, okPage or print(err))
end
_G.SlashCmdList.ARCANA("stats")
_G.SlashCmdList.ARCANA("add Bexa tb")
check("slash add", ns.Customers.Find("Bexa") ~= nil and ns.Customers.Find("Bexa").dest == "thunderbluff")
_G.SlashCmdList.ARCANA("price water 30s")
check("slash price", ns.settings.prices.water == 3000)
_G.SlashCmdList.ARCANA("block Bexa")
check("slash block", ns.Customers.Find("Bexa") == nil and ns.Customers.IsBlocked("Bexa"))

print(string.format("load test: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
