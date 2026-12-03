local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local C = Theme.C
local W = ns.Widgets
local Data = ns.Data
local Customers = ns.Customers
local Service = ns.Service

local ROWS = 13

local function age(seconds)
  seconds = math.max(0, math.floor(seconds))
  if seconds < 60 then return seconds .. "s" end
  return math.floor(seconds / 60) .. "m"
end

local function kindText(c)
  if c.kind == "portal" then return L["Portal"] end
  if c.kind == "water" then return (c.food or 0) > 0 and L["Water + food"] or L["Water"] end
  if c.kind == "food" then return L["Food"] end
  return L["Mage"]
end

function ns.Pages.Queue(page)
  local head = CreateFrame("Frame", nil, page)
  head:SetPoint("TOPLEFT")
  head:SetPoint("TOPRIGHT")
  head:SetHeight(18)
  local columns = {
    { L["Name"], 8 }, { L["Wants"], 128 }, { L["Where to"], 218 }, { L["Where"], 318 }, { L["Status"], 418 },
    { L["Age"], 488 },
  }
  for _, col in ipairs(columns) do
    local fs = W.Header(head, col[1])
    fs:SetPoint("LEFT", col[2], 0)
  end
  local list = CreateFrame("Frame", nil, page)
  list:SetPoint("TOPLEFT", 0, -22)
  list:SetPoint("TOPRIGHT", 0, -22)
  list:SetHeight(ROWS * 24)
  local rows = W.Rows(list, ROWS, 22, function(row)
    row.name = Theme.Text(row, 12, C.text)
    row.name:SetPoint("LEFT", 8, 0)
    row.name:SetWidth(116)
    row.kind = Theme.Text(row, 12, C.dim)
    row.kind:SetPoint("LEFT", 128, 0)
    row.dest = Theme.Text(row, 12, C.text)
    row.dest:SetPoint("LEFT", 218, 0)
    row.dest:SetWidth(96)
    row.place = Theme.Text(row, 11, C.dim)
    row.place:SetPoint("LEFT", 318, 0)
    row.place:SetWidth(96)
    row.status = Theme.Text(row, 11, C.dim)
    row.status:SetPoint("LEFT", 418, 0)
    row.age = Theme.Text(row, 11, C.faint)
    row.age:SetPoint("LEFT", 488, 0)
    row.whisper = W.Button(row, "W", 20, 18)
    row.whisper:SetPoint("RIGHT", -48, 0)
    row.whisper.tip = L["Whisper the offer"]
    row.invite = W.Button(row, "I", 20, 18)
    row.invite:SetPoint("RIGHT", -26, 0)
    row.invite.tip = L["Invite"]
    row.drop = W.Button(row, "x", 20, 18)
    row.drop:SetPoint("RIGHT", -4, 0)
    row.drop.tip = L["Remove. Shift-click to block."]
    row.whisper:SetScript("OnClick", function() if row.customer then Service.Whisper(row.customer) end end)
    row.invite:SetScript("OnClick", function() if row.customer then Service.Invite(row.customer) end end)
    row.drop:SetScript("OnClick", function()
      if not row.customer then return end
      if IsShiftKeyDown() then
        Customers.Block(row.customer.name)
      else
        Customers.Remove(row.customer)
      end
    end)
    row:SetScript("OnClick", function()
      if row.customer then
        Customers.SetActive(row.customer)
        ns.Helper.SetShown(true)
      end
    end)
    row:HookScript("OnEnter", function()
      if not row.customer or not row.customer.text then return end
      GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
      GameTooltip:SetText(row.customer.name, 1, 1, 1)
      GameTooltip:AddLine(row.customer.text, 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
    end)
    row:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end)
  local empty = Theme.Text(page, 12, C.dim)
  empty:SetPoint("TOP", list, "TOP", 0, -60)
  local foot = CreateFrame("Frame", nil, page)
  foot:SetPoint("BOTTOMLEFT")
  foot:SetPoint("BOTTOMRIGHT")
  foot:SetHeight(24)
  local shop = W.Button(foot, L["Open shop"], 100, 22, "accent")
  shop:SetPoint("LEFT")
  shop:SetScript("OnClick", function() ns.UI.ToggleShop() end)
  local ad = W.Button(foot, L["Post ad"], 90, 22)
  ad:SetPoint("LEFT", shop, "RIGHT", 6, 0)
  ad:SetScript("OnClick", function() Service.PostAd() end)
  local helper = W.Button(foot, L["Helper"], 80, 22)
  helper:SetPoint("LEFT", ad, "RIGHT", 6, 0)
  helper:SetScript("OnClick", function() ns.Helper.Toggle() end)
  local clear = W.Button(foot, L["Clear"], 70, 22)
  clear:SetPoint("LEFT", helper, "RIGHT", 6, 0)
  clear:SetScript("OnClick", function() Customers.Clear() end)
  local info = Theme.Text(foot, 11, C.dim)
  info:SetPoint("RIGHT")
  info:SetJustifyH("RIGHT")

  function page:Refresh()
    local sorted = Customers.Sorted()
    local active = Customers.Active()
    local mine = ns.PlayerFaction()
    for i, row in ipairs(rows) do
      local c = sorted[i]
      row.customer = c
      if c then
        row.name:SetText(c.name)
        row.name:SetTextColor(ns.ClassColor(c.class))
        row.kind:SetText(kindText(c))
        local city = c.dest and Data.CITY[c.dest]
        row.dest:SetText(city and city.name or (c.kind == "portal" and "?" or ""))
        local place = c.place or ""
        if c.faction and mine and c.faction ~= mine then place = Theme.Colorize(L["other faction"], C.bad) end
        row.place:SetText(place)
        row.status:SetText(L[c.status] or c.status)
        row.status:SetTextColor(unpack(Theme.StatusColor(c.status)))
        row.age:SetText(age(ns.Clock() - c.seen))
        row.edge:SetShown(c == active)
        row.edge:SetVertexColor(unpack(C.accent))
        row:Show()
      else
        row:Hide()
      end
    end
    if #sorted == 0 then
      empty:SetText(ns.settings.open and L["Listening to chat. Requests show up here."]
        or L["The shop is closed. Open it to start finding customers."])
      empty:Show()
    else
      empty:Hide()
    end
    shop:SetLabel(ns.settings.open and L["Close shop"] or L["Open shop"])
    local wait = Service.AdReadyIn()
    ad:SetLabel(wait > 0 and string.format(L["Ad in %ds"], math.ceil(wait)) or L["Post ad"])
    info:SetText(string.format(L["%d waiting  |  %d blocked"], #sorted, (function()
      local n = 0
      for _ in pairs(ns.db.blocked) do n = n + 1 end
      return n
    end)()))
  end
end
