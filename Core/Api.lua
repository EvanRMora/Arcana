local _, ns = ...

local LAST_BAG = 4
local PREFIX = "|cff8fb4ffArcana|r "

local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
local inviteUnit = C_PartyInfo and C_PartyInfo.InviteUnit
local uninviteUnit = (C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit

function ns.IsSecret(value)
  if type(issecretvalue) ~= "function" then return false end
  local ok, secret = pcall(issecretvalue, value)
  return ok and secret == true
end

function ns.Text(value)
  if ns.IsSecret(value) or type(value) ~= "string" or value == "" then return nil end
  return value
end

function ns.Number(value)
  if ns.IsSecret(value) or type(value) ~= "number" then return nil end
  return value
end

function ns.Bool(value)
  return not ns.IsSecret(value) and value == true
end

function ns.Print(message)
  DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(message))
end

function ns.Now()
  return time()
end

function ns.Clock()
  return GetTime()
end

function ns.Ping()
  if not ns.settings or not ns.settings.sound then return end
  local kit = SOUNDKIT and SOUNDKIT.TELL_MESSAGE or 3081
  pcall(PlaySound, kit, "Master")
end

ns.FOREVER = WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT

local function separator()
  local consts = Constants and Constants.CharacterNameSeparatorConsts
  local sep = consts and consts.CHARACTERNAME_SURNAME_SEPARATOR
  if type(sep) == "string" and sep ~= "" then return sep end
  return " "
end

function ns.ShortName(name)
  name = ns.Text(name)
  if not name then return nil end
  if ns.FOREVER then return name end
  local realm = GetNormalizedRealmName and ns.Text(GetNormalizedRealmName())
  if realm then
    local suffix = "-" .. realm
    if #name > #suffix and string.sub(name, -#suffix) == suffix then return string.sub(name, 1, -#suffix - 1) end
  end
  return name
end

function ns.Key(name)
  name = ns.Text(name)
  return name and string.lower(name) or nil
end

function ns.UnitFullName(unit)
  local ok, first, realm = pcall(UnitName, unit)
  if not ok then return nil end
  first, realm = ns.Text(first), ns.Text(realm)
  if not first then return nil end
  if realm and ns.FOREVER then return first .. separator() .. realm end
  if realm then return first .. "-" .. realm end
  return first
end

function ns.PlayerFaction()
  local ok, faction = pcall(UnitFactionGroup, "player")
  return ok and ns.Text(faction) or nil
end

function ns.PlayerLevel()
  local ok, level = pcall(UnitLevel, "player")
  return ok and ns.Number(level) or 60
end

function ns.SpellKnown(spell)
  if not spell then return false end
  if C_SpellBook and C_SpellBook.IsSpellKnown then
    local ok, known = pcall(C_SpellBook.IsSpellKnown, spell)
    if ok and ns.Bool(known) then return true end
  end
  if IsPlayerSpell then
    local ok, known = pcall(IsPlayerSpell, spell)
    if ok and ns.Bool(known) then return true end
  end
  if IsSpellKnown then
    local ok, known = pcall(IsSpellKnown, spell)
    if ok and ns.Bool(known) then return true end
  end
  return false
end

function ns.SpellInfo(spell)
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, spell)
    if ok and type(info) == "table" then
      return ns.Text(info.name), info.iconID, ns.Number(info.spellID)
    end
  end
  return nil
end

function ns.SpellUsable(spell)
  local usable = C_Spell and C_Spell.IsSpellUsable
  if not usable then return true end
  local ok, ready, noMana = pcall(usable, spell)
  if not ok then return true end
  return ns.Bool(ready) or ns.Bool(noMana)
end

function ns.SpellCooldown(spell)
  if C_Spell and C_Spell.GetSpellCooldown then
    local ok, info = pcall(C_Spell.GetSpellCooldown, spell)
    if ok and type(info) == "table" then return ns.Number(info.startTime) or 0, ns.Number(info.duration) or 0 end
  end
  return 0, 0
