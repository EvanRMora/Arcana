local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local C = Theme.C
local W = ns.Widgets
local Data = ns.Data
local Money = ns.Money
local Session = ns.Session

local RANGES = { "session", "today", "week", "all" }
local RANGE_LABEL = { session = "Session", today = "Today", week = "7 days", all = "All time" }
local DAYS = 14

local function stat(parent, label, x, y)
  local head = Theme.Text(parent, 11, C.dim)
  head:SetPoint("TOPLEFT", x, y)
  head:SetText(label)
  local value = Theme.Text(parent, 18, C.text, nil, true)
  value:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -3)
  return value
end

function ns.Pages.Earnings(page)
  local range = "today"
  local rangeButtons = {}
  for i, key in ipairs(RANGES) do
    local b = W.Button(page, L[RANGE_LABEL[key]], 80, 20)
    b:SetPoint("TOPLEFT", (i - 1) * 86, 0)
    b:SetScript("OnClick", function()
      range = key
      page:Refresh()
    end)
    rangeButtons[key] = b
  end

  local total = stat(page, L["Earned"], 0, -34)
  local tips = stat(page, L["Tips"], 120, -34)
  local customers = stat(page, L["Customers"], 240, -34)
  local avg = stat(page, L["Average tip"], 360, -34)
  local perHour = stat(page, L["Gold per hour"], 480, -34)

  local exportBox
  local export = W.Button(page, L["Export CSV"], 90, 20)
  export:SetPoint("TOPRIGHT")
  export.tip = L["Copy the sales in this range as CSV."]
  export:SetScript("OnClick", function()
    exportBox = exportBox or W.CopyBox("ArcanaExport", L["Earnings CSV"])
    local from, to = Session.Range(range)
    local text, rows = ns.ledger:CSV(from, to, nil, function(v) return string.format("%.4f", v / 10000) end)
    exportBox.title:SetText(string.format(L["Earnings CSV: %s, %d sales"], L[RANGE_LABEL[range]], rows))
    exportBox.hint:SetText(L["Press Ctrl+C to copy, then Esc. Money is in gold."])
    exportBox:Show()
    exportBox:SetContent(text)
  end)
  page.export = export

  local chart = Theme.Panel(page, C.panel)
  chart:SetPoint("TOPLEFT", 0, -84)
  chart:SetPoint("TOPRIGHT", 0, -84)
  chart:SetHeight(120)
  local chartTitle = W.Header(chart, string.format(L["Last %d days"], DAYS))
  chartTitle:SetPoint("TOPLEFT", 8, -6)
  local chartMax = Theme.Text(chart, 10, C.faint)
  chartMax:SetPoint("TOPRIGHT", -8, -6)
  chartMax:SetJustifyH("RIGHT")
  local bars = {}
  for i = 1, DAYS do
    local bar = CreateFrame("Frame", nil, chart)
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetTexture(Theme.WHITE)
    bar.fill:SetPoint("BOTTOMLEFT")
    bar.fill:SetPoint("BOTTOMRIGHT")
    bar.day = Theme.Text(chart, 9, C.faint)
    bar.day:SetPoint("TOP", bar, "BOTTOM", 0, -2)
    bar:EnableMouse(true)
    bar:SetScript("OnEnter", function(self)
      if not self.data then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(date("%a %d %b", self.data.from), 1, 1, 1)
      GameTooltip:AddLine(string.format(L["%s from %d sales"], Money.Short(self.data.total), self.data.count),
        0.8, 0.8, 0.8)
      GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bars[i] = bar
  end

  local services = Theme.Panel(page, C.panel)
  services:SetPoint("TOPLEFT", 0, -212)
  services:SetSize(290, 150)
  local servicesHead = W.Header(services, L["By service"])
  servicesHead:SetPoint("TOPLEFT", 8, -6)
  local serviceLines = {}
  for i = 1, 5 do
    local fs = Theme.Text(services, 12, C.text)
    fs:SetPoint("TOPLEFT", 8, -8 - i * 18)
    fs:SetPoint("RIGHT", services, "RIGHT", -8, 0)
    serviceLines[i] = fs
  end
  local destLine = Theme.Text(services, 11, C.dim)
  destLine:SetPoint("BOTTOMLEFT", 8, 8)
  destLine:SetPoint("RIGHT", services, "RIGHT", -8, 0)

  local tippers = Theme.Panel(page, C.panel)
  tippers:SetPoint("TOPRIGHT", 0, -212)
  tippers:SetSize(290, 150)
  local tippersHead = W.Header(tippers, L["Top tippers"])
  tippersHead:SetPoint("TOPLEFT", 8, -6)
  local tipperLines = {}
  for i = 1, 6 do
    local fs = Theme.Text(tippers, 12, C.text)
    fs:SetPoint("TOPLEFT", 8, -8 - i * 18)
    fs:SetPoint("RIGHT", tippers, "RIGHT", -8, 0)
    tipperLines[i] = fs
  end

  local foot = Theme.Text(page, 11, C.faint)
  foot:SetPoint("BOTTOMLEFT")
  local reset = W.Button(page, L["Reset earnings"], 110, 20)
  reset:SetPoint("BOTTOMRIGHT")
  reset.tip = L["Shift-click to erase every recorded sale."]
  reset:SetScript("OnClick", function()
    if IsShiftKeyDown() then
      ns.ledger:Reset()
      ns.db.ledger.customers = {}
      ns.Changed()
    end
  end)

  local function layoutBars(data)
    local width = chart:GetWidth() - 16
    local gap = 4
    local barWidth = math.max(4, (width - gap * (DAYS - 1)) / DAYS)
    local max = 0
    for _, d in ipairs(data) do max = math.max(max, d.total) end
    chartMax:SetText(max > 0 and string.format(L["best %s"], Money.Short(max)) or "")
    for i, bar in ipairs(bars) do
      local d = data[i]
      bar.data = d
      bar:ClearAllPoints()
      bar:SetPoint("BOTTOMLEFT", chart, "BOTTOMLEFT", 8 + (i - 1) * (barWidth + gap), 18)
      bar:SetSize(barWidth, 74)
      local h = max > 0 and math.max(1, 74 * d.total / max) or 1
      bar.fill:SetHeight(h)
      bar.fill:SetVertexColor(unpack(i == #bars and C.accent or C.accentDim))
      bar.day:SetText(date("%d", d.from))
    end
  end

  function page:Refresh()
    for key, b in pairs(rangeButtons) do W.SetSelected(b, key == range) end
    export:SetShown(ns.Feature("export"))
    local s = Session.Summary(range)
    total:SetText(Money.Short(s.total))
    tips:SetText(Money.Short(s.tips))
    customers:SetText(tostring(s.customers))
    avg:SetText(Money.Short(s.avgTip))
    perHour:SetText(Money.Short(s.perHour))
    layoutBars(ns.ledger:Daily(time(), DAYS))
    local order = { "portal", "water", "food", "other" }
    local names = { portal = L["Portals"], water = L["Water"], food = L["Food"], other = L["Other"] }
    local n = 0
    for _, key in ipairs(order) do
      local b = s.byService[key]
      if b then
        n = n + 1
        serviceLines[n]:SetText(string.format("%s  %s  %s", names[key],
          Theme.Colorize(string.format(L["%d sold"], b.count), C.dim),
          Theme.Colorize(string.format(L["%s, tips %s"], Money.Short(b.total), Money.Short(b.tips)), C.gold)))
      end
    end
    if n == 0 then
      n = 1
      serviceLines[1]:SetText(Theme.Colorize(L["No sales in this range."], C.dim))
    end
    for i = n + 1, #serviceLines do serviceLines[i]:SetText("") end
    local dests = {}
    for key, count in pairs(s.byDest) do
      local city = Data.CITY[key]
      dests[#dests + 1] = string.format("%s %d", city and city.short or key, count)
    end
    table.sort(dests)
    destLine:SetText(#dests > 0 and (L["Ports: "] .. table.concat(dests, "  ")) or "")
    local from, to = Session.Range(range)
    local top = ns.ledger:TopTippers(from, to, #tipperLines)
    for i, fs in ipairs(tipperLines) do
      local t = top[i]
      if t then
        fs:SetText(string.format("%d. %s  %s", i, t.name, Theme.Colorize(Money.Short(t.tips), C.gold)))
      else
        fs:SetText(i == 1 and Theme.Colorize(L["No tips yet."], C.dim) or "")
      end
    end
    local allTime = ns.ledger:Summary(0, time() + 1)
    foot:SetText(string.format(L["All time %s from %d sales. Session open %d min."], Money.Short(allTime.total),
      allTime.count, math.floor(Session.OpenSeconds() / 60)))
  end
end
