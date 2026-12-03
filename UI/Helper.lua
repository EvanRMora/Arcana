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

local frame, card, nextButton, castButton, strip, queueRows, offer, busyButton, progress
local stepButtons = {}
local current = { id = "none" }

local STEP_IDS = { "whisper", "invite", "cast", "trade", "thank", "done" }
local STEP_RANK = { whisper = 1, invite = 2, waitjoin = 2, pickdest = 3, cast = 3, trade = 4, fill = 4, accept = 4,
  short = 4, thank = 5, done = 6 }
local BASE_HEIGHT = 260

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

local function activeBatch()
  local b = Customers.Batch()
  if b and ns.Feature("batch") then return b end
  return nil
end

function Helper.Step()
  local b = activeBatch()
  if b then
    local s = Flow.BatchNext(b, {
      now = ns.Clock(),
      tradeOpen = Service.TradeOpen(),
      tradeWith = Service.TradeCustomer(),
      payFirst = ns.settings.payFirst,
      skipWhisper = not ns.settings.whisperFirst,
    })
    s.batch = b
    return s, s.member or Customers.Active()
  end
  if Customers.Busy() then return { id = "busy", wait = true }, Customers.Active() end
  local c = Customers.Active()
  if not c then return { id = "none", wait = true }, nil end
  return Flow.Next(c, context(c)), c
end

local function portalSpell(c, step)
  local dest = (step and step.batch and step.batch.dest) or (c and c.dest)
  local portal = dest and ns.Spells.PortalFor(dest)
  return portal and portal.id
end

local function secureTarget(step, c)
  if step.id == "cast" then return portalSpell(c, step), nil end
  if step.id == "trade" and c and not unitFor(c) then return nil, "/targetexact " .. (c.fullName or c.name) end
  return nil, nil
end

local function armNext()
  local step, c = Helper.Step()
  local spell, macro = secureTarget(step, c)
  local key = (spell and ("s" .. spell)) or (macro and ("m" .. macro)) or "none"
  if nextButton.secureKey == key then return end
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
end

local function armCast()
  local step, c = Helper.Step()
  local spell = portalSpell(c, step)
  if castButton.spellId == spell then return end
  castButton.spellId = spell
  if spell then
    castButton:SetAttribute("type", "spell")
    castButton:SetAttribute("spell", spell)
  else
    castButton:SetAttribute("type", nil)
    castButton:SetAttribute("spell", nil)
  end
end

local function applySecure()
  Secure.Run("helper-next", armNext)
  Secure.Run("helper-cast", armCast)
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

local function tradeOrFill(c)
  if Service.TradeCustomer() == c and Flow.WantsSupplies(c) and not c.filled and not c.supplied then
    Service.Fill(c)
  else
    openTrade(c)
  end
end

local function finish(c)
  if activeBatch() then
    Customers.EndBatch()
    Customers.Next()
    return
  end
  Service.Done(c)
end

local ACTIONS = {
  whisper = function(c) Service.Whisper(c) end,
  invite = function(c) Service.Invite(c) end,
  trade = tradeOrFill,
  fill = function(c) Service.Fill(c) end,
  short = function(c) Service.Short(c) end,
  thank = function(c) Service.Thank(c) end,
  done = finish,
}

function Helper.Run(id, target)
  local c = target or Customers.Active()
  if not c then
    if id == "done" and activeBatch() then finish(nil) return end
    Customers.Next()
    return
  end
  local action = ACTIONS[id]
  if action then action(c) end
  ns.Changed()
end

