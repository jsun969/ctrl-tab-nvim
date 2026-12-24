local api = vim.api
local modifier = require("ctrl-tab.modifier")

local M = {}

M.config = {
  delay = 150, -- ms the modifier must be held before the list shows
  timeout = 500, -- ms without a key press before switching, when releases can't be detected
  next = { "<C-Tab>" },
  prev = { "<C-S-Tab>" },
}

local ns = api.nvim_create_namespace("ctrl-tab")
local timer = assert(vim.uv.new_timer())

---@type integer[] most recently used first
local mru = {}
---@type table<string, true> cycle keys, as reported by keytrans()
local cycle_keys = {}
---@type { bufs: integer[], index: integer, win: integer? }?
local state

local function touch(buf)
  for i, b in ipairs(mru) do
    if b == buf then
      table.remove(mru, i)
      break
    end
  end
  table.insert(mru, 1, buf)
end

--- Listed buffers, most recently used first, never visited ones last.
local function collect()
  local bufs, seen = {}, {}
  local function add(buf)
    if not seen[buf] and api.nvim_buf_is_valid(buf) and vim.bo[buf].buflisted then
      seen[buf] = true
      bufs[#bufs + 1] = buf
    end
  end
  add(api.nvim_get_current_buf())
  vim.iter(mru):each(add)
  vim.iter(api.nvim_list_bufs()):each(add)
  return bufs
end

local function icon_for(name)
  local ok, devicons = pcall(require, "nvim-web-devicons")
  if ok then
    return devicons.get_icon(name, nil, { default = true })
  end
end

local function open(bufs)
  local names, count = {}, {}
  for i, buf in ipairs(bufs) do
    local name = vim.fs.basename(api.nvim_buf_get_name(buf))
    names[i] = name ~= "" and name or "[No Name]"
    count[names[i]] = (count[names[i]] or 0) + 1
  end

  local lines, marks, width = {}, {}, 30
  for i, buf in ipairs(bufs) do
    local line = " "
    local function add(text, hl)
      if hl then
        marks[#marks + 1] = { i - 1, #line, #line + #text, hl }
      end
      line = line .. text
    end
    local icon, icon_hl = icon_for(names[i])
    if icon then
      add(icon, icon_hl)
      add(" ")
    end
    add(names[i])
    -- The folder only matters when two files share a name.
    if count[names[i]] > 1 then
      add("  " .. vim.fn.fnamemodify(api.nvim_buf_get_name(buf), ":~:.:h"), "Comment")
    end
    if vim.bo[buf].modified then
      add(" ●", "DiagnosticWarn")
    end
    lines[i] = line .. " "
    width = math.max(width, api.nvim_strwidth(lines[i]))
  end

  local list = api.nvim_create_buf(false, true)
  vim.bo[list].bufhidden = "wipe"
  api.nvim_buf_set_lines(list, 0, -1, false, lines)
  for _, m in ipairs(marks) do
    api.nvim_buf_set_extmark(list, ns, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end

  width = math.min(width, vim.o.columns - 4)
  local height = math.max(1, math.min(#lines, math.floor(vim.o.lines * 0.6)))
  local win = api.nvim_open_win(list, false, {
    relative = "editor",
    row = math.floor((vim.o.lines - height) / 2) - 1,
    col = math.floor((vim.o.columns - width) / 2) - 1,
    width = width,
    height = height,
    style = "minimal",
    border = vim.o.winborder == "" and "rounded" or nil,
    focusable = false,
    noautocmd = true,
  })
  vim.wo[win].wrap = false
  vim.wo[win].cursorline = true
  vim.wo[win].cursorlineopt = "line"
  vim.wo[win].winhighlight = "CursorLine:PmenuSel"
  return win
end

local function show()
  if state then
    state.win = state.win or open(state.bufs)
    api.nvim_win_set_cursor(state.win, { state.index, 0 })
  end
end

--- Close the list, then switch to the selected buffer unless cancelled.
local function finish(cancel)
  if not state then
    return
  end
  local buf, win = state.bufs[state.index], state.win
  state = nil
  timer:stop()
  vim.on_key(nil, ns)
  if win then
    api.nvim_win_close(win, true)
  end
  if not cancel and buf ~= api.nvim_get_current_buf() then
    api.nvim_set_current_buf(buf)
  end
end

--- Switch once the modifier is up, and show the list if it stays down.
local function watch(mask)
  local show_at = vim.uv.now() + M.config.delay
  timer:start(0, 10, function()
    if not modifier.held(mask) then
      timer:stop()
      vim.schedule(finish)
    elseif show_at and vim.uv.now() >= show_at then
      show_at = nil
      vim.schedule(show)
    end
  end)
end

--- The list never takes focus, so keys are intercepted here while switching.
--- Any unrelated key opens the selection first and then runs in that buffer.
local function on_key(_, typed)
  if typed == "" then
    return
  end
  local key = vim.fn.keytrans(typed)
  if cycle_keys[key] then
    return
  end
  -- Suffix match: Ctrl or Option may still be held down.
  local cancel, confirm = key:find("Esc>$"), key:find("CR>$")
  vim.schedule(function()
    finish(cancel ~= nil)
    if not cancel and not confirm then
      api.nvim_feedkeys(typed, "mt", false)
    end
  end)
  return ""
end

--- Start switching if needed and move the selection.
---@param step 1|-1
---@param mask integer modifiers whose release confirms the selection, 0 for none
function M.cycle(step, mask)
  local on_release = modifier.held and mask ~= 0
  if not state then
    local bufs = collect()
    local on_first = bufs[1] == api.nvim_get_current_buf()
    if #bufs == 0 or (#bufs == 1 and on_first) then
      return
    end
    -- From an unlisted buffer (help, file tree) the first step lands on an end of the list.
    local index = on_first and 1 or (step > 0 and 0 or #bufs + 1)
    state = { bufs = bufs, index = index }
    vim.on_key(on_key, ns)
    if on_release then
      watch(mask)
    end
  end
  state.index = (state.index + step - 1) % #state.bufs + 1
  if state.win or not on_release then
    show()
  end
  if not on_release then
    timer:start(M.config.timeout, 0, vim.schedule_wrap(finish))
  end
end

function M.setup(opts)
  M.config = vim.tbl_extend("force", M.config, opts or {})

  touch(api.nvim_get_current_buf())
  api.nvim_create_autocmd("BufEnter", {
    group = api.nvim_create_augroup("ctrl-tab", {}),
    callback = function(ev)
      touch(ev.buf)
    end,
  })
  api.nvim_create_autocmd("BufWipeout", {
    group = "ctrl-tab",
    callback = function(ev)
      mru = vim.iter(mru):filter(function(b) return b ~= ev.buf end):totable()
    end,
  })

  local function map(keys, step, desc)
    for _, lhs in ipairs(keys) do
      local key = vim.fn.keytrans(vim.keycode(lhs))
      local mask = modifier.mask(key)
      cycle_keys[key] = true
      vim.keymap.set({ "n", "i", "x", "t" }, lhs, function() M.cycle(step, mask) end, { desc = desc })
    end
  end
  map(M.config.next, 1, "Next recent buffer")
  map(M.config.prev, -1, "Previous recent buffer")
end

return M
