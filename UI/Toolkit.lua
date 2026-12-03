local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local C = Theme.C
local W = ns.Widgets
local Data = ns.Data
local Money = ns.Money
local Service = ns.Service
local Customers = ns.Customers

local Toolkit = {}
ns.Toolkit = Toolkit

local ICON = "Interface\\AddOns\\Arcana\\Media\\ArcanaMinimap"
local broker, iconLib
local toast, restock

local function buildToast()
  toast = CreateFrame("Frame", "ArcanaToast", UIParent)
  toast:SetSize(260, 30)
  toast:SetPoint("TOP", 0, -140)
  toast:SetFrameStrata("HIGH")
  Theme.Fill(toast, C.panel)
  Theme.Border(toast, C.border)
  local bar = toast:CreateTexture(nil, "ARTWORK")
  bar:SetTexture(Theme.WHITE)
  bar:SetVertexColor(unpack(C.accent))
  bar:SetPoint("TOPLEFT")
  bar:SetPoint("BOTTOMLEFT")
  bar:SetWidth(3)
  toast.text = Theme.Text(toast, 12, C.text)
  toast.text:SetPoint("LEFT", 12, 0)
  toast:Hide()
end

function Toolkit.Toast(text, seconds)
  if not toast then return end
  toast.text:SetText(text)
  toast:SetWidth(math.min(420, math.max(220, (toast.text:GetStringWidth() or 200) + 26)))
  toast:Show()
  Theme.FadeIn(toast, 0.2)
  toast.until_ = GetTime() + (seconds or 4)
  toast:SetScript("OnUpdate", function(self)
    if GetTime() > self.until_ then
      self:SetScript("OnUpdate", nil)
      if UIFrameFadeOut then
        UIFrameFadeOut(self, 0.3, 1, 0)
        C_Timer.After(0.3, function() self:Hide() end)
      else
        self:Hide()
      end
    end
  end)
end

