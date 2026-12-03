local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local C = Theme.C
local W = ns.Widgets
local Service = ns.Service

local function settingToggle(parent, label, path, key, after)
  return W.Toggle(parent, label, function() return path()[key] end, function(v)
    path()[key] = v
    if after then after(v) end
    ns.Changed()
  end)
end

local function stack(_, widgets, x, y, gap)
  for i, w in ipairs(widgets) do
    w:SetPoint("TOPLEFT", x, y - (i - 1) * (gap or 24))
  end
end

local function general(page)
  local s = function() return ns.settings end
  local listen = function() return ns.settings.listen end
  local head1 = W.Header(page, L["Listen to"])
  head1:SetPoint("TOPLEFT", 0, 0)
  local listenToggles = {
    settingToggle(page, L["Trade channel"], listen, "trade"),
    settingToggle(page, L["General channel"], listen, "general"),
    settingToggle(page, L["LookingForGroup channel"], listen, "lfg"),
    settingToggle(page, L["Say"], listen, "say"),
    settingToggle(page, L["Yell"], listen, "yell"),
    settingToggle(page, L["Whispers"], listen, "whisper"),
    settingToggle(page, L["Guild"], listen, "guild"),
  }
  stack(page, listenToggles, 0, -18, 22)
  local head2 = W.Header(page, L["Selling"])
  head2:SetPoint("TOPLEFT", 0, -180)
  local sell = {
    settingToggle(page, L["Whisper before inviting"], s, "whisperFirst"),
    settingToggle(page, L["Take payment before the portal"], s, "payFirst"),
    settingToggle(page, L["Add whisper requests to the queue"], s, "autoAddWhispers"),
    settingToggle(page, L["Sound on new customer"], s, "sound"),
    settingToggle(page, L["Advertise water and food"], function() return ns.settings.ads end, "supplies"),
  }
  stack(page, sell, 0, -198, 22)

  local right = CreateFrame("Frame", nil, page)
  right:SetPoint("TOPRIGHT")
  right:SetSize(240, 360)
  local sliders = {
    W.Slider(right, L["Re-add cooldown (min)"], 1, 60, 1, function() return ns.settings.cooldown end,
      function(v) ns.settings.cooldown = v end),
    W.Slider(right, L["Drop stale requests after (min)"], 2, 60, 1, function() return ns.settings.expire end,
      function(v) ns.settings.expire = v end),
    W.Slider(right, L["Seconds between ads"], 30, 600, 10, function() return ns.settings.ads.interval end,
      function(v) ns.settings.ads.interval = v end),
    W.Slider(right, L["Split stack size"], 1, 19, 1, function() return ns.settings.stackSize end,
      function(v) ns.settings.stackSize = v end),
    W.Slider(right, L["Drink reminder below mana %"], 0, 90, 5, function() return ns.settings.drink.percent end,
      function(v) ns.settings.drink.percent = v end),
  }
  stack(right, sliders, 0, 0, 42)
  local channelLabel = Theme.Text(right, 12, C.text)
  channelLabel:SetPoint("TOPLEFT", 0, -214)
  channelLabel:SetText(L["Post ads in"])
  local channel = W.Button(right, "", 120, 20)
  channel:SetPoint("TOPRIGHT", 0, -210)
  local channels = { { text = L["Trade"], value = "trade" }, { text = L["General"], value = "general" },
    { text = L["Say"], value = "say" }, { text = L["Yell"], value = "yell" } }
  channel:SetScript("OnClick", function(self)
    W.Menu(self, channels, function(v)
      ns.settings.ads.channel = v
      page:Refresh()
    end)
  end)
  local adLabel = Theme.Text(right, 12, C.text)
  adLabel:SetPoint("TOPLEFT", 0, -242)
  adLabel:SetText(L["Custom ads, one per line"])
  local ads = W.Edit(right, 240, function(text) ns.settings.ads.lines = text end, true, 80)
  ads:SetPoint("TOPLEFT", 0, -258)

  function page:Refresh()
    for _, t in ipairs(listenToggles) do t:Refresh() end
    for _, t in ipairs(sell) do t:Refresh() end
    for _, sl in ipairs(sliders) do sl:Refresh() end
    for _, item in ipairs(channels) do
      if item.value == ns.settings.ads.channel then channel:SetLabel(item.text) end
    end
    if not ads.edit:HasFocus() then ads.edit:SetText(ns.settings.ads.lines or "") end
  end
