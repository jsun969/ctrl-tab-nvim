--- Neovim drops key release events (neovim#27509), so ask macOS which modifiers are down.
local M = {}

-- CGEventFlags
local masks = { C = 0x40000, M = 0x80000, D = 0x100000 }

--- Mask of the non-Shift modifiers in a key such as "<C-S-Tab>".
---@param key string
---@return integer
function M.mask(key)
  local mask = 0
  for name, bits in pairs(masks) do
    if key:find(name .. "-", 1, true) then
      mask = mask + bits
    end
  end
  return mask
end

--- Whether every modifier in the mask is down. Nil when the keyboard is out of
--- reach: not macOS, or Neovim runs on the far end of an SSH connection.
---@type (fun(mask: integer): boolean)?
M.held = nil

if vim.fn.has("mac") == 1 and not vim.env.SSH_CONNECTION then
  local ffi = require("ffi")
  ffi.cdef("uint64_t CGEventSourceFlagsState(int32_t stateID);")
  local cg = ffi.load("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices")
  function M.held(mask)
    return bit.band(tonumber(cg.CGEventSourceFlagsState(0)), mask) == mask
  end
end

return M
