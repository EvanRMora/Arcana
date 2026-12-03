local _, ns = ...

local Theme = ns.Theme
local C = Theme.C
local W = {}
ns.Widgets = W

local function paint(button, color)
  button.bg:SetVertexColor(unpack(color))
end

function W.Button(parent, label, width, height, style)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width or 90, height or 22)
  b.bg = Theme.Fill(b, C.row)
  Theme.Border(b, C.border)
  b.label = Theme.Text(b, 12, C.text)
  b.label:SetPoint("CENTER")
  b.label:SetText(label or "")
  b.style = style
  local base = style == "accent" and C.accentDim or C.row
  local hover = style == "accent" and C.accent or C.rowHover
  paint(b, base)
  b:SetScript("OnEnter", function(self)
    if self:IsEnabled() then paint(self, hover) end
    if self.tip then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self)
    paint(self, self.selected and C.accentWash or base)
    GameTooltip:Hide()
  end)
  b:SetScript("OnMouseDown", function(self)
    if not self:IsEnabled() then return end
    paint(self, style == "accent" and C.accentDim or C.pressed)
    self.label:SetPoint("CENTER", 1, -1)
  end)
  b:SetScript("OnMouseUp", function(self)
    self.label:SetPoint("CENTER", 0, 0)
    paint(self, self:IsMouseOver() and hover or (self.selected and C.accentWash or base))
  end)
  b:SetScript("OnDisable", function(self) self.label:SetTextColor(unpack(C.faint)) end)
  b:SetScript("OnEnable", function(self) self.label:SetTextColor(unpack(C.text)) end)
  function b:SetLabel(text) self.label:SetText(text) end
  return b
end

function W.IconButton(parent, size, secure, name)
  local b = CreateFrame("Button", name, parent, secure and "SecureActionButtonTemplate" or nil)
  b:SetSize(size, size)
  if secure then
    ns.Secure.Register(b)
  else
    b:RegisterForClicks("AnyUp")
  end
  b.bg = Theme.Fill(b, C.row)
  Theme.Border(b, C.border)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 1, -1)
  b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.count = Theme.Text(b, 11, C.text)
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b.count:SetJustifyH("RIGHT")
  b.label = Theme.Text(b, 10, C.dim)
  b.label:SetPoint("TOP", b, "BOTTOM", 0, -3)
  b.label:SetJustifyH("CENTER")
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture(Theme.WHITE)
  hl:SetVertexColor(1, 1, 1, 0.08)
  hl:SetPoint("TOPLEFT", 1, -1)
  hl:SetPoint("BOTTOMRIGHT", -1, 1)
  local pushed = b:CreateTexture(nil, "OVERLAY")
  pushed:SetTexture(Theme.WHITE)
  pushed:SetVertexColor(0, 0, 0, 0.35)
  pushed:SetAllPoints(hl)
  b:SetPushedTexture(pushed)
  b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cooldown:SetAllPoints(b.icon)
  b:SetScript("OnEnter", function(self)
    Theme.SetBorderColor(self, C.accent)
    if self.tipSpell or self.tip then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      if self.tipSpell and GameTooltip.SetSpellByID then
        GameTooltip:SetSpellByID(self.tipSpell)
      else
        GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
      end
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self)
    Theme.SetBorderColor(self, C.border)
    GameTooltip:Hide()
  end)
  return b
end

function W.Toggle(parent, label, get, set)
  local f = CreateFrame("Button", nil, parent)
  f:SetSize(260, 20)
  local box = CreateFrame("Frame", nil, f)
  box:SetSize(28, 14)
  box:SetPoint("LEFT")
  box.bg = Theme.Fill(box, C.row)
  Theme.Border(box, C.border)
  local knob = box:CreateTexture(nil, "ARTWORK")
  knob:SetTexture(Theme.WHITE)
  knob:SetSize(12, 10)
  local text = Theme.Text(f, 12, C.text)
  text:SetPoint("LEFT", box, "RIGHT", 8, 0)
  text:SetText(label)
  function f:Refresh()
    local on = get()
    knob:ClearAllPoints()
    if on then
      knob:SetPoint("RIGHT", box, "RIGHT", -2, 0)
      knob:SetVertexColor(unpack(C.accent))
      box.bg:SetVertexColor(unpack(C.accentDim))
    else
      knob:SetPoint("LEFT", box, "LEFT", 2, 0)
      knob:SetVertexColor(unpack(C.dim))
      box.bg:SetVertexColor(unpack(C.row))
    end
  end
  f:SetScript("OnClick", function(self)
    set(not get())
    self:Refresh()
  end)
  f:SetScript("OnEnter", function() Theme.SetBorderColor(box, C.accent) end)
  f:SetScript("OnLeave", function() Theme.SetBorderColor(box, C.border) end)
  f.text = text
  f:Refresh()
  return f