local function missingReagents()
  local list = {}
  local level = ns.PlayerLevel()
  for _, reagent in ipairs(Data.REAGENTS) do
    local needed = (reagent.item == Data.RUNE_PORTALS and level >= 40)
      or (reagent.item == Data.RUNE_TELEPORT and level >= 20)
      or (reagent.item == Data.ARCANE_POWDER and level >= 56)
      or (reagent.item == Data.LIGHT_FEATHER and level >= 12)
    if needed and reagent.item == Data.RUNE_PORTALS and not ns.Spells.HasPortals() then needed = false end
    local have = ns.ItemCount(reagent.item)
    if needed and have < reagent.target then
      list[#list + 1] = { reagent = reagent, have = have, want = reagent.target - have }
    end
  end
  return list
end

local function merchantItemId(index)
  if GetMerchantItemID then
    local ok, id = pcall(GetMerchantItemID, index)
    if ok and ns.Number(id) then return id end
  end
  local ok, link = pcall(GetMerchantItemLink, index)
  link = ok and ns.Text(link)
  return link and tonumber(string.match(link, "item:(%d+)")) or nil
end

local function merchantIndex(item)
  local count = GetMerchantNumItems and GetMerchantNumItems() or 0
  for i = 1, count do
    if merchantItemId(i) == item then return i end
  end
  return nil
end

local function merchantPrice(index)
  if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
    local ok, info = pcall(C_MerchantFrame.GetItemInfo, index)
    if ok and type(info) == "table" then
      local price, stack = ns.Number(info.price) or 0, ns.Number(info.stackCount) or 1
      return price / math.max(1, stack)
    end
  end
  return 0
end

local function buildRestock()
  restock = CreateFrame("Frame", "ArcanaRestock", UIParent)
  restock:SetSize(240, 30)
  restock:SetFrameStrata("HIGH")
  Theme.Fill(restock, C.bg)
  Theme.Border(restock, C.border)
  restock.title = W.Header(restock, L["Reagent restock"])
  restock.title:SetPoint("TOPLEFT", 10, -8)
  restock.lines = {}
  restock.buy = W.Button(restock, L["Buy all"], 220, 22, "accent")
  restock.buy:SetPoint("BOTTOM", 0, 8)
  restock.buy:SetScript("OnClick", function()
    for _, need in ipairs(restock.need or {}) do
      local index = merchantIndex(need.reagent.item)
      if index then pcall(BuyMerchantItem, index, need.want) end
    end
    restock:Hide()
  end)
  restock:Hide()
end

local function showRestock()
  if not ns.settings.restock.enabled or not restock then return end
  local need = {}
  for _, entry in ipairs(missingReagents()) do
    if merchantIndex(entry.reagent.item) then need[#need + 1] = entry end
  end
  if #need == 0 then return end
  restock.need = need
  for _, fs in ipairs(restock.lines) do fs:Hide() end
  local cost = 0
  for i, entry in ipairs(need) do
    local fs = restock.lines[i]
    if not fs then
      fs = Theme.Text(restock, 12, C.text)
      fs:SetPoint("TOPLEFT", 10, -10 - i * 18)
      restock.lines[i] = fs
    end
    local index = merchantIndex(entry.reagent.item)
    cost = cost + (index and merchantPrice(index) or 0) * entry.want
    fs:SetText(string.format("%s  %s %s", Theme.Colorize("+" .. entry.want, C.accent),
      ns.ItemName(entry.reagent.item) or entry.reagent.name, Theme.Colorize("(" .. entry.have .. ")", C.faint)))
    fs:Show()
  end
  restock.buy:SetLabel(string.format(L["Buy all (%s)"], Money.Short(cost)))
  restock:SetHeight(48 + #need * 18 + 8)
  restock:ClearAllPoints()
  if MerchantFrame and MerchantFrame:IsShown() then
    restock:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 6, 0)
  else
    restock:SetPoint("CENTER")
  end
  restock:Show()
end

ns.On("MERCHANT_SHOW", function() C_Timer.After(0.2, showRestock) end)
ns.On("MERCHANT_CLOSED", function() if restock then restock:Hide() end end)

local lastDrink = 0
local function drinkCheck()
  local d = ns.settings.drink
  if not d.enabled or d.percent <= 0 or InCombatLockdown() then return end
  local mana = ns.ManaPercent()
  if not mana or mana >= d.percent then return end
  if ns.HasAura("Drink") or ns.HasAura("Food") then return end
  if GetTime() - lastDrink < 45 then return end
  lastDrink = GetTime()
  local water = Service.StockOf("water")
  if water > 0 then
    Toolkit.Toast(string.format(L["Mana at %d%%. Time to drink (%d water in bags)."], mana, water))
  else
    Toolkit.Toast(string.format(L["Mana at %d%% and no water in your bags."], mana))
  end
end

ns.On("PLAYER_REGEN_ENABLED", function() C_Timer.After(1, drinkCheck) end)

local minimapButton

local function onLauncherClick(_, button)
  if button == "RightButton" then
    ns.UI.ToggleShop()
  elseif IsShiftKeyDown() then
    ns.UI.Toggle()
  else
    ns.Helper.Toggle()
  end
end

local function launcherTooltip(tip)
  tip:AddLine("Arcana")
  local earned, tips = ns.Session.Earned()
  tip:AddLine(string.format(L["Session %s, tips %s"], Money.Short(earned), Money.Short(tips)), 0.8, 0.8, 0.8)
  tip:AddLine(string.format(L["%d in queue"], Customers.Count()), 0.8, 0.8, 0.8)
  tip:AddLine(ns.settings.open and L["Shop is open"] or L["Shop is closed"], 0.6, 0.6, 0.6)
  tip:AddLine(L["Click: helper. Shift-click: main window. Right-click: open or close shop."], 0.5, 0.6, 0.9, true)
end

local function placeMinimapButton()
  local angle = math.rad(ns.settings.minimap.angle or 200)
  local radius = (Minimap:GetWidth() / 2) + 6
  minimapButton:ClearAllPoints()
  minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function buildMinimapButton()
  local b = CreateFrame("Button", "ArcanaMinimapButton", Minimap)
  b:SetSize(28, 28)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("AnyUp")
  b:RegisterForDrag("LeftButton")
  Theme.Fill(b, C.bg)
  Theme.Border(b, C.border)
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", 2, -2)
  icon:SetPoint("BOTTOMRIGHT", -2, 2)
  icon:SetTexture(ICON)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b:SetScript("OnClick", onLauncherClick)
  b:SetScript("OnEnter", function(self)
    Theme.SetBorderColor(self, C.accent)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    launcherTooltip(GameTooltip)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self)
    Theme.SetBorderColor(self, C.border)
    GameTooltip:Hide()
  end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local scale = Minimap:GetEffectiveScale()
      local cx, cy = GetCursorPosition()
      ns.settings.minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
      placeMinimapButton()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  minimapButton = b
  placeMinimapButton()
end

function Toolkit.ApplyMinimap()
  local hide = ns.settings.minimap.hide
  if iconLib then
    if hide then iconLib:Hide("Arcana") else iconLib:Show("Arcana") end
  elseif minimapButton then
    minimapButton:SetShown(not hide)
  end
end

local function buildBroker()
  local LibStub = _G.LibStub
  local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
  if ldb then
    broker = ldb:NewDataObject("Arcana", {
      type = "launcher",
      text = "Arcana",
      icon = ICON,
      OnClick = onLauncherClick,
      OnTooltipShow = launcherTooltip,
    })
    iconLib = broker and LibStub("LibDBIcon-1.0", true)
    if iconLib then iconLib:Register("Arcana", broker, ns.settings.minimap) end
  end
  if not iconLib and Minimap then buildMinimapButton() end
  Toolkit.ApplyMinimap()
end

ns.Listen(function()
  if not broker then return end
  local earned = ns.Session.Earned()
  broker.text = string.format("%s  %d", Money.Short(earned), Customers.Count())
end)

function Toolkit.Build()
  buildToast()
  buildRestock()
  buildBroker()
end

ns.On("ARCANA_ADDED", function(customer)
  local helper = ns.Helper.Frame()
  if helper and not helper:IsShown() and ns.settings.open then
    Toolkit.Toast(string.format(L["%s wants: %s"], customer.name, ns.Helper.Describe(customer)))
  end
end)

local function help()
  ns.Print(L["/arcana  helper window"])
  ns.Print(L["/arcana main | queue | customers | services | earnings | log | settings"])
  ns.Print(L["/arcana busy  toggle busy mode"])
  ns.Print(L["/arcana options  open the Esc > Options page"])
  ns.Print(L["/arcana open | close  start or stop listening"])
  ns.Print(L["/arcana price portal 40s | water 25s | food 25s"])
  ns.Print(L["/arcana add Name [destination]  queue someone by hand"])
  ns.Print(L["/arcana block Name | unblock Name"])
  ns.Print(L["/arcana compact  toggle the compact helper"])
  ns.Print(L["/arcana stats  earnings in chat"])
  ns.Print(L["/arcana minimap  show or hide the minimap button"])
  ns.Print(L["/arcana reset  reset window positions"])
end

local function stats()
  for _, range in ipairs({ "session", "today", "week", "all" }) do
    local s = ns.Session.Summary(range)
    ns.Print(string.format(L["%s: %s from %d sales, tips %s, %s per hour"], range, Money.Short(s.total), s.count,
      Money.Short(s.tips), Money.Short(s.perHour)))
  end
end

local PAGES = { main = true, queue = true, customers = true, services = true, earnings = true, log = true,
  settings = true }

function Toolkit.Slash(input)
  input = string.gsub(input or "", "^%s+", "")
  local cmd, rest = string.match(input, "^(%S*)%s*(.-)%s*$")
  cmd = string.lower(cmd or "")
  if cmd == "" then
    ns.Helper.Toggle()
  elseif PAGES[cmd] then
    ns.UI.Toggle(cmd ~= "main" and cmd or nil)
  elseif cmd == "open" or cmd == "close" then
    if (cmd == "open") ~= ns.settings.open then ns.UI.ToggleShop() end
  elseif cmd == "price" then
    local kind, amount = string.match(rest, "^(%a+)%s+(.+)$")
    local value = amount and Money.Parse(amount)
    if kind and value and ns.settings.prices[string.lower(kind)] then
      ns.settings.prices[string.lower(kind)] = value
      ns.Print(string.format(L["%s price set to %s."], kind, Money.Short(value)))
    else
      local value2 = Money.Parse(rest)
      if value2 then
        ns.settings.prices.portal = value2
        ns.Print(string.format(L["%s price set to %s."], L["Portal"], Money.Short(value2)))
      else
        ns.Print(L["Usage: /arcana price portal 40s"])
      end
    end
    ns.Changed()
  elseif cmd == "add" then
    local name, dest = string.match(rest, "^(%S+)%s*(.-)$")
    if not name then return ns.Print(L["Usage: /arcana add Name [destination]"]) end
    local request = dest ~= "" and Customers.Parser():Classify("port to " .. dest, { whisper = true })
      or { kind = "mage" }
    local c = Customers.Add(name, request or { kind = "mage" },
      { manual = true, source = "manual", place = L["added by hand"], rank = 2 })
    if c then Customers.SetActive(c) end
  elseif cmd == "block" and rest ~= "" then
    Customers.Block(rest)
    ns.Print(string.format(L["Blocked %s."], rest))
  elseif cmd == "unblock" and rest ~= "" then
    Customers.Unblock(rest)
    ns.Print(string.format(L["Unblocked %s."], rest))
  elseif cmd == "busy" then
    ns.Helper.ToggleBusy()
  elseif cmd == "options" then
    if not (ns.Options and ns.Options.Open()) then ns.UI.Toggle("settings") end
  elseif cmd == "compact" then
    ns.settings.helper.compact = not ns.settings.helper.compact
    ns.Changed()
  elseif cmd == "stats" then
    stats()
  elseif cmd == "minimap" then
    ns.settings.minimap.hide = not ns.settings.minimap.hide
    Toolkit.ApplyMinimap()
  elseif cmd == "reset" then
    ns.db.positions = {}
    ns.Print(L["Window positions reset. /reload to apply."])
  else
    help()
  end
end

SLASH_ARCANA1 = "/arcana"
SLASH_ARCANA2 = "/arc"
SlashCmdList.ARCANA = Toolkit.Slash

Arcana = {
  PostAd = function() Service.PostAd() end,
  NextCustomer = function() Customers.Next() end,
  ToggleHelper = function() ns.Helper.Toggle() end,
  ToggleMain = function() ns.UI.Toggle() end,
  ToggleShop = function() ns.UI.ToggleShop() end,
  ToggleBusy = function() ns.Helper.ToggleBusy() end,
}

BINDING_HEADER_ARCANA = "Arcana"
_G["BINDING_NAME_CLICK ArcanaNextButton:LeftButton"] = L["Next action"]
BINDING_NAME_ARCANA_NEXTCUSTOMER = L["Next customer"]
BINDING_NAME_ARCANA_POSTAD = L["Post ad"]
BINDING_NAME_ARCANA_HELPER = L["Toggle helper"]
BINDING_NAME_ARCANA_MAIN = L["Toggle main window"]
BINDING_NAME_ARCANA_SHOP = L["Open or close shop"]
BINDING_NAME_ARCANA_BUSY = L["Toggle busy mode"]
