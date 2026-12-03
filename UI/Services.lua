local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local C = Theme.C
local W = ns.Widgets
local Data = ns.Data
local Money = ns.Money
local Secure = ns.Secure
local Service = ns.Service

local function section(page, text, y)
  local fs = W.Header(page, text)
  fs:SetPoint("TOPLEFT", 0, y)
  return fs
end

local function spellRow(page, prefix, count, y)
  local buttons = {}
  for i = 1, count do
    local b = W.IconButton(page, 34, true, prefix .. i)
    b:SetPoint("TOPLEFT", (i - 1) * 44, y)
    b:Hide()
    buttons[i] = b
  end
  return buttons
end

local function bind(buttons, spells, label, counter)
  local shown = 0
  for i, b in ipairs(buttons) do
    local spell = spells[i]
    if spell then
      shown = shown + 1
      b.icon:SetTexture(spell.icon)
      b.tipSpell = spell.id
      b.label:SetText(label and label(spell) or "")
      b.count:SetText(counter and counter(spell) or "")
      if b.spellId ~= spell.id then
        b.spellId = spell.id
        Secure.SetSpell(b, spell.id)
      end
    end
  end
  if buttons.shown ~= shown then
    Secure.Run(tostring(buttons), function()
      buttons.shown = shown
      for i, b in ipairs(buttons) do b:SetShown(spells[i] ~= nil) end
    end)
  end
end

local function priceEdit(page, label, key, x, y, labelWidth)
  local box = W.Edit(page, 80, function(text)
    local value = Money.Parse(text)
    if value then ns.settings.prices[key] = value end
    ns.Changed()
  end)
  box:SetPoint("TOPLEFT", x + (labelWidth or 70), y + 4)
  local fs = Theme.Text(page, 12, C.dim)
  fs:SetPoint("LEFT", page, "LEFT", x, 0)
  fs:SetPoint("TOP", box, "TOP", 0, -5)
  fs:SetText(label)
  box.label = fs
  return box
end

local function destEdit(page, x, y)
  local fs = Theme.Text(page, 12, C.dim)
  local box = W.Edit(page, 56, function(text)
    local key = page.destKeys and page.destKeys[fs]
    if not key then return end
    local value = Money.Parse(text)
    if value and value > 0 then
      ns.settings.prices.dest[key] = value
    else
      ns.settings.prices.dest[key] = nil
    end
    ns.Changed()
  end)
  box:SetPoint("TOPLEFT", x + 40, y + 4)
  fs:SetPoint("LEFT", page, "LEFT", x, 0)
  fs:SetPoint("TOP", box, "TOP", 0, -5)
  fs:SetWidth(38)
  box.label = fs
  return box
end

