local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local C = Theme.C
local W = ns.Widgets

local Options = {}
ns.Options = Options

local panel, category

local function build()
  panel = CreateFrame("Frame", "ArcanaOptionsPanel", UIParent)
  panel.name = "Arcana"
  panel:Hide()
  local title = Theme.Text(panel, 16, C.text, nil, true)
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("Arcana")
  local blurb = Theme.Text(panel, 12, C.dim)
  blurb:SetPoint("TOPLEFT", 16, -44)
  blurb:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  blurb:SetWordWrap(true)
  blurb:SetJustifyV("TOP")
  blurb:SetText(L.help_options)
  local buttons = {
    { L["Open helper"], function() ns.Helper.SetShown(true) end },
    { L["Open main window"], function() ns.UI.Toggle("queue") end },
    { L["Open settings"], function() ns.UI.Toggle("settings") end },
  }
  panel.buttons = {}
  for i, def in ipairs(buttons) do
    local b = W.Button(panel, def[1], 150, 24)
    b:SetPoint("TOPLEFT", 16 + (i - 1) * 158, -104)
    b:SetScript("OnClick", function()
      if Options.Close then Options.Close() end
      def[2]()
    end)
    panel.buttons[i] = b
  end
  return panel
end

function Options.Close()
  local settings = _G.SettingsPanel
  if settings and settings.IsShown and settings:IsShown() and _G.HideUIPanel then pcall(_G.HideUIPanel, settings) end
end

function Options.Register()
  if not ns.Feature("options") or category then return category end
  build()
  local S = _G.Settings
  if type(S) == "table" and type(S.RegisterCanvasLayoutCategory) == "function"
    and type(S.RegisterAddOnCategory) == "function" then
    local ok, cat = pcall(S.RegisterCanvasLayoutCategory, panel, "Arcana")
    if ok and cat then
      pcall(S.RegisterAddOnCategory, cat)
      category = cat
      Options.mode = "settings"
      return category
    end
  end
  return category
end

function Options.Panel()
  return panel
end

function Options.Open()
  local S = _G.Settings
  if category and Options.mode == "settings" and S and S.OpenToCategory then
    local id = category.GetID and category:GetID() or category.ID
    pcall(S.OpenToCategory, id)
    return true
  end
  return false
end

ns.On("ARCANA_READY", Options.Register)

ns.On("ARCANA_FEATURE", function(key, on)
  if key == "options" and on then Options.Register() end
end)
