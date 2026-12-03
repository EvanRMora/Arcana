local _, ns = ...

local Templates = {}
ns.Templates = Templates

function Templates.Fill(text, values)
  if type(text) ~= "string" then return "" end
  values = values or {}
  return (string.gsub(text, "{(%w+)}", function(key)
    local value = values[key]
    if value == nil then return "{" .. key .. "}" end
    return tostring(value)
  end))
end

function Templates.Lines(text)
  local lines = {}
  for line in string.gmatch((text or "") .. "\n", "(.-)\n") do
    line = string.gsub(line, "^%s+", "")
    line = string.gsub(line, "%s+$", "")
    if line ~= "" then lines[#lines + 1] = line end
  end
  return lines
end

function Templates.Pick(text, roll)
  local lines = Templates.Lines(text)
  if #lines == 0 then return nil end
  local index = roll and roll(#lines) or 1
  return lines[index]
end

function Templates.List(items, last)
  if #items == 0 then return "" end
  if #items == 1 then return items[1] end
  return table.concat(items, ", ", 1, #items - 1) .. (last or " or ") .. items[#items]
end
