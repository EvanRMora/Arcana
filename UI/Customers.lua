local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local C = Theme.C
local W = ns.Widgets
local Money = ns.Money
local Customers = ns.Customers

local ROWS = 12

local SERVICE_SHORT = { portal = "P", water = "W", food = "F", other = "O" }

local function ago(t)
  if not t then return "" end
  local seconds = math.max(0, time() - t)
  if seconds < 3600 then return math.floor(seconds / 60) .. "m" end
  if seconds < 86400 then return math.floor(seconds / 3600) .. "h" end
  return math.floor(seconds / 86400) .. "d"
end

local function services(map)
  local parts = {}
  for _, key in ipairs({ "portal", "water", "food", "other" }) do
    if map[key] then parts[#parts + 1] = map[key] .. SERVICE_SHORT[key] end
  end
  return table.concat(parts, " ")
end

function ns.Pages.Customers(page)
  local sortBy, query, offset, selected = "last", "", 0, nil
  local list = {}

  local search = W.Edit(page, 180, function(text)
    query = text or ""
    offset = 0
    page:Refresh()
  end)
  search:SetPoint("TOPLEFT")
  search.edit:SetScript("OnTextChanged", function(self, user)
    if not user then return end
    query = self:GetText() or ""
    offset = 0
    page:Refresh()
  end)
  local searchHint = Theme.Text(search, 11, C.faint)
  searchHint:SetPoint("LEFT", 8, 0)
  searchHint:SetText(L["Search name, class or note"])
  search.hint = searchHint

  local sorts = {}
  local sortDefs = { { "last", L["Last seen"] }, { "tips", L["Total tip"] }, { "served", L["Times"] } }
  for i, def in ipairs(sortDefs) do
    local b = W.Button(page, def[2], 80, 22)
    b:SetPoint("TOPLEFT", 190 + (i - 1) * 86, 0)
    b:SetScript("OnClick", function()
      sortBy = def[1]
      offset = 0
      page:Refresh()
    end)
    sorts[def[1]] = b
  end

  local head = CreateFrame("Frame", nil, page)
  head:SetPoint("TOPLEFT", 0, -30)
  head:SetPoint("TOPRIGHT", 0, -30)
  head:SetHeight(16)
  local columns = {
    { L["Name"], 8 }, { L["Class"], 120 }, { L["Times"], 200 }, { L["Bought"], 244 }, { L["Tips"], 330 },
    { L["Avg"], 400 }, { L["Seen"], 460 }, { L["Note"], 504 },
  }
  for _, col in ipairs(columns) do
    local fs = W.Header(head, col[1])
    fs:SetPoint("LEFT", col[2], 0)
  end

  local holder = CreateFrame("Frame", nil, page)
  holder:SetPoint("TOPLEFT", 0, -48)
  holder:SetPoint("TOPRIGHT", 0, -48)
  holder:SetHeight(ROWS * 22)
  local rows = W.Rows(holder, ROWS, 20, function(row)
    row.name = Theme.Text(row, 12, C.text)
    row.name:SetPoint("LEFT", 8, 0)
    row.name:SetWidth(108)
    row.class = Theme.Text(row, 11, C.dim)
    row.class:SetPoint("LEFT", 120, 0)
    row.class:SetWidth(76)
    row.times = Theme.Text(row, 12, C.text)
    row.times:SetPoint("LEFT", 200, 0)
    row.bought = Theme.Text(row, 11, C.dim)
    row.bought:SetPoint("LEFT", 244, 0)
    row.bought:SetWidth(82)
    row.tips = Theme.Text(row, 12, C.gold)
    row.tips:SetPoint("LEFT", 330, 0)
    row.avg = Theme.Text(row, 11, C.dim)
    row.avg:SetPoint("LEFT", 400, 0)
    row.seen = Theme.Text(row, 11, C.faint)
    row.seen:SetPoint("LEFT", 460, 0)
    row.note = Theme.Text(row, 11, C.faint)
    row.note:SetPoint("LEFT", 504, 0)
    row.note:SetPoint("RIGHT", -6, 0)
    row:SetScript("OnClick", function(self)
      if self.entry then
        selected = self.entry.key
        page:Refresh()
      end
    end)
  end)
  W.Wheel(holder, function() return offset end, function(v)
    offset = v
    page:Refresh()
  end, function() return math.max(0, #list - ROWS) end)

  local foot = CreateFrame("Frame", nil, page)
  foot:SetPoint("BOTTOMLEFT")
  foot:SetPoint("BOTTOMRIGHT")
  foot:SetHeight(50)
  local who = Theme.Text(foot, 12, C.text)
  who:SetPoint("TOPLEFT", 0, -2)
  who:SetWidth(200)
  local note = W.Edit(foot, 300, function(text)
    if selected then
      local h = ns.ledger.db.customers[selected]
      ns.ledger:Note(h and h.name or selected, text)
      page:Refresh()
    end
  end)
  note:SetPoint("BOTTOMLEFT", 0, 0)
  note:SetPoint("RIGHT", foot, "RIGHT", -92, 0)
  local block = W.Button(foot, L["Block"], 86, 22)
  block:SetPoint("BOTTOMRIGHT")
  block:SetScript("OnClick", function()
    if not selected then return end
    local h = ns.ledger.db.customers[selected]
    local name = h and h.name or selected
    if Customers.IsBlocked(name) then Customers.Unblock(name) else Customers.Block(name) end
    page:Refresh()
  end)
  local count = Theme.Text(foot, 11, C.dim)
  count:SetPoint("TOPRIGHT", 0, -2)
  count:SetJustifyH("RIGHT")
  local off = Theme.Text(page, 12, C.dim)
  off:SetPoint("CENTER")
  off:SetText(L["Customer history is off. Turn it on in Settings > Features."])

  page.parts = { search, head, holder, foot }
  for _, b in pairs(sorts) do page.parts[#page.parts + 1] = b end

  function page:Refresh()
    local on = ns.Feature("customers")
    off:SetShown(not on)
    for _, part in ipairs(page.parts) do part:SetShown(on) end
    if not on then return end
    searchHint:SetShown(query == "" and not search.edit:HasFocus())
    for key, b in pairs(sorts) do W.SetSelected(b, key == sortBy) end
    list = ns.ledger:Customers(query, sortBy, ns.db.blocked)
    offset = math.min(offset, math.max(0, #list - ROWS))
    local chosen
    for i, row in ipairs(rows) do
      local e = list[i + offset]
      row.entry = e
      if e then
        row.name:SetText(e.name)
        row.name:SetTextColor(ns.ClassColor(e.class))
        row.class:SetText(e.blocked and Theme.Colorize(L["blocked"], C.bad) or (e.class and
          string.lower(e.class):gsub("^%l", string.upper) or ""))
        row.times:SetText(tostring(e.served))
        row.bought:SetText(services(e.services))
        row.tips:SetText(Money.Short(e.tips))
        row.avg:SetText(Money.Short(e.avgTip))
        row.seen:SetText(ago(e.last))
        row.note:SetText(e.note)
        row.edge:SetShown(e.key == selected)
        row.edge:SetVertexColor(unpack(C.accent))
        row:Show()
      else
        row:Hide()
      end
    end
    for _, e in ipairs(list) do
      if e.key == selected then chosen = e end
    end
    if chosen then
      who:SetText(string.format(L["%s: paid %s in total"], chosen.name, Money.Short(chosen.paid)))
      if not note.edit:HasFocus() then note.edit:SetText(chosen.note or "") end
      block:SetLabel(chosen.blocked and L["Unblock"] or L["Block"])
      block:Enable()
    else
      who:SetText(L["Click a customer to add a note or block them."])
      if not note.edit:HasFocus() then note.edit:SetText("") end
      block:SetLabel(L["Block"])
      block:Disable()
    end
    count:SetText(string.format(L["%d customers"], #list))
  end
end