end

local function looks(page)
  local helper = function() return ns.settings.helper end
  local window = function() return ns.settings.window end
  local head = W.Header(page, L["Windows"])
  head:SetPoint("TOPLEFT")
  local toggles = {
    settingToggle(page, L["Compact helper (hide the waiting list)"], helper, "compact"),
    settingToggle(page, L["Lock helper"], helper, "locked", function() ns.Helper.ApplyLook() end),
    settingToggle(page, L["Lock main window"], window, "locked", function() ns.UI.ApplyLook() end),
    settingToggle(page, L["Drink reminder"], function() return ns.settings.drink end, "enabled"),
    settingToggle(page, L["Reagent restock at vendors"], function() return ns.settings.restock end, "enabled"),
    W.Toggle(page, L["Minimap button"], function() return not ns.settings.minimap.hide end, function(v)
      ns.settings.minimap.hide = not v
      ns.Toolkit.ApplyMinimap()
    end),
  }
  stack(page, toggles, 0, -18, 22)
  local right = CreateFrame("Frame", nil, page)
  right:SetPoint("TOPRIGHT")
  right:SetSize(240, 200)
  local pct = function(v) return math.floor(v * 100 + 0.5) .. "%" end
  local sliders = {
    W.Slider(right, L["Helper scale"], 0.6, 1.6, 0.05, function() return ns.settings.helper.scale end,
      function(v) ns.settings.helper.scale = v ns.Helper.ApplyLook() end, pct),
    W.Slider(right, L["Helper opacity"], 0.3, 1, 0.05, function() return ns.settings.helper.alpha end,
      function(v) ns.settings.helper.alpha = v ns.Helper.ApplyLook() end, pct),
    W.Slider(right, L["Main window scale"], 0.6, 1.6, 0.05, function() return ns.settings.window.scale end,
      function(v) ns.settings.window.scale = v ns.UI.ApplyLook() end, pct),
    W.Slider(right, L["Main window opacity"], 0.3, 1, 0.05, function() return ns.settings.window.alpha end,
      function(v) ns.settings.window.alpha = v ns.UI.ApplyLook() end, pct),
  }
  stack(right, sliders, 0, 0, 42)
  local keys = Theme.Text(page, 11, C.dim)
  keys:SetPoint("TOPLEFT", 0, -180)
  keys:SetPoint("RIGHT", page, "RIGHT", 0, 0)
  keys:SetWordWrap(true)
  keys:SetJustifyV("TOP")
  keys:SetText(L.help_keys)
  function page:Refresh()
    for _, t in ipairs(toggles) do t:Refresh() end
    for _, sl in ipairs(sliders) do sl:Refresh() end
  end
end