local function onNextClick()
  local step, c = Helper.Step()
  if step.id == "none" then
    Customers.Next()
    return
  end
  if step.wait or step.id == "cast" then return end
  if InCombatLockdown() and nextButton.secureKey ~= "none" then return end
  Helper.Run(step.id, c)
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
  card.edge = card:CreateTexture(nil, "ARTWORK")
  card.edge:SetTexture(Theme.WHITE)
  card.edge:SetPoint("TOPLEFT")
  card.edge:SetPoint("BOTTOMLEFT")
  card.edge:SetWidth(2)
  card.icon = card:CreateTexture(nil, "ARTWORK")
  card.icon:SetSize(34, 34)
  card.icon:SetPoint("TOPLEFT", 10, -10)
  card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  card.pill = CreateFrame("Frame", nil, card)
  card.pill:SetHeight(16)
  card.pill:SetPoint("TOPRIGHT", -10, -10)
  card.pill.bg = Theme.Fill(card.pill, C.accentWash)
  Theme.Border(card.pill, C.border)
  card.status = Theme.Text(card.pill, 10, C.dim)
  card.status:SetPoint("CENTER")
  card.name = Theme.Text(card, 15, C.text, nil, true)
  card.name:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 10, 0)
  card.name:SetPoint("RIGHT", card.pill, "LEFT", -8, 0)
  card.request = CreateFrame("Button", nil, card)
  card.request:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -4)
  card.request:SetPoint("RIGHT", card, "RIGHT", -10, 0)
  card.request:SetHeight(14)
  card.request.text = Theme.Text(card.request, 12, C.accent)
  card.request.text:SetPoint("LEFT")
  card.request.text:SetPoint("RIGHT")
  card.request:SetScript("OnClick", function(self) pickDestination(self) end)
  card.quote = Theme.Text(card, 11, C.faint)
  card.quote:SetPoint("TOPLEFT", 10, -52)
  card.quote:SetPoint("TOPRIGHT", -10, -52)
  card.money = Theme.Text(card, 12, C.gold)
  card.money:SetPoint("TOPRIGHT", -10, -68)
  card.money:SetJustifyH("RIGHT")
  card.meta = Theme.Text(card, 11, C.dim)
  card.meta:SetPoint("TOPLEFT", 10, -68)
  card.meta:SetPoint("RIGHT", card.money, "LEFT", -8, 0)
  card.history = Theme.Text(card, 11, C.faint)
  card.history:SetPoint("TOPLEFT", 10, -84)
  card.history:SetPoint("TOPRIGHT", -10, -84)
  card.empty = Theme.Text(card, 12, C.dim)
  card.empty:SetPoint("CENTER")
  card.empty:SetText(L["No customers yet. Open the shop and wait for requests."])
  card.parts = { card.icon, card.name, card.pill, card.request, card.quote, card.meta, card.money, card.history,
    card.edge }
end