end

function ns.ItemCount(item)
  local count = C_Item and C_Item.GetItemCount
  if not count or not item then return 0 end
  local ok, amount = pcall(count, item)
  return ok and ns.Number(amount) or 0
end

function ns.ItemName(item)
  if C_Item and C_Item.GetItemNameByID then
    local ok, name = pcall(C_Item.GetItemNameByID, item)
    if ok and ns.Text(name) then return name end
  end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, item) end
  return nil
end

function ns.ItemIcon(item)
  local read = C_Item and C_Item.GetItemIconByID
  if not read then return nil end
  local ok, icon = pcall(read, item)
  if ok and not ns.IsSecret(icon) then return icon end
  return nil
end

local function bagSlots(bag)
  if not C_Container then return 0 end
  local ok, size = pcall(C_Container.GetContainerNumSlots, bag)
  return ok and ns.Number(size) or 0
end

local function bagItem(bag, slot)
  local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
  if not ok or type(info) ~= "table" then return nil end
  return ns.Number(info.itemID), ns.Number(info.stackCount), ns.Bool(info.isLocked)
end

function ns.BagStacks(item)
  local list = {}
  for bag = 0, LAST_BAG do
    for slot = 1, bagSlots(bag) do
      local id, count, locked = bagItem(bag, slot)
      if id == item and count then list[#list + 1] = { bag = bag, slot = slot, count = count, locked = locked } end
    end
  end
  table.sort(list, function(a, b) return a.count > b.count end)
  return list
end

function ns.FreeBagSlot()
  for bag = 0, LAST_BAG do
    for slot = 1, bagSlots(bag) do
      if not bagItem(bag, slot) then return bag, slot end
    end
  end
  return nil
end

function ns.CursorEmpty()
  if not GetCursorInfo then return false end
  local ok, kind = pcall(GetCursorInfo)
  return ok and not ns.IsSecret(kind) and kind == nil
end

function ns.PutInTrade(bag, slot, tradeSlot)
  if not C_Container or not ClickTradeButton or not ns.CursorEmpty() then return false end
  pcall(C_Container.PickupContainerItem, bag, slot)
  if ns.CursorEmpty() then return false end
  pcall(ClickTradeButton, tradeSlot)
  if ns.CursorEmpty() then return true end
  pcall(ClearCursor)
  return false
end

function ns.TradeSlotItem(index)
  if not GetTradePlayerItemInfo then return nil end
  local ok, _, _, count = pcall(GetTradePlayerItemInfo, index)
  if not ok then return nil end
  count = ns.Number(count)
  if not count or count <= 0 then return nil end
  local link = GetTradePlayerItemLink and select(2, pcall(GetTradePlayerItemLink, index))
  link = ns.Text(link)
  return link and tonumber(string.match(link, "item:(%d+)")) or 0, count
end

function ns.TradeTargetMoney()
  if not GetTargetTradeMoney then return 0 end
  local ok, money = pcall(GetTargetTradeMoney)
  return ok and ns.Number(money) or 0
end

function ns.TradePartner()
  local name = ns.UnitFullName("NPC")
  if name then return name end
  local text = TradeFrameRecipientNameText and TradeFrameRecipientNameText:GetText()
  return ns.Text(text)
end

function ns.PlayerMoney()
  local ok, money = pcall(GetMoney)
  return ok and ns.Number(money) or 0
end

function ns.Whisper(text, to)
  if not text or text == "" or not to then return false end
  local ok = pcall(send, text, "WHISPER", nil, to)
  if ok then ns.Fire("ARCANA_WHISPER_OUT", to, text) end
  return ok
end

function ns.SendPublic(text, chatType, channel)
  return pcall(send, text, chatType, nil, channel)
end

function ns.Invite(name)
  if not inviteUnit then return false end
  return pcall(inviteUnit, name)
end

function ns.Uninvite(name)
  return pcall(uninviteUnit, name)
end

function ns.InCombat()
  return InCombatLockdown() == true
end

function ns.IsLeader()
  if not IsInGroup() then return true end
  local ok, leader = pcall(UnitIsGroupLeader, "player")
  return ok and ns.Bool(leader)
end

function ns.GroupNames()
  local names = {}
  if not IsInGroup() then return names end
  local raid = IsInRaid()
  local count = raid and (MAX_RAID_MEMBERS or 40) or (MAX_PARTY_MEMBERS or 4)
  for i = 1, count do
    local unit = (raid and "raid" or "party") .. i
    local name = ns.UnitFullName(unit)
    if name then names[ns.Key(ns.ShortName(name))] = unit end
  end
  return names
end

function ns.ChannelId(match)
  if not GetChannelList then return nil end
  local list = { GetChannelList() }
  for i = 1, #list, 3 do
    local id, name = list[i], ns.Text(list[i + 1])
    if name and string.find(string.lower(name), match, 1, true) then return ns.Number(id) end
  end
  return nil
end

function ns.Zone()
  return ns.Text(GetRealZoneText and GetRealZoneText()) or ""
end

function ns.GuidInfo(guid)
  if not GetPlayerInfoByGUID or not ns.Text(guid) then return nil end
  local ok, localizedClass, class, _, race = pcall(GetPlayerInfoByGUID, guid)
  if not ok then return nil end
  return ns.Text(class), ns.Text(race), ns.Text(localizedClass)
end

function ns.GuidNearby(guid)
  if not UnitTokenFromGUID or not ns.Text(guid) then return false end
  local ok, unit = pcall(UnitTokenFromGUID, guid)
  return ok and ns.Text(unit) ~= nil
end

function ns.ManaPercent()
  local ok, power, maxPower = pcall(function() return UnitPower("player", 0), UnitPowerMax("player", 0) end)
  if not ok then return nil end
  power, maxPower = ns.Number(power), ns.Number(maxPower)
  if not power or not maxPower or maxPower <= 0 then return nil end
  return power * 100 / maxPower
end

function ns.HasAura(name)
  if not C_UnitAuras or not C_UnitAuras.GetAuraDataBySpellName then return false end
  local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
  return ok and type(aura) == "table"
end

function ns.ClassColor(class)
  local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if color then return color.r, color.g, color.b end
  return 0.9, 0.9, 0.9
end

function ns.ItemCooldown(item)
  local read = (C_Container and C_Container.GetItemCooldown) or (C_Item and C_Item.GetItemCooldown)
  if not read or not item then return 0, 0 end
  local ok, start, duration = pcall(read, item)
  if not ok then return 0, 0 end
  return ns.Number(start) or 0, ns.Number(duration) or 0
end

function ns.Ready(start, duration)
  if not start or not duration or duration <= 1.5 then return true end
  return start + duration <= GetTime()
end

function ns.RegisterPrefix(prefix)
  if not C_ChatInfo or not C_ChatInfo.RegisterAddonMessagePrefix then return false end
  local ok, result = pcall(C_ChatInfo.RegisterAddonMessagePrefix, prefix)
  return ok and result ~= false
end

function ns.SendAddon(prefix, text, chatType, target)
  if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return false end
  local ok, result = pcall(C_ChatInfo.SendAddonMessage, prefix, text, chatType, target)
  if not ok then return false end
  return result == nil or result == true or result == 0
end

function ns.InGuild()
  if not IsInGuild then return false end
  local ok, inGuild = pcall(IsInGuild)
  return ok and ns.Bool(inGuild)
end

function ns.Version()
  local read = C_AddOns and C_AddOns.GetAddOnMetadata
  if not read then return "dev" end
  local ok, version = pcall(read, ns.NAME, "Version")
  version = ok and ns.Text(version)
  if not version or string.find(version, "@", 1, true) then return "dev" end
  return version
end
