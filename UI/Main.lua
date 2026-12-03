local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local C = Theme.C
local W = ns.Widgets

local UI = {}
ns.UI = UI

local main
local tabs, pages = {}, {}
local current

function UI.SetShown(frame, show)
  ns.Secure.Run("shown:" .. tostring(frame), function()
    if show then
      frame:Show()
      Theme.FadeIn(frame, 0.12)
    else
      frame:Hide()
    end
  end)
  if InCombatLockdown() then ns.Print(ns.L["Window change waits until combat ends."]) end
end

function UI.ToggleShop()
  ns.settings.open = not ns.settings.open
  ns.Session.SetOpen(ns.settings.open)
  ns.Print(ns.settings.open and L["Shop open. Requests from chat are tracked."] or L["Shop closed."])
  ns.Changed()
end

function UI.Select(name)
  if InCombatLockdown() then return end
  current = name
  for key, page in pairs(pages) do page:SetShown(key == name) end
  for key, tab in pairs(tabs) do
    local on = key == name
    tab.label:SetTextColor(unpack(on and C.text or C.dim))
    tab.line:SetShown(on)
  end
  if pages[name] and pages[name].Refresh then pages[name]:Refresh() end
end

function UI.Register(name, label, build)
  local tab = CreateFrame("Button", nil, main.tabbar)
  tab:SetSize(86, 26)
  tab:SetPoint("LEFT", 12 + (#main.tabOrder) * 88, 0)
  tab.label = Theme.Text(tab, 12, C.dim)
  tab.label:SetPoint("CENTER")
  tab.label:SetText(label)
  tab.line = tab:CreateTexture(nil, "ARTWORK")
  tab.line:SetTexture(Theme.WHITE)
  tab.line:SetVertexColor(unpack(C.accent))
  tab.line:SetPoint("BOTTOMLEFT", 10, 0)
  tab.line:SetPoint("BOTTOMRIGHT", -10, 0)
  tab.line:SetHeight(2)
  tab.line:Hide()
  tab:SetScript("OnClick", function() UI.Select(name) end)
  tab.hover = Theme.Fill(tab, C.rowHover)
  tab.hover:SetAlpha(0.5)
  tab.hover:Hide()
  tab:SetScript("OnEnter", function(self)
    self.label:SetTextColor(unpack(C.text))
    if current ~= name then self.hover:Show() end
  end)
  tab:SetScript("OnLeave", function(self)
    self.hover:Hide()
    if current ~= name then self.label:SetTextColor(unpack(C.dim)) end
  end)
  tabs[name] = tab
  main.tabOrder[#main.tabOrder + 1] = name
  local page = CreateFrame("Frame", nil, main)
  page:SetPoint("TOPLEFT", 12, -66)
  page:SetPoint("BOTTOMRIGHT", -12, 12)
  page:Hide()
  pages[name] = page
  build(page)
end

function UI.Build()
  main = W.Window("ArcanaMain", L["Arcana"], 620, 470, "main")
  main.tabOrder = {}
  local tabbar = CreateFrame("Frame", nil, main)
  tabbar:SetPoint("TOPLEFT", 1, -29)
  tabbar:SetPoint("TOPRIGHT", -1, -29)
  tabbar:SetHeight(28)
  Theme.Fill(tabbar, C.bg)
  local line = tabbar:CreateTexture(nil, "ARTWORK")
  line:SetTexture(Theme.WHITE)
  line:SetVertexColor(unpack(C.borderSoft))
  line:SetPoint("BOTTOMLEFT")
  line:SetPoint("BOTTOMRIGHT")
  line:SetHeight(1)
  main.tabbar = tabbar
  main.status = Theme.Text(main.bar, 11, C.dim)
  main.status:SetPoint("RIGHT", main.close, "LEFT", -10, 0)
  main.status:SetPoint("LEFT", main.title, "RIGHT", 20, 0)
  main.status:SetJustifyH("RIGHT")
  UI.Register("queue", L["Queue"], ns.Pages.Queue)
  UI.Register("customers", L["Customers"], ns.Pages.Customers)
  UI.Register("services", L["Services"], ns.Pages.Services)
  UI.Register("earnings", L["Earnings"], ns.Pages.Earnings)
  UI.Register("log", L["Log"], ns.Pages.Log)
  UI.Register("settings", L["Settings"], ns.Pages.Settings)
  main:SetScript("OnShow", function() UI.Select(current or "queue") end)
  main:RestorePosition()
  UI.ApplyLook()
end

function UI.ApplyLook()
  if not main then return end
  local s = ns.settings.window
  ns.Secure.Run("main-scale", function() main:SetScale(s.scale or 1) end)
  main.bg:SetAlpha(s.alpha or 1)
  main.locked = s.locked
end

function UI.Page(name)
  return pages[name]
end

function UI.Main()
  return main
end

function UI.Toggle(page)
  if not main then return end
  if page then
    if not main:IsShown() then UI.SetShown(main, true) end
    UI.Select(page)
    return
  end
  UI.SetShown(main, not main:IsShown())
end

function UI.Refresh()
  if not main or not main:IsShown() then return end
  local earned, tips = ns.Session.Earned()
  main.status:SetText(string.format(L["%s  |  %s this session (%s tips)"],
    ns.settings.open and Theme.Colorize(L["Open"], C.good) or Theme.Colorize(L["Closed"], C.faint),
    ns.Money.Short(earned), ns.Money.Short(tips)))
  local page = pages[current]
  if page and page.Refresh then page:Refresh() end
end

ns.Pages = {}
ns.Listen(UI.Refresh)

ns.On("ARCANA_READY", function()
  UI.Build()
  ns.Helper.Build()
  ns.Toolkit.Build()
  if ns.settings.helper.shown then ns.Helper.SetShown(true) end
  C_Timer.NewTicker(1, function()
    if main and main:IsShown() and (current == "queue" or current == "earnings" or current == "customers") then
      UI.Refresh()
    end
  end)
end)
