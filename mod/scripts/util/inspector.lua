-- GUI captions are translated on each client. Remote consumers keep the original
-- English strings (including the numeric values used by factory dashboards).
local M = {}

local function plain(_key, template, ...)
  if select("#", ...) == 0 then return template end
  return string.format(template, ...)
end

local translators = {}

function M.translator(localised, section)
  if not localised then return plain end
  if not translators[section] then
    local prefix = section .. "."
    translators[section] = function(key, _template, ...)
      return { prefix .. key, ... }
    end
  end
  return translators[section]
end

return M