end

function W.SetSelected(b, on)
  Theme.SetBorderColor(b, on and C.accent or C.border)
  if b.bg then b.bg:SetVertexColor(unpack(on and C.accentWash or (b.style == "accent" and C.accentDim or C.row))) end
  b.selected = on
end

function W.Wheel(frame, get, set, max)
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta)
    local value = math.max(0, math.min(max(), get() - delta * 3))
    set(value)
  end)
end

function W.CopyBox(name, title)
  local f = W.Window(name, title, 560, 360, name)
  f:SetFrameStrata("DIALOG")
  local box = W.Edit(f, 536, nil, true, 270)
  box:SetPoint("TOPLEFT", 12, -66)
  box:SetPoint("TOPRIGHT", -12, -66)
  f.box = box
  local hint = Theme.Text(f, 11, C.dim)
  hint:SetPoint("BOTTOMLEFT", 12, 10)
  hint:SetPoint("RIGHT", f, "RIGHT", -12, 0)
  f.hint = hint
  function f:SetContent(text)
    box.edit:SetText(text or "")
    box.edit:SetFocus()
    box.edit:HighlightText()
  end
  return f
end

function W.Slider(parent, label, min, max, step, get, set, format)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(34)
  f:SetPoint("RIGHT", parent, "RIGHT")
  local text = Theme.Text(f, 12, C.text)
  text:SetPoint("TOPLEFT")
  local value = Theme.Text(f, 12, C.dim)
  value:SetPoint("TOPRIGHT")
  value:SetJustifyH("RIGHT")
  local s = CreateFrame("Slider", nil, f)
  s:SetOrientation("HORIZONTAL")
  s:SetPoint("TOPLEFT", 0, -18)
  s:SetPoint("TOPRIGHT", 0, -18)
  s:SetHeight(10)
  s:SetMinMaxValues(min, max)
  s:SetValueStep(step)
  s:SetObeyStepOnDrag(true)
  Theme.Fill(s, C.row)
  Theme.Border(s, C.border)
  local thumb = s:CreateTexture(nil, "OVERLAY")
  thumb:SetTexture(Theme.WHITE)
  thumb:SetVertexColor(unpack(C.accent))
  thumb:SetSize(8, 10)
  s:SetThumbTexture(thumb)
  local function show(v)
    value:SetText(format and format(v) or tostring(v))
  end
  s:SetScript("OnValueChanged", function(_, v)
    v = math.floor(v / step + 0.5) * step
    show(v)
    set(v)
  end)
  text:SetText(label)
  function f:Refresh()
    local v = get()
    s:SetValue(v)
    show(v)
  end
  f:Refresh()
  return f
end

function W.Edit(parent, width, onCommit, multi, height)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(width, height or 22)
  Theme.Fill(holder, C.bg)
  Theme.Border(holder, C.border)
  local e
  if multi then
    local scroll = CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -5)
    scroll:SetPoint("BOTTOMRIGHT", -26, 5)
    e = CreateFrame("EditBox", nil, scroll)
    e:SetMultiLine(true)
    e:SetWidth(width - 36)
    scroll:SetScrollChild(e)
    holder:SetScript("OnMouseDown", function() e:SetFocus() end)
  else
    e = CreateFrame("EditBox", nil, holder)
    e:SetPoint("TOPLEFT", 6, 0)
    e:SetPoint("BOTTOMRIGHT", -6, 0)
  end
  e:SetAutoFocus(false)
  e:SetFont(Theme.FONT, 12, "")
  e:SetTextColor(unpack(C.text))
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  if not multi then e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end) end
  e:SetScript("OnEditFocusLost", function(self) if onCommit then onCommit(self:GetText()) end end)
  e:SetScript("OnEditFocusGained", function() Theme.SetBorderColor(holder, C.accent) end)
  e:HookScript("OnEditFocusLost", function() Theme.SetBorderColor(holder, C.border) end)
  holder.edit = e
  return holder
end

function W.Header(parent, text)
  local fs = Theme.Text(parent, 11, C.accent)
  fs:SetText(string.upper(text))
  return fs
end