local function fillCard(c, step)
  if not c then
    card.empty:SetText(Customers.Busy() and L["Busy. New requests wait in the list."]
      or L["No customers yet. Open the shop and wait for requests."])
    card.empty:Show()
    for _, part in ipairs(card.parts) do part:Hide() end
    return
  end
  card.empty:Hide()
  for _, part in ipairs(card.parts) do part:Show() end
  local portal = c.dest and ns.Spells.PortalFor(c.dest)
  card.icon:SetTexture((portal and portal.icon) or KIND_ICON[c.kind] or KIND_ICON.mage)
  local name = c.name
  if step and step.batch then
    local index = 1
    for i, m in ipairs(step.batch.members) do if m == c then index = i end end
    name = string.format("%s  (%d/%d)", c.name, index, #step.batch.members)
  end
  card.name:SetText(name)
  card.name:SetTextColor(ns.ClassColor(c.class))
  card.edge:SetVertexColor(ns.ClassColor(c.class))
  local color = Theme.StatusColor(c.status)
  card.status:SetText(string.upper(L[c.status] or c.status))
  card.status:SetTextColor(unpack(color))
  card.pill.bg:SetVertexColor(color[1], color[2], color[3], 0.12)
  Theme.SetBorderColor(card.pill, { color[1], color[2], color[3], 0.45 })
  card.pill:SetWidth(math.max(40, (card.status:GetStringWidth() or 40) + 12))
  card.request.text:SetText(Helper.Describe(c))
  card.quote:SetText(c.text and ("\"" .. c.text .. "\"") or "")
  local meta = { c.place or "", age(ns.Clock() - c.seen) }
  local mine = ns.PlayerFaction()
  if c.faction and mine and c.faction ~= mine then meta[#meta + 1] = Theme.Colorize(L["other faction"], C.bad) end
  if c.note then meta[#meta + 1] = Theme.Colorize(c.note, C.warn) end
  card.meta:SetText(table.concat(meta, "  |  "))
  local due = Flow.Price(c, ns.settings.prices)
  local money = string.format(L["Due %s"], Money.Short(due))
  card.money:SetTextColor(unpack(C.gold))
  if (c.paid or 0) > 0 then
    money = string.format(L["Paid %s"], Money.Short(c.paid))
    card.money:SetTextColor(unpack(C.good))
    if (c.tip or 0) > 0 then money = money .. Theme.Colorize(" +" .. Money.Short(c.tip), C.good) end
    if (c.short or 0) > 0 then money = money .. Theme.Colorize(" -" .. Money.Short(c.short), C.bad) end
  elseif Service.TradeCustomer() == c then
    money = string.format(L["Offering %s of %s"], Money.Short(c.offered or 0), Money.Short(due))
  end
  card.money:SetText(money)
  local h = c.history
  if h and h.served > 0 then
    local text = string.format(L["Repeat customer: served %d, tipped %s"], h.served, Money.Short(h.tips))
    if h.note and h.note ~= "" then text = text .. "  |  " .. h.note end
    card.history:SetText(text)
  else
    card.history:SetText(L["First visit"])
  end
end

local function styleChip(b, label)
  b.bg = Theme.Fill(b, C.row)
  Theme.Border(b, C.border)
  b.label = Theme.Text(b, 11, C.text)
  b.label:SetPoint("CENTER")
  b.label:SetText(label)
end

local function buildSteps(parent)
  local labels = {
    whisper = L["Whisper"], invite = L["Invite"], cast = L["Cast"], trade = L["Trade"], thank = L["Thank"],
    done = L["Done"],
  }
  local width, gap = 49, 3
  for i, id in ipairs(STEP_IDS) do
    local b
    if id == "cast" then
      b = CreateFrame("Button", "ArcanaHelperCastButton", parent, "SecureActionButtonTemplate")
      Secure.Register(b)
      b:SetSize(width, 20)
      styleChip(b, labels[id])
      b.tip = L["Cast the portal for this customer"]
      b:SetScript("OnEnter", function(self)
        Theme.SetBorderColor(self, C.accent)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function(self)
        Theme.SetBorderColor(self, self.selected and C.accent or C.border)
        GameTooltip:Hide()
      end)
      castButton = b
    else
      b = W.Button(parent, labels[id], width, 20)
      b.label:SetFont(Theme.FONT, 11, "")
      b:SetScript("OnClick", function()
        local _, c = Helper.Step()
        Helper.Run(id, c)
      end)
    end
    b:SetPoint("TOPLEFT", 10 + (i - 1) * (width + gap), -194)
    b.check = b:CreateTexture(nil, "OVERLAY")
    b.check:SetTexture(Theme.WHITE)
    b.check:SetVertexColor(unpack(C.good))
    b.check:SetSize(4, 4)
    b.check:SetPoint("LEFT", 4, 0)
    b.check:Hide()
    stepButtons[id] = b
  end
  progress = CreateFrame("Frame", nil, parent)
  progress:SetPoint("TOPLEFT", 10, -216)
  progress:SetPoint("TOPRIGHT", -10, -216)
  progress:SetHeight(2)
  Theme.Fill(progress, C.row)
  progress.fill = progress:CreateTexture(nil, "ARTWORK")
  progress.fill:SetTexture(Theme.WHITE)
  progress.fill:SetVertexColor(unpack(C.accent))
  progress.fill:SetPoint("TOPLEFT")
  progress.fill:SetPoint("BOTTOMLEFT")
  progress.fill:SetWidth(1)
end

local function buildNext(parent)
  nextButton = CreateFrame("Button", "ArcanaNextButton", parent, "SecureActionButtonTemplate")
  Secure.Register(nextButton)
  nextButton:SetPoint("TOPLEFT", 10, -150)
  nextButton:SetPoint("TOPRIGHT", -10, -150)
  nextButton:SetHeight(36)
  nextButton.bg = Theme.Fill(nextButton, C.accentDim)
  Theme.Border(nextButton, C.accent)
  nextButton.cap = CreateFrame("Frame", nil, nextButton)
  nextButton.cap:SetSize(34, 18)
  nextButton.cap:SetPoint("RIGHT", -8, 0)
  nextButton.cap.bg = Theme.Fill(nextButton.cap, C.bg)
  nextButton.cap.bg:SetAlpha(0.25)
  Theme.Border(nextButton.cap, C.border)
  nextButton.key = Theme.Text(nextButton.cap, 10, C.dim)
  nextButton.key:SetPoint("CENTER")
  nextButton.label = Theme.Text(nextButton, 14, C.text, nil, true)
  nextButton.label:SetPoint("LEFT", 12, 0)
  nextButton.label:SetPoint("RIGHT", nextButton.cap, "LEFT", -8, 0)
  nextButton.label:SetJustifyH("LEFT")
  nextButton:HookScript("OnClick", onNextClick)
  nextButton:HookScript("OnEnter", function(self)
    if not current.wait then self.bg:SetVertexColor(unpack(C.accent)) end
  end)
  nextButton:HookScript("OnLeave", function(self)
    self.bg:SetVertexColor(unpack(current.wait and C.row or C.accentDim))
  end)
  nextButton:HookScript("OnMouseDown", function(self)
    if not current.wait then self.label:SetPoint("LEFT", 13, -1) end
  end)
  nextButton:HookScript("OnMouseUp", function(self) self.label:SetPoint("LEFT", 12, 0) end)
end

local function buildStrip(parent)
  strip = CreateFrame("Frame", nil, parent)
  strip:SetPoint("TOPLEFT", 10, -226)
  strip:SetPoint("TOPRIGHT", -10, -226)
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

local function buildOffer(parent)
  offer = W.Button(parent, "", 310, 22, "accent")
  offer:SetPoint("TOPLEFT", 10, -260)
  offer:SetPoint("TOPRIGHT", -10, -260)
  offer.tip = L["Invite everyone going to this city, cast one portal, then trade each of them."]
  offer:SetScript("OnClick", function(self)
    if Customers.Batch() then
      Customers.EndBatch()
    elseif self.group then
      Customers.StartBatch(self.group.dest, self.group.members)
    end
    Helper.Refresh()
  end)
  offer:Hide()
end

local function buildQueue(parent)
  queueRows = W.Rows(parent, 5, 20, function(row)
    row.name = Theme.Text(row, 12, C.text)
    row.name:SetPoint("LEFT", 8, 0)
    row.name:SetWidth(96)
    row.what = Theme.Text(row, 11, C.dim)
    row.what:SetPoint("LEFT", 110, 0)
    row.what:SetPoint("RIGHT", -50, 0)
    row.age = Theme.Text(row, 11, C.faint)
    row.age:SetPoint("RIGHT", -8, 0)
    row.age:SetJustifyH("RIGHT")
    row:SetScript("OnClick", function(self) if self.customer then Customers.SetActive(self.customer) end end)
  end)
end

local function refreshStrip(c)
  local portals = ns.Spells.Portals()
  local queued = {}
  for _, q in ipairs(Customers.All()) do
    if q.dest then queued[q.dest] = (queued[q.dest] or 0) + 1 end
  end
  local changed = #portals ~= (strip.count or -1)
  for i, b in ipairs(strip.buttons) do
    local spell = portals[i]
    if spell then
      b.icon:SetTexture(spell.icon)
      b.tipSpell = spell.id
      b.count:SetText(queued[spell.city.key] and tostring(queued[spell.city.key]) or "")
      Theme.SetBorderColor(b, (c and c.dest == spell.city.key) and C.accent or C.border)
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

local function refreshOffer()
  local b = activeBatch()
  if b then
    local city = Data.CITY[b.dest]
    offer:SetLabel(string.format(L["Batch to %s: %d left. Click to end."], city and city.name or b.dest,
      #b.members))
    offer.group = nil
    offer:Show()
    return true
  end
  if ns.Feature("batch") and not Customers.Busy() then
    local groups = Flow.Groups(Customers.All(), 2)
    local g = groups[1]
    if g then
      local city = Data.CITY[g.dest]
      offer:SetLabel(string.format(L["Batch: %d to %s"], math.min(#g.members, 4), city and city.name or g.dest))
      offer.group = g
      offer:Show()
      return true
    end
  end
  offer.group = nil
  offer:Hide()
  return false
end

local function refreshQueue(offerShown)
  local compact = ns.settings.helper.compact
  local sorted = Customers.Sorted()
  local active = Customers.Active()
  local shown = 0
  local skip = active and 1 or 0
  for i, row in ipairs(queueRows) do
    local c = sorted[i + skip]
    if c and not compact then
      shown = shown + 1
      row.customer = c
      row.name:SetText(c.name)
      row.name:SetTextColor(ns.ClassColor(c.class))
      row.what:SetText(Helper.Describe(c))
      row.age:SetText(age(ns.Clock() - c.seen))
      row.edge:SetVertexColor(unpack(Theme.StatusColor(c.status)))
      row.edge:Show()
      row:Show()
    else
      row.customer = nil
      row:Hide()
    end
  end
  local extra = offerShown and 30 or 0
  frame.queueTitle:ClearAllPoints()
  frame.queueTitle:SetPoint("TOPLEFT", 10, -260 - extra)
  frame.queueHolder:ClearAllPoints()
  frame.queueHolder:SetPoint("TOPLEFT", 10, -276 - extra)
  frame.queueHolder:SetPoint("TOPRIGHT", -10, -276 - extra)
  local height = BASE_HEIGHT + extra
  if not compact then height = height + 18 + shown * 22 + (shown > 0 and 6 or 0) end
  if not InCombatLockdown() then frame:SetHeight(height) end
  frame.queueTitle:SetShown(not compact)
  frame.queueTitle:SetText(string.format(L["Waiting (%d)"], math.max(0, Customers.Count() - skip)))
end

local function bindingText()
  local key = GetBindingKey and GetBindingKey("CLICK ArcanaNextButton:LeftButton")
  if not key and ns.settings.keys.next ~= "" then key = ns.settings.keys.next end
  return key
end

local function refreshTitle()
  local busy = Customers.Busy()
  busyButton:SetShown(ns.Feature("busy"))
  W.SetSelected(busyButton, busy)
  busyButton:SetLabel(busy and L["Busy"] or L["Busy?"])
  frame.title:SetText(busy and (L["Arcana"] .. "  " .. Theme.Colorize(L["BUSY"], C.warn)) or L["Arcana"])
  frame.bar.fill:SetVertexColor(unpack(busy and C.busy or C.panel))
  frame.mark:SetVertexColor(unpack(busy and C.warn or C.accent))
  local open = ns.settings.open
  frame.shop:SetLabel(open and L["Open"] or L["Closed"])
  frame.shop.label:SetTextColor(unpack(open and C.good or C.faint))
  frame.shop.bg:SetVertexColor(open and C.good[1] or C.row[1], open and C.good[2] or C.row[2],
    open and C.good[3] or C.row[3], open and 0.14 or 1)
end

function Helper.Refresh()
  if not frame then return end
  local step, c = Helper.Step()
  if step.batch and c and c ~= Customers.Active() then
    Customers.SetActive(c)
  end
  current = step
  applySecure()
  if not frame:IsShown() then return end
  fillCard(c, step)
  local label = L["step_" .. step.id] or step.id
  if step.id == "cast" and c then
    local dest = (step.batch and step.batch.dest) or c.dest
    if dest then
      label = string.format(L["Cast Portal: %s"], Data.CITY[dest].name)
      if step.batch then label = label .. string.format(L[" (%d)"], #step.batch.members) end
      if not ns.Spells.PortalFor(dest) then label = L["Portal not known"] end
    end
  elseif step.id == "pickdest" then
    label = L["Pick a destination above"]
  elseif step.id == "trade" and c and Flow.WantsSupplies(c) and not Flow.WantsPortal(c) then
    label = L["Open trade (or wait for theirs)"]
  elseif step.id == "done" and step.batch then
    label = L["Batch done, next customer"]
  end
  if InCombatLockdown() and (step.id == "cast" or step.id == "trade") then
    label = label .. L[" (after combat)"]
  end
  nextButton.label:SetText(label)
  local key = bindingText()
  nextButton.key:SetText(key or "")
  nextButton.cap:SetShown(key ~= nil)
  nextButton.bg:SetVertexColor(unpack(step.wait and C.row or C.accentDim))
  Theme.SetBorderColor(nextButton, step.wait and C.border or C.accent)
  nextButton.label:SetTextColor(unpack(step.wait and C.dim or C.text))
  local at = STEP_RANK[step.id] or 0
  for id, b in pairs(stepButtons) do
    if id ~= "cast" then b:SetEnabled(c ~= nil) end
    local rank = STEP_RANK[id] or 0
    local here = rank == at and c ~= nil
    W.SetSelected(b, here)
    b.label:SetTextColor(unpack(here and C.text or (rank < at and C.dim or C.faint)))
    b.check:SetShown(c ~= nil and rank < at)
  end
  progress.fill:SetWidth(math.max(1, 310 * math.max(0, at - 1) / (#STEP_IDS - 1)))
  refreshTitle()
  refreshStrip(c)
  refreshQueue(refreshOffer())
end

function Helper.ToggleBusy()
  if not ns.Feature("busy") then
    ns.Print(L["Busy mode is off. Turn it on in Settings > Features."])
    return
  end
  Customers.SetBusy(not Customers.Busy())
  ns.Print(Customers.Busy() and L["Busy. New buyers get your brb whisper once."] or L["Back. The queue moves again."])
end

function Helper.Build()
  frame = W.Window("ArcanaHelper", L["Arcana"], 330, BASE_HEIGHT, "helper")
  frame.close:SetScript("OnClick", function() Helper.SetShown(false) end)
  local shop = W.Button(frame.bar, L["Closed"], 56, 18)
  shop:SetPoint("RIGHT", frame.close, "LEFT", -6, 0)
  shop.tip = L["Open or close the shop. Nothing is tracked while it is closed."]
  shop:SetScript("OnClick", function() ns.UI.ToggleShop() end)
  frame.shop = shop
  busyButton = W.Button(frame.bar, L["Busy?"], 44, 18)
  busyButton:SetPoint("RIGHT", shop, "LEFT", -6, 0)
  busyButton.tip = L["Busy mode: hold the queue and whisper new buyers your brb message once."]
  busyButton:SetScript("OnClick", Helper.ToggleBusy)
  frame.busy = busyButton
  local nextCustomer = W.Button(frame.bar, L["Next"], 40, 18)
  nextCustomer:SetPoint("LEFT", frame.title, "RIGHT", 10, 0)
  nextCustomer.tip = L["Next customer"]
  nextCustomer:SetScript("OnClick", function() Customers.Next() end)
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
    GameTooltip:SetText(L["Queue, customers, services, earnings, log and settings"])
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
  buildOffer(frame)
  frame.offer = offer
  local holder = CreateFrame("Frame", nil, frame)
  holder:SetPoint("TOPLEFT", 10, -276)
  holder:SetPoint("TOPRIGHT", -10, -276)
  holder:SetHeight(120)
  frame.queueHolder = holder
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