local function messages(page)
  local keys = { "quote", "ask", "supply", "mage", "short", "thanks", "ad", "adSupplies", "queue", "price", "busy" }
  local labels = {
    quote = L["Portal offer"], ask = L["Ask destination"], supply = L["Water and food offer"],
    mage = L["General offer"], short = L["Short payment"], thanks = L["Thanks"], ad = L["Portal ad"],
    adSupplies = L["Water and food ad"], queue = L["Queue position reply"], price = L["Price reply"],
    busy = L["Busy reply"],
  }
  local selected = "quote"
  local picker = W.Button(page, "", 200, 20)
  picker:SetPoint("TOPLEFT")
  local items = {}
  for _, key in ipairs(keys) do items[#items + 1] = { text = labels[key], value = key } end
  local box = W.Edit(page, 596, function(text)
    local default = L[Service.TEMPLATES[selected]] or Service.TEMPLATES[selected]
    if text == "" or text == default then
      ns.settings.whispers[selected] = nil
    else
      ns.settings.whispers[selected] = text
    end
  end, true, 120)
  box:SetPoint("TOPLEFT", 0, -28)
  local help = Theme.Text(page, 11, C.dim)
  help:SetPoint("TOPLEFT", 0, -156)
  help:SetPoint("RIGHT", page, "RIGHT", 0, 0)
  help:SetWordWrap(true)
  help:SetJustifyV("TOP")
  help:SetText(L.help_messages)
  local preview = Theme.Text(page, 12, C.text)
  preview:SetPoint("TOPLEFT", 0, -196)
  preview:SetPoint("RIGHT", page, "RIGHT", 0, 0)
  preview:SetWordWrap(true)
  preview:SetJustifyV("TOP")
  local reset = W.Button(page, L["Restore default"], 120, 20)
  reset:SetPoint("TOPRIGHT")
  reset:SetScript("OnClick", function()
    ns.settings.whispers[selected] = nil
    page:Refresh()
  end)
  picker:SetScript("OnClick", function(self)
    W.Menu(self, items, function(v)
      selected = v
      page:Refresh()
    end)
  end)
  function page:Refresh()
    picker:SetLabel(labels[selected])
    if not box.edit:HasFocus() then box.edit:SetText(Service.Template(selected)) end
    local sample = { name = "Mira", kind = "portal", dest = "orgrimmar", water = 1, food = 0, paid = 2000 }
    preview:SetText(L["Preview: "] .. Service.Render(selected, sample, { position = 3, wait = L["about 2 min"] }))
  end
end

local function keywords(page)
  local kinds = { "portal", "water", "food", "buy", "sell", "ignore" }
  local labels = {
    portal = L["Extra portal words"], water = L["Extra water words"], food = L["Extra food words"],
    buy = L["Extra buying words"], sell = L["Extra seller words (skip these lines)"],
    ignore = L["Ignore lines containing (comma separated phrases)"],
  }
  local boxes = {}
  for i, kind in ipairs(kinds) do
    local label = Theme.Text(page, 12, C.text)
    label:SetPoint("TOPLEFT", 0, -(i - 1) * 46)
    label:SetText(labels[kind])
    local box = W.Edit(page, 596, function(text)
      ns.settings.keywords[kind] = text
      ns.Customers.RebuildParser()
    end)
    box:SetPoint("TOPLEFT", 0, -(i - 1) * 46 - 16)
    boxes[kind] = box
  end
  local help = Theme.Text(page, 11, C.dim)
  help:SetPoint("TOPLEFT", 0, -280)
  help:SetPoint("RIGHT", page, "RIGHT", 0, 0)
  help:SetWordWrap(true)
  help:SetJustifyV("TOP")
  help:SetText(L.help_keywords)
  local blockedLabel = Theme.Text(page, 11, C.dim)
  blockedLabel:SetPoint("BOTTOMLEFT")
  blockedLabel:SetPoint("RIGHT", page, "RIGHT", 0, 0)
  blockedLabel:SetWordWrap(true)
  function page:Refresh()
    for kind, box in pairs(boxes) do
      if not box.edit:HasFocus() then box.edit:SetText(ns.settings.keywords[kind] or "") end
    end
    local names = {}
    for _, entry in pairs(ns.db.blocked) do names[#names + 1] = entry.name end
    table.sort(names)
    blockedLabel:SetText(L["Blocked: "] .. (#names > 0 and table.concat(names, ", ") or L["nobody"])
      .. L["  (/arcana unblock Name)"])
  end
end

local FEATURE_TEXT = {
  customers = { L["Customers tab"], L["Buyer history with notes, sorting, search and block buttons."] },
  options = { L["Options entry"], L["Adds Arcana to Esc > Options > AddOns. Turning it off applies after /reload."] },
  export = { L["Earnings export"], L["CSV copy box on the Earnings tab."] },
  queueReply = { L["Queue position replies"], L["Whispers new buyers their place in line once. Sends messages."] },
  priceReply = { L["Price replies"], L["Answers whispers asking for the price with your price list. Sends messages."] },
  busy = { L["Busy mode"], L["Helper button and key that hold the queue and whisper a brb once. Sends messages."] },
  batch = { L["Group portals"], L["Offers one portal for 2 or more buyers going to the same city."] },
  sync = { L["Mage sync"], L["Tells other Arcana mages in your guild or group who you took, so they skip them."] },
  log = { L["Message log"], L["Keeps the last 300 customer whispers and chat lines."] },
  mana = { L["Mana reminders"], L["Evocation and mana gem alerts while the shop is open."] },
}

local function features(page)
  local rows = {}
  for i, f in ipairs(ns.FEATURES) do
    local text = FEATURE_TEXT[f.key]
    local toggle = W.Toggle(page, text[1], function() return ns.settings.features[f.key] end, function(v)
      ns.settings.features[f.key] = v
      ns.Fire("ARCANA_FEATURE", f.key, v)
    end)
    toggle:SetPoint("TOPLEFT", 0, -(i - 1) * 33)
    local desc = Theme.Text(page, 11, C.dim)
    desc:SetPoint("TOPLEFT", 36, -(i - 1) * 33 - 18)
    desc:SetPoint("RIGHT", page, "RIGHT", -130, 0)
    desc:SetText(text[2])
    toggle.desc = desc
    rows[f.key] = toggle
  end
  local channels = { { text = L["Sync: guild"], value = "guild" }, { text = L["Sync: group"], value = "party" } }
  local channel = W.Button(page, "", 120, 20)
  channel:SetPoint("TOPRIGHT", 0, -7 * 33)
  channel:SetScript("OnClick", function(self)
    W.Menu(self, channels, function(v)
      ns.settings.sync.channel = v
      page:Refresh()
    end)
  end)
  local cooldownLabels = { 2, 5, 10, 30 }
  local cooldownItems = {}
  for _, m in ipairs(cooldownLabels) do
    cooldownItems[#cooldownItems + 1] = { text = string.format(L["Repeat after %d min"], m), value = m }
  end
  local cooldown = W.Button(page, "", 120, 20)
  cooldown:SetPoint("TOPRIGHT", 0, -3 * 33)
  cooldown.tip = L["Never whisper the same person twice within this time."]
  cooldown:SetScript("OnClick", function(self)
    W.Menu(self, cooldownItems, function(v)
      ns.settings.replies.cooldown = v
      page:Refresh()
    end)
  end)
  local note = Theme.Text(page, 11, C.faint)
  note:SetPoint("BOTTOMLEFT")
  note:SetPoint("RIGHT", page, "RIGHT", 0, 0)
  note:SetWordWrap(true)
  note:SetText(L["Auto whispers go out at most one per second. Invites, casts, trades and ads still need your click."])
  function page:Refresh()
    for _, t in pairs(rows) do t:Refresh() end
    for _, item in ipairs(channels) do
      if item.value == ns.settings.sync.channel then channel:SetLabel(item.text) end
    end
    cooldown:SetLabel(string.format(L["Repeat after %d min"], ns.settings.replies.cooldown))
  end
  page.toggles = rows
end

function ns.Pages.Settings(page)
  local sections = {
    { key = "general", label = L["General"], build = general },
    { key = "features", label = L["Features"], build = features },
    { key = "looks", label = L["Windows"], build = looks },
    { key = "messages", label = L["Messages"], build = messages },
    { key = "keywords", label = L["Keywords"], build = keywords },
  }
  local subs, buttons = {}, {}
  local active = "general"
  local function select(key)
    active = key
    for k, sub in pairs(subs) do sub:SetShown(k == key) end
    for k, b in pairs(buttons) do
      b.label:SetTextColor(unpack(k == key and C.text or C.dim))
      b.line:SetShown(k == key)
    end
    if subs[key].Refresh then subs[key]:Refresh() end
  end
  for i, section in ipairs(sections) do
    local b = CreateFrame("Button", nil, page)
    b:SetSize(90, 18)
    b:SetPoint("TOPLEFT", (i - 1) * 92, 0)
    b.label = Theme.Text(b, 12, C.dim)
    b.label:SetPoint("LEFT")
    b.label:SetText(section.label)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetTexture(Theme.WHITE)
    b.line:SetVertexColor(unpack(C.accent))
    b.line:SetPoint("BOTTOMLEFT", 0, -2)
    b.line:SetPoint("BOTTOMRIGHT", -20, -2)
    b.line:SetHeight(2)
    b.line:Hide()
    b:SetScript("OnClick", function() select(section.key) end)
    b:SetScript("OnEnter", function(self) self.label:SetTextColor(unpack(C.text)) end)
    b:SetScript("OnLeave", function(self) if active ~= section.key then self.label:SetTextColor(unpack(C.dim)) end end)
    buttons[section.key] = b
    local sub = CreateFrame("Frame", nil, page)
    sub:SetPoint("TOPLEFT", 0, -28)
    sub:SetPoint("BOTTOMRIGHT")
    sub:Hide()
    section.build(sub)
    subs[section.key] = sub
  end
  function page:Refresh()
    select(active)
  end
  page.Select = function(_, key) select(key) end
  page.subs = subs
  page.sections = sections
end
