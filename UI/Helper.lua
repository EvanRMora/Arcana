local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local C = Theme.C
local W = ns.Widgets
local Data = ns.Data
local Flow = ns.Flow
local Money = ns.Money
local Customers = ns.Customers
local Service = ns.Service
local Secure = ns.Secure

local Helper = {}
ns.Helper = Helper

local frame, card, nextButton, castButton, strip, queueRows
local stepButtons = {}
local current = { id = "none" }

local KIND_ICON = {
  portal = "Interface\\Icons\\Spell_Arcane_PortalOrgrimmar",
  water = "Interface\\Icons\\INV_Drink_18",
  food = "Interface\\Icons\\INV_Misc_Food_73CinnamonRoll",
  mage = "Interface\\Icons\\Spell_Holy_MagicalSentry",
}

local function age(seconds)
  seconds = math.max(0, math.floor(seconds))
  if seconds < 60 then return seconds .. "s" end
  return math.floor(seconds / 60) .. "m"
end

function Helper.Describe(c)
  if not c then return "" end
  local parts = {}
  if Flow.WantsPortal(c) then
    local city = c.dest and Data.CITY[c.dest]
    parts[#parts + 1] = city and string.format(L["Portal to %s"], city.name) or L["Portal, destination unknown"]
  end
  if (c.water or 0) > 0 then parts[#parts + 1] = string.format(L["%d x water"], c.water) end
  if (c.food or 0) > 0 then parts[#parts + 1] = string.format(L["%d x food"], c.food) end
  if #parts == 0 then parts[1] = L["Asking for a mage"] end
  local text = table.concat(parts, ", ")
  if c.level then text = text .. string.format(L[" (level %d)"], c.level) end
  return text
end

local function unitFor(c)
  return c and ns.GroupNames()[c.key] or nil
end

local function context(c)
  local trade = Service.TradeCustomer()
  return {
    now = ns.Clock(),
    tradeOpen = Service.TradeOpen(),
    tradeWith = trade ~= nil and trade == c,
    payFirst = ns.settings.payFirst,
    skipWhisper = not ns.settings.whisperFirst,
    portalOpen = c and Service.PortalOpen(c.dest),
  }
end

function Helper.Step()
  local c = Customers.Active()
  if not c then return { id = "none", wait = true }, nil end
  return Flow.Next(c, context(c)), c
end

local function applySecure(step, c)
  local spell, macro
  if step.id == "cast" and c and c.dest then
    local portal = ns.Spells.PortalFor(c.dest)
    spell = portal and portal.id
  elseif step.id == "trade" and c and not unitFor(c) then
    macro = "/targetexact " .. (c.fullName or c.name)
  end
  local key = (spell and ("s" .. spell)) or (macro and ("m" .. macro)) or "none"
  if nextButton.secureKey == key then return end
  Secure.Run("helper-next", function()
    nextButton.secureKey = key
    if spell then
      nextButton:SetAttribute("type", "spell")
      nextButton:SetAttribute("spell", spell)
      nextButton:SetAttribute("macrotext", nil)
    elseif macro then
      nextButton:SetAttribute("type", "macro")
      nextButton:SetAttribute("macrotext", macro)
      nextButton:SetAttribute("spell", nil)
    else
      nextButton:SetAttribute("type", nil)
      nextButton:SetAttribute("spell", nil)
      nextButton:SetAttribute("macrotext", nil)
    end
  end)
  local castSpell
  if c and c.dest then
    local portal = ns.Spells.PortalFor(c.dest)
    castSpell = portal and portal.id
  end
  if castButton.spellId ~= castSpell then
    castButton.spellId = castSpell
    Secure.SetSpell(castButton, castSpell)
  end
end

local function openTrade(c)
  local unit = unitFor(c)
  if unit then
    pcall(InitiateTrade, unit)
    return
  end
  local ok, name = pcall(UnitName, "target")
  name = ok and ns.Text(name)
  if name and ns.Key(name) == c.key then pcall(InitiateTrade, "target") end
end

local ACTIONS = {
  whisper = function(c) Service.Whisper(c) end,
  invite = function(c) Service.Invite(c) end,
  trade = function(c) openTrade(c) end,
  fill = function(c) Service.Fill(c) end,
  short = function(c) Service.Short(c) end,
  thank = function(c) Service.Thank(c) end,
  done = function(c) Service.Done(c) end,
}

function Helper.Run(id)
  local c = Customers.Active()
  if not c then
    Customers.Next()
    return
  end
  local action = ACTIONS[id]
  if action then action(c) end
  ns.Changed()
end

local function onNextClick()
  local step = Helper.Step()
  if step.id == "none" then
    Customers.Next()
    return
  end
  if step.wait or step.id == "cast" or current.id == "cast" then return end
  if InCombatLockdown() and nextButton.secureKey ~= "none" then return end
  Helper.Run(step.id)
  Helper.Refresh()
end

local function pickDestination(anchor)
  local c = Customers.Active()
  if not c then return end
  local items = {}
  for _, portal in ipairs(ns.Spells.Portals()) do
    items[#items + 1] = { text = portal.city.name, value = portal.city.key }
  end
  if #items == 0 then
    for _, city in ipairs(Data.CitiesFor(ns.PlayerFaction() or "Alliance")) do
      items[#items + 1] = { text = city.name, value = city.key }
    end
  end
  W.Menu(anchor, items, function(key)
    c.dest = key
    if c.kind == "mage" then c.kind = "portal" end
    ns.Changed()
  end)
end

local function buildCard(parent)
  card = Theme.Panel(parent)
  card:SetPoint("TOPLEFT", 10, -38)
  card:SetPoint("TOPRIGHT", -10, -38)
  card:SetHeight(104)
  card.icon = card:CreateTexture(nil, "ARTWORK")
  card.icon:SetSize(34, 34)
  card.icon:SetPoint("TOPLEFT", 10, -10)
  card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  card.name = Theme.Text(card, 15, C.text, nil, true)
  card.name:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 10, 0)
  card.status = Theme.Text(card, 11, C.dim)
  card.status:SetPoint("TOPRIGHT", -10, -11)
  card.status:SetJustifyH("RIGHT")
  card.request = CreateFrame("Button", nil, card)
  card.request:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -4)
  card.request:SetSize(220, 14)
  card.request.text = Theme.Text(card.request, 12, C.accent)
  card.request.text:SetPoint("LEFT")
  card.request:SetScript("OnClick", function(self) pickDestination(self) end)
  card.quote = Theme.Text(card, 11, C.faint)
  card.quote:SetPoint("TOPLEFT", 10, -52)
  card.quote:SetPoint("TOPRIGHT", -10, -52)
  card.meta = Theme.Text(card, 11, C.dim)
  card.meta:SetPoint("TOPLEFT", 10, -68)
  card.money = Theme.Text(card, 11, C.dim)
  card.money:SetPoint("TOPRIGHT", -10, -68)
  card.money:SetJustifyH("RIGHT")
  card.history = Theme.Text(card, 11, C.faint)
  card.history:SetPoint("TOPLEFT", 10, -84)
  card.history:SetPoint("TOPRIGHT", -10, -84)
  card.empty = Theme.Text(card, 12, C.dim)
  card.empty:SetPoint("CENTER")
  card.empty:SetText(L["No customers yet. Open the shop and wait for requests."])
end

local function fillCard(c)
  if not c then
    card.empty:Show()
    for _, part in ipairs({ card.icon, card.name, card.status, card.request, card.quote, card.meta, card.money,
      card.history }) do part:Hide() end
    return
  end
  card.empty:Hide()
  for _, part in ipairs({ card.icon, card.name, card.status, card.request, card.quote, card.meta, card.money,
    card.history }) do part:Show() end
  local portal = c.dest and ns.Spells.PortalFor(c.dest)
  card.icon:SetTexture((portal and portal.icon) or KIND_ICON[c.kind] or KIND_ICON.mage)
  card.name:SetText(c.name)
  card.name:SetTextColor(ns.ClassColor(c.class))
  card.status:SetText(L[c.status] or c.status)
  card.status:SetTextColor(unpack(Theme.StatusColor(c.status)))
  card.request.text:SetText(Helper.Describe(c))
  card.quote:SetText(c.text and ("\"" .. c.text .. "\"") or "")
  local meta = { c.place or "", age(ns.Clock() - c.seen) }
  local mine = ns.PlayerFaction()
  if c.faction and mine and c.faction ~= mine then meta[#meta + 1] = Theme.Colorize(L["other faction"], C.bad) end
  if c.note then meta[#meta + 1] = Theme.Colorize(c.note, C.warn) end
  card.meta:SetText(table.concat(meta, "  |  "))
  local due = Flow.Price(c, ns.settings.prices)
  local money = string.format(L["Due %s"], Money.Short(due))
  if (c.paid or 0) > 0 then
    money = string.format(L["Paid %s"], Money.Short(c.paid))
    if (c.tip or 0) > 0 then money = money .. Theme.Colorize(" +" .. Money.Short(c.tip), C.good) end
    if (c.short or 0) > 0 then money = money .. Theme.Colorize(" -" .. Money.Short(c.short), C.bad) end
  elseif Service.TradeCustomer() == c then
    money = string.format(L["Offering %s of %s"], Money.Short(c.offered or 0), Money.Short(due))
  end
  card.money:SetText(money)
  local h = c.history
  if h and h.served > 0 then
    card.history:SetText(string.format(L["Repeat customer: served %d, tipped %s"], h.served, Money.Short(h.tips)))
  else
    card.history:SetText(L["First visit"])
  end
end

local function buildSteps(parent)
  local ids = { "whisper", "invite", "trade", "fill", "thank", "done" }
  local labels = {
    whisper = L["Whisper"], invite = L["Invite"], trade = L["Trade"], fill = L["Fill"],
    thank = L["Thank"], done = L["Done"],
  }
  local width = 45
  for i, id in ipairs(ids) do
    local b = W.Button(parent, labels[id], width, 20)
    b:SetPoint("TOPLEFT", 10 + (i - 1) * (width + 3), -194)
    b:SetScript("OnClick", function() Helper.Run(id) end)
    stepButtons[id] = b
  end
  castButton = W.IconButton(parent, 20, true, "ArcanaHelperCastButton")
  castButton:SetPoint("TOPLEFT", 10 + 6 * (width + 3), -194)
  castButton.tip = L["Cast the portal for this customer"]
  castButton.icon:SetTexture("Interface\\Icons\\Spell_Arcane_PortalOrgrimmar")
end

local function buildNext(parent)
  nextButton = CreateFrame("Button", "ArcanaNextButton", parent, "SecureActionButtonTemplate")
  Secure.Register(nextButton)
  nextButton:SetPoint("TOPLEFT", 10, -150)
  nextButton:SetPoint("TOPRIGHT", -10, -150)
  nextButton:SetHeight(36)
  nextButton.bg = Theme.Fill(nextButton, C.accentDim)
  Theme.Border(nextButton, C.accent)
  nextButton.label = Theme.Text(nextButton, 14, C.text, nil, true)
  nextButton.label:SetPoint("CENTER")
  nextButton.key = Theme.Text(nextButton, 10, C.dim)
  nextButton.key:SetPoint("RIGHT", -8, 0)
  nextButton:HookScript("OnClick", onNextClick)
  nextButton:HookScript("OnEnter", function(self) self.bg:SetVertexColor(unpack(C.accent)) end)
  nextButton:HookScript("OnLeave", function(self)
    self.bg:SetVertexColor(unpack(current.wait and C.row or C.accentDim))
  end)
end

local function buildStrip(parent)
  strip = CreateFrame("Frame", nil, parent)
  strip:SetPoint("TOPLEFT", 10, -224)
  strip:SetPoint("TOPRIGHT", -10, -224)
  strip:SetHeight(26)
  strip.buttons = {}
  for i = 1, 7 do
    local b = W.IconButton(strip, 26, true, "ArcanaHelperPortal" .. i)
    b:SetPoint("LEFT", (i - 1) * 30, 0)
    b:Hide()
    strip.buttons[i] = b
  end
  strip.runes = Theme.Text(strip, 11, C.dim)
  strip.runes:SetPoint("RIGHT")
  strip.runes:SetJustifyH("RIGHT")
end

local function buildQueue(parent)
  queueRows = W.Rows(parent, 5, 20, function(row)
    row.name = Theme.Text(row, 12, C.text)
    row.name:SetPoint("LEFT", 8, 0)
    row.what = Theme.Text(row, 11, C.dim)
    row.what:SetPoint("LEFT", 110, 0)
    row.what:SetPoint("RIGHT", -50, 0)
    row.age = Theme.Text(row, 11, C.faint)
    row.age:SetPoint("RIGHT", -8, 0)
    row.age:SetJustifyH("RIGHT")
    row:SetScript("OnClick", function(self) if self.customer then Customers.SetActive(self.customer) end end)
  end)
end

local function refreshStrip()
  local portals = ns.Spells.Portals()
  local queued = {}
  for _, c in ipairs(Customers.All()) do
    if c.dest then queued[c.dest] = (queued[c.dest] or 0) + 1 end
  end
  local changed = #portals ~= (strip.count or -1)
  for i, b in ipairs(strip.buttons) do
    local spell = portals[i]
    if spell then
      b.icon:SetTexture(spell.icon)
      b.tipSpell = spell.id
      b.count:SetText(queued[spell.city.key] and tostring(queued[spell.city.key]) or "")
      if b.spellId ~= spell.id then
        b.spellId = spell.id
        Secure.SetSpell(b, spell.id)
      end
    end
  end
  if changed then
    Secure.Run("helper-strip", function()
      strip.count = #portals
      for i, b in ipairs(strip.buttons) do b:SetShown(portals[i] ~= nil) end
    end)
  end
  strip.runes:SetText(string.format(L["Runes %d"], ns.ItemCount(Data.RUNE_PORTALS)))
end

local function refreshQueue()
  local compact = ns.settings.helper.compact
  local sorted = Customers.Sorted()
  local active = Customers.Active()
  local shown = 0
  for i, row in ipairs(queueRows) do
    local c = sorted[i + (active and 1 or 0)]
    if c and not compact then
      shown = shown + 1
      row.customer = c
      row.name:SetText(c.name)
      row.name:SetTextColor(ns.ClassColor(c.class))
      row.what:SetText(Helper.Describe(c))
      row.age:SetText(age(ns.Clock() - c.seen))
      row:Show()
    else
      row.customer = nil
      row:Hide()
    end
  end
  local height = compact and 258 or (258 + 18 + shown * 22 + (shown > 0 and 4 or 0))
  if not InCombatLockdown() then frame:SetHeight(height) end
  frame.queueTitle:SetShown(not compact)
  frame.queueTitle:SetText(string.format(L["Waiting (%d)"], math.max(0, Customers.Count() - (active and 1 or 0))))
end

local function bindingText()
  local key = GetBindingKey and GetBindingKey("CLICK ArcanaNextButton:LeftButton")
  if not key and ns.settings.keys.next ~= "" then key = ns.settings.keys.next end
  return key and ("[" .. key .. "]") or ""
end

function Helper.Refresh()
  if not frame or not frame:IsShown() then return end
  local step, c = Helper.Step()
  current = step
  fillCard(c)
  local label = L["step_" .. step.id] or step.id
  if step.id == "cast" and c and c.dest then
    label = string.format(L["Cast Portal: %s"], Data.CITY[c.dest].name)
    if not ns.Spells.PortalFor(c.dest) then label = L["Portal not known"] end
  elseif step.id == "pickdest" then
    label = L["Pick a destination above"]
  elseif step.id == "trade" and c and Flow.WantsSupplies(c) and not Flow.WantsPortal(c) then
    label = L["Open trade (or wait for theirs)"]
  end
  if InCombatLockdown() and (step.id == "cast" or step.id == "trade") then
    label = label .. L[" (after combat)"]
  end
  nextButton.label:SetText(label)
  nextButton.key:SetText(bindingText())
  nextButton.bg:SetVertexColor(unpack(step.wait and C.row or C.accentDim))
  Theme.SetBorderColor(nextButton, step.wait and C.border or C.accent)
  nextButton.label:SetTextColor(unpack(step.wait and C.dim or C.text))
  applySecure(step, c)
  for id, b in pairs(stepButtons) do
    b:SetEnabled(c ~= nil)
    if id == step.id then
      Theme.SetBorderColor(b, C.accent)
    else
      Theme.SetBorderColor(b, C.border)
    end
  end
  frame.shop:SetText(ns.settings.open and Theme.Colorize(L["Open"], C.good) or Theme.Colorize(L["Closed"], C.faint))
  refreshStrip()
  refreshQueue()
end

function Helper.Build()
  frame = W.Window("ArcanaHelper", L["Arcana"], 330, 258, "helper")
  frame.close:SetScript("OnClick", function() Helper.SetShown(false) end)
  frame.shop = Theme.Text(frame.bar, 11, C.dim)
  frame.shop:SetPoint("RIGHT", frame.close, "LEFT", -64, 0)
  local toggle = W.Button(frame.bar, L["Shop"], 44, 18)
  toggle:SetPoint("RIGHT", frame.close, "LEFT", -12, 0)
  toggle.tip = L["Open or close the shop. Nothing is tracked while it is closed."]
  toggle:SetScript("OnClick", function() ns.UI.ToggleShop() end)
  local nextCustomer = CreateFrame("Button", "ArcanaNextCustomerButton", frame.bar)
  nextCustomer:SetSize(18, 18)
  nextCustomer:SetPoint("LEFT", frame.title, "RIGHT", 10, 0)
  nextCustomer.text = Theme.Text(nextCustomer, 13, C.dim)
  nextCustomer.text:SetPoint("CENTER")
  nextCustomer.text:SetText(">")
  nextCustomer:SetScript("OnClick", function() Customers.Next() end)
  nextCustomer:SetScript("OnEnter", function(self)
    self.text:SetTextColor(unpack(C.accent))
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["Next customer"])
    GameTooltip:Show()
  end)
  nextCustomer:SetScript("OnLeave", function(self)
    self.text:SetTextColor(unpack(C.dim))
    GameTooltip:Hide()
  end)
  local menu = CreateFrame("Button", "ArcanaMenuButton", frame.bar)
  menu:SetSize(16, 16)
  menu:SetPoint("LEFT", nextCustomer, "RIGHT", 6, 0)
  menu.icon = menu:CreateTexture(nil, "ARTWORK")
  menu.icon:SetAllPoints()
  menu.icon:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
  menu.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  menu.icon:SetDesaturated(true)
  menu:SetScript("OnClick", function() ns.UI.Toggle() end)
  menu:SetScript("OnEnter", function(self)
    self.icon:SetDesaturated(false)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["Queue, services, earnings and settings"])
    GameTooltip:Show()
  end)
  menu:SetScript("OnLeave", function(self)
    self.icon:SetDesaturated(true)
    GameTooltip:Hide()
  end)
  buildCard(frame)
  buildNext(frame)
  buildSteps(frame)
  buildStrip(frame)
  local holder = CreateFrame("Frame", nil, frame)
  holder:SetPoint("TOPLEFT", 10, -276)
  holder:SetPoint("TOPRIGHT", -10, -276)
  holder:SetHeight(120)
  frame.queueTitle = W.Header(frame, L["Waiting"])
  frame.queueTitle:SetPoint("TOPLEFT", 10, -260)
  buildQueue(holder)
  frame:SetScript("OnShow", Helper.Refresh)
  frame:RestorePosition()
  Helper.ApplyLook()
  C_Timer.NewTicker(1, Helper.Refresh)
end

function Helper.ApplyLook()
  if not frame then return end
  local s = ns.settings.helper
  Secure.Run("helper-look", function()
    frame:SetScale(s.scale or 1)
  end)
  frame.bg:SetAlpha(s.alpha or 1)
  frame.locked = s.locked
end

function Helper.SetShown(show)
  if not frame then return end
  ns.settings.helper.shown = show
  ns.UI.SetShown(frame, show)
end

function Helper.Toggle()
  Helper.SetShown(not frame:IsShown())
end

function Helper.Frame()
  return frame
end

ns.Listen(function() Helper.Refresh() end)