function W.Menu(anchor, items, onPick)
  local menu = W.menu
  if not menu then
    menu = CreateFrame("Frame", nil, UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    Theme.Fill(menu, C.panel)
    Theme.Border(menu, C.border)
    menu.rows = {}
    menu:EnableMouse(true)
    W.menu = menu
  end
  for _, row in ipairs(menu.rows) do row:Hide() end
  local width = anchor:GetWidth()
  for i, item in ipairs(items) do
    local row = menu.rows[i]
    if not row then
      row = CreateFrame("Button", nil, menu)
      row:SetHeight(20)
      row.hl = Theme.Fill(row, C.rowHover, "ARTWORK")
      row.hl:Hide()
      row.text = Theme.Text(row, 12, C.text)
      row.text:SetPoint("LEFT", 8, 0)
      row:SetScript("OnEnter", function(self) self.hl:Show() end)
      row:SetScript("OnLeave", function(self) self.hl:Hide() end)
      menu.rows[i] = row
    end
    row:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 20)
    row:SetPoint("TOPRIGHT", -1, -1 - (i - 1) * 20)
    row.text:SetText(item.text)
    row:SetScript("OnClick", function()
      menu:Hide()
      onPick(item.value)
    end)
    row:Show()
  end
  menu:SetSize(math.max(width, 120), #items * 20 + 2)
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  menu:Show()
  menu:SetScript("OnUpdate", function(self)
    if not self:IsMouseOver() and not anchor:IsMouseOver() and IsMouseButtonDown and IsMouseButtonDown() then
      self:Hide()
    end
  end)
end

function W.Window(name, title, width, height, positionKey)
  local f = CreateFrame("Frame", name, UIParent)
  f:SetSize(width, height)
  f:SetPoint("CENTER")
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f.bg = Theme.Fill(f, C.bg)
  Theme.Border(f, C.border)
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(28)
  bar.fill = Theme.Fill(bar, C.panel)
  local line = bar:CreateTexture(nil, "ARTWORK")
  line:SetTexture(Theme.WHITE)
  line:SetVertexColor(unpack(C.borderSoft))
  line:SetPoint("BOTTOMLEFT")
  line:SetPoint("BOTTOMRIGHT")
  line:SetHeight(1)
  local mark = bar:CreateTexture(nil, "ARTWORK")
  mark:SetTexture(Theme.WHITE)
  mark:SetVertexColor(unpack(C.accent))
  mark:SetSize(3, 12)
  mark:SetPoint("LEFT", 10, 0)
  f.mark = mark
  f.title = Theme.Text(bar, 13, C.text, nil, true)
  f.title:SetPoint("LEFT", mark, "RIGHT", 7, 0)
  f.title:SetText(title)
  f.bar = bar
  f.barFill = bar.fill
  local close = CreateFrame("Button", nil, bar)
  close:SetSize(20, 20)
  close:SetPoint("RIGHT", -5, 0)
  close.hover = Theme.Fill(close, C.rowHover)
  close.hover:Hide()
  close.text = Theme.Text(close, 12, C.dim, nil, true)
  close.text:SetPoint("CENTER")
  close.text:SetText("X")
  close:SetScript("OnEnter", function(self)
    self.text:SetTextColor(unpack(C.bad))
    self.hover:Show()
  end)
  close:SetScript("OnLeave", function(self)
    self.text:SetTextColor(unpack(C.dim))
    self.hover:Hide()
  end)
  close:SetScript("OnClick", function() ns.UI.SetShown(f, false) end)
  f.close = close
  f:SetScript("OnDragStart", function(self)
    if not self.locked then self:StartMoving() end
  end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    ns.db.positions[positionKey] = { point, rel, x, y }
  end)
  function f:RestorePosition()
    local pos = ns.db.positions[positionKey]
    if pos then
      self:ClearAllPoints()
      self:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    end
  end
  f:Hide()
  return f
end

function W.Rows(parent, count, height, build)
  local rows = {}
  for i = 1, count do
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(height)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * (height + 2))
    row:SetPoint("TOPRIGHT", 0, -(i - 1) * (height + 2))
    row.bg = Theme.Fill(row, C.row)
    row.edge = row:CreateTexture(nil, "ARTWORK")
    row.edge:SetTexture(Theme.WHITE)
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(2)
    row.edge:Hide()
    row:SetScript("OnEnter", function(self) self.bg:SetVertexColor(unpack(C.rowHover)) end)
    row:SetScript("OnLeave", function(self) self.bg:SetVertexColor(unpack(C.row)) end)
    build(row, i)
    row:Hide()
    rows[i] = row
  end
  return rows
end