function ns.Pages.Services(page)
  section(page, L["Portals"], 0)
  local portals = spellRow(page, "ArcanaPortal", 7, -16)
  section(page, L["Teleports"], -74)
  local teleports = spellRow(page, "ArcanaTeleport", 7, -90)
  section(page, L["Conjure and buffs"], -148)
  local utility = spellRow(page, "ArcanaUtility", 7, -164)

  local right = CreateFrame("Frame", nil, page)
  right:SetPoint("TOPRIGHT")
  right:SetSize(250, 340)
  local priceHead = W.Header(right, L["Prices"])
  priceHead:SetPoint("TOPLEFT")
  local prices = {
    priceEdit(right, L["Portal"], "portal", 0, -22),
    priceEdit(right, L["Water"], "water", 0, -50),
    priceEdit(right, L["Food"], "food", 0, -78),
    priceEdit(right, L["Minimum tip"], "supplyMin", 0, -106, 90),
  }
  prices[4].tip = L["Smallest amount a food or water order costs, even when it is priced at 0."]
  local per = Theme.Text(right, 11, C.faint)
  per:SetPoint("TOPLEFT", 0, -132)
  per:SetPoint("RIGHT", right, "RIGHT", 0, 0)
  per:SetText(L["Water and food per stack of 20. Minimum applies to food and water."])

  local reagentHead = W.Header(right, L["Reagents"])
  reagentHead:SetPoint("TOPLEFT", 0, -154)
  local reagentLines = {}
  for i, reagent in ipairs(Data.REAGENTS) do
    local fs = Theme.Text(right, 12, C.text)
    fs:SetPoint("TOPLEFT", 0, -154 - i * 18)
    fs:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    reagentLines[i] = { fs = fs, reagent = reagent }
  end

  local stockHead = W.Header(right, L["Conjured stock"])
  stockHead:SetPoint("TOPLEFT", 0, -246)
  local stock = Theme.Text(right, 12, C.text)
  stock:SetPoint("TOPLEFT", 0, -264)
  stock:SetPoint("RIGHT", right, "RIGHT", 0, 0)
  stock:SetWordWrap(true)
  stock:SetJustifyV("TOP")

  section(page, L["Portal price by city (blank uses the portal price)"], -232)
  local dests = {}
  for i = 1, 6 do
    local col, line = (i - 1) % 3, math.floor((i - 1) / 3)
    local box = destEdit(page, col * 108, -252 - line * 30)
    box:Hide()
    box.label:Hide()
    dests[i] = box
  end
  page.destKeys = {}

  local foot = CreateFrame("Frame", nil, page)
  foot:SetPoint("BOTTOMLEFT")
  foot:SetPoint("BOTTOMRIGHT")
  foot:SetHeight(24)
  local splitWater = W.Button(foot, L["Split water"], 100, 22)
  splitWater:SetPoint("LEFT")
  splitWater.tip = L["Split a water stack into your free bag slot (size set in Settings)."]
  splitWater:SetScript("OnClick", function() Service.Split("water") end)
  local splitFood = W.Button(foot, L["Split food"], 100, 22)
  splitFood:SetPoint("LEFT", splitWater, "RIGHT", 6, 0)
  splitFood:SetScript("OnClick", function() Service.Split("food") end)
  local note = Theme.Text(foot, 11, C.faint)
  note:SetPoint("RIGHT")
  note:SetJustifyH("RIGHT")
  note:SetText(L["Click a spell to cast it. Changes wait until combat ends."])

  function page:Refresh()
    local runes = ns.ItemCount(Data.RUNE_PORTALS)
    bind(portals, ns.Spells.Portals(), function(s) return s.city.short end, function() return tostring(runes) end)
    local tele = ns.ItemCount(Data.RUNE_TELEPORT)
    bind(teleports, ns.Spells.Teleports(), function(s) return s.city.short end, function() return tostring(tele) end)
    local util = {}
    local labels = { water = L["Water"], food = L["Food"], gem = L["Gem"], intellect = L["AI"],
      brilliance = L["AB"], slowfall = L["Fall"], decurse = L["Curse"] }
    for _, key in ipairs({ "water", "food", "gem" }) do
      local s = ns.Spells.Conjure(key)
      if s then
        s.short = labels[key]
        util[#util + 1] = s
      end
    end
    for _, key in ipairs({ "intellect", "brilliance", "slowfall", "decurse" }) do
      local s = ns.Spells.Buff(key)
      if s then
        s.short = labels[key]
        util[#util + 1] = s
      end
    end
    bind(utility, util, function(s) return s.short end, function(s)
      if s.entry and s.entry.item then
        local n = ns.ItemCount(s.entry.item)
        return n > 0 and tostring(n) or ""
      end
      return ""
    end)
    for i, key in ipairs({ "portal", "water", "food", "supplyMin" }) do
      if not prices[i].edit:HasFocus() then prices[i].edit:SetText(Money.Short(ns.settings.prices[key] or 0)) end
    end
    local cities = {}
    for _, spell in ipairs(ns.Spells.Portals()) do cities[#cities + 1] = spell.city end
    if #cities == 0 then cities = Data.CitiesFor(ns.PlayerFaction() or "Alliance") end
    local shown = 0
    for _, city in ipairs(cities) do
      if city.portal and shown < #dests then
        shown = shown + 1
        local box = dests[shown]
        page.destKeys[box.label] = city.key
        box.label:SetText(city.short)
        box.label:Show()
        box:Show()
        local own = ns.settings.prices.dest[city.key]
        if not box.edit:HasFocus() then box.edit:SetText(own and Money.Short(own) or "") end
      end
    end
    for i = shown + 1, #dests do
      dests[i]:Hide()
      dests[i].label:Hide()
    end
    for _, line in ipairs(reagentLines) do
      local n = ns.ItemCount(line.reagent.item)
      local color = n == 0 and C.bad or (n < line.reagent.target / 2 and C.warn or C.text)
      line.fs:SetText(string.format("%s  %s", Theme.Colorize(n, color), ns.ItemName(line.reagent.item)
        or line.reagent.name))
    end
    local parts = {}
    for _, item in ipairs(Service.ConjuredStock()) do
      parts[#parts + 1] = string.format("%s %s", Theme.Colorize(item.count, C.accent), item.entry.name)
    end
    stock:SetText(#parts > 0 and table.concat(parts, "   ") or L["No conjured items in your bags."])
  end
end
