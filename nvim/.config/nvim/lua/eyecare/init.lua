--[[
EyeCare.nvim — a tiny Neovim plugin for the 20-20 break rule

Features
- Every N minutes of activity, show an aesthetic full-screen overlay for M seconds.
- Dimmed backdrop + centered card with message and live progress bar.
- Only counts *active* time (based on keypress/cursor activity) so idle time doesn’t trigger a break.
- Commands: EyeCareStart, EyeCareStop, EyeCareToggle, EyeCareSkipBreak, EyeCareSnooze[5|10|20].
- Optional strict_mode to focus the overlay and swallow most keys during break.
- Statusline helper: require('eyecare').statusline()

Requirements
- Neovim ≥ 0.9 (for zindex). It will still *try* to work without zindex.

Install (example with lazy.nvim)
```lua
{
  dir = vim.fn.stdpath('config') .. '/lua/eyecare',
  name = 'EyeCare.nvim',
  config = function()
    require('eyecare').setup({
      work_minutes = 20,
      break_seconds = 20,
      strict_mode = false,
    })
  end,
}
```

Put this file at: `~/.config/nvim/lua/eyecare/init.lua` and then `require('eyecare').setup()` in your config.
]]

local M = {}

-- Defaults
M.opts = {
  enabled = true,
  work_minutes = 20, -- minutes of active time before a break
  break_seconds = 20, -- length of the break overlay
  snooze_minutes = 10, -- default for :EyeCareSnooze
  strict_mode = false, -- focus overlay, capture most keys
  dim = 30, -- 0..100 winblend for backdrop (lower = darker)
  zindex = 200, -- requires nvim 0.9; ignored otherwise
  border = "rounded",
  message = "👀 Eye break! Look 20 ft away for 20 seconds.",
  refresh_ms = 100, -- progress update interval during break
  activity_grace_ms = 8000, -- if there was key/cursor activity within this window, we count time as active
  postpone_ms_on_trigger = 1200, -- ensure we don’t pop mid-keystroke
  min_lines = 7, -- min height of the center card
  min_cols = 48, -- min width of the center card
}

-- State
local state = {
  active_ms = 0, -- accumulated *active* milliseconds
  last_activity = vim.loop.hrtime() / 1e6, -- ms
  ticker = nil, -- uv timer for counting active time
  breaking = false,
  backdrop_buf = nil,
  backdrop_win = nil,
  card_buf = nil,
  card_win = nil,
  key_listener_ns = nil,
  break_timer = nil,
  progress_ms = 0,
  snoozed_until = 0, -- epoch ms
}

-- Utilities ---------------------------------------------------------------
local function now_ms() return vim.loop.hrtime() / 1e6 end

local function ui_size()
  local ui = vim.api.nvim_list_uis()[1]
  if not ui then return vim.o.columns, vim.o.lines end
  return ui.width, ui.height
end

local function hl(name, spec) pcall(vim.api.nvim_set_hl, 0, name, spec) end

local function win_setblend(win, val) pcall(vim.api.nvim_win_set_option, win, "winblend", val) end

local function close_win(win)
  if win and vim.api.nvim_win_is_valid(win) then pcall(vim.api.nvim_win_close, win, true) end
end

local function wipe_buf(buf)
  if buf and vim.api.nvim_buf_is_valid(buf) then pcall(vim.api.nvim_buf_delete, buf, { force = true }) end
end

local function fmt_time(ms)
  local s = math.floor(ms / 1000)
  local m = math.floor(s / 60)
  s = s % 60
  return string.format("%02d:%02d", m, s)
end

local function noop() end

-- Activity tracking -------------------------------------------------------
local function mark_activity() state.last_activity = now_ms() end

local function enable_activity_hooks()
  if state.key_listener_ns then return end
  state.key_listener_ns = vim.api.nvim_create_namespace "eyecare_on_key"
  vim.on_key(function() mark_activity() end, state.key_listener_ns)

  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "InsertEnter", "BufEnter" }, {
    group = vim.api.nvim_create_augroup("eyecare_activity", { clear = true }),
    callback = mark_activity,
  })
end

local function disable_activity_hooks()
  if state.key_listener_ns then
    vim.on_key(nil, state.key_listener_ns)
    state.key_listener_ns = nil
  end
  pcall(vim.api.nvim_del_augroup_by_name, "eyecare_activity")
end

-- Overlay Rendering -------------------------------------------------------
local function create_backdrop()
  local cols, lines = ui_size()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = buf })
  vim.api.nvim_set_option_value("buftype", "nofile", { buf = buf })
  hl("EyeCareBackdrop", { bg = "#000000" })

  local opts = {
    relative = "editor",
    row = 0,
    col = 0,
    width = cols,
    height = lines,
    style = "minimal",
  }
  if M.opts.zindex then opts.zindex = M.opts.zindex end
  local win = vim.api.nvim_open_win(buf, false, opts)
  vim.api.nvim_set_option_value("winhl", "Normal:EyeCareBackdrop", { win = win })
  win_setblend(win, M.opts.dim)
  return buf, win
end

local function create_card()
  local cols, lines = ui_size()
  local width = math.max(M.opts.min_cols, math.floor(cols * 0.5))
  local height = math.max(M.opts.min_lines, 9)
  local row = math.floor((lines - height) / 2)
  local col = math.floor((cols - width) / 2)

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = buf })
  vim.api.nvim_set_option_value("buftype", "nofile", { buf = buf })
  vim.api.nvim_set_option_value("modifiable", true, { buf = buf })
  vim.api.nvim_set_option_value("filetype", "eyecare", { buf = buf })

  hl("EyeCareTitle", { bold = true })
  hl("EyeCareAccent", { italic = true })
  hl("EyeCareBarFill", { bold = true })
  hl("EyeCareDim", { fg = vim.api.nvim_get_hl(0, { name = "Comment" }).fg or nil })

  local opts = {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = M.opts.border,
  }
  if M.opts.zindex then opts.zindex = (M.opts.zindex or 200) + 1 end
  local win = vim.api.nvim_open_win(buf, true, opts)
  win_setblend(win, 0)

  -- Optional key swallowing when strict_mode
  if M.opts.strict_mode then
    vim.api.nvim_set_current_win(win)
    local keys = {
      "<Esc>",
      "q",
      "Q",
      "<CR>",
      "<Space>",
      "s",
      "S",
      "h",
      "j",
      "k",
      "l",
      "w",
      "b",
      "e",
      "i",
      "a",
      "o",
      "O",
      "<Up>",
      "<Down>",
      "<Left>",
      "<Right>",
      "<C-c>",
      "<C-d>",
      "<C-u>",
    }
    for _, k in ipairs(keys) do
      vim.keymap.set({ "n", "i", "v", "t" }, k, function() end, { buffer = buf, nowait = true, silent = true })
    end
    -- Allow quick actions
    vim.keymap.set("n", "q", function() M.skip_break() end, { buffer = buf, nowait = true })
    vim.keymap.set("n", "s", function() M.snooze(M.opts.snooze_minutes) end, { buffer = buf, nowait = true })
  end

  return buf, win
end

local function render_card_lines(rem_ms, total_ms)
  local title = "Take an eye break"
  local msg = M.opts.message
  local timer_str = fmt_time(rem_ms)

  -- progress bar
  local width = vim.api.nvim_win_get_width(state.card_win)
  local inner = width - 6
  if inner < 10 then inner = 10 end
  local filled = math.floor(((total_ms - rem_ms) / total_ms) * inner)
  if filled < 0 then filled = 0 end
  if filled > inner then filled = inner end
  local bar = string.rep("█", filled) .. string.rep("░", inner - filled)

  return {
    string.rep(" ", math.floor((inner - #title) / 2)) .. title,
    "",
    msg,
    "",
    "  " .. bar,
    "    " .. timer_str .. "  •  press q to skip, s to snooze",
  }
end

local function update_card(rem_ms, total_ms)
  if not (state.card_buf and vim.api.nvim_buf_is_valid(state.card_buf)) then return end
  local lines = render_card_lines(rem_ms, total_ms)
  vim.api.nvim_buf_set_lines(state.card_buf, 0, -1, false, lines)

  -- apply highlights
  pcall(function()
    vim.api.nvim_buf_clear_namespace(state.card_buf, -1, 0, -1)
    vim.api.nvim_buf_add_highlight(state.card_buf, 0, "EyeCareTitle", 0, 0, -1)
    vim.api.nvim_buf_add_highlight(state.card_buf, 0, "EyeCareAccent", 2, 0, -1)
    vim.api.nvim_buf_add_highlight(state.card_buf, 0, "EyeCareBarFill", 4, 2, -1)
    vim.api.nvim_buf_add_highlight(state.card_buf, 0, "EyeCareDim", 5, 4, -1)
  end)
end

local function teardown_overlay()
  close_win(state.card_win)
  close_win(state.backdrop_win)
  wipe_buf(state.card_buf)
  wipe_buf(state.backdrop_buf)
  state.card_buf, state.card_win = nil, nil
  state.backdrop_buf, state.backdrop_win = nil, nil
end

-- Break flow --------------------------------------------------------------
local function begin_break()
  if state.breaking then return end
  state.breaking = true
  state.progress_ms = 0

  -- tiny delay so we don’t pop right after a keystroke
  local start_at = now_ms() + M.opts.postpone_ms_on_trigger

  state.backdrop_buf, state.backdrop_win = create_backdrop()
  state.card_buf, state.card_win = create_card()

  local total = M.opts.break_seconds * 1000
  update_card(total, total)

  -- progress updater
  state.break_timer = vim.loop.new_timer()
  state.break_timer:start(
    0,
    M.opts.refresh_ms,
    vim.schedule_wrap(function()
      local t = now_ms()
      if t < start_at then return end

      state.progress_ms = state.progress_ms + M.opts.refresh_ms
      local rem = total - state.progress_ms
      if rem < 0 then rem = 0 end

      update_card(rem, total)

      if state.progress_ms >= total then
        -- done
        state.break_timer:stop()
        state.break_timer:close()
        state.break_timer = nil
        teardown_overlay()
        state.breaking = false
        state.active_ms = 0 -- reset work timer
      end
    end)
  )

  -- Recenter on resize
  vim.api.nvim_create_autocmd("VimResized", {
    group = vim.api.nvim_create_augroup("eyecare_resize", { clear = true }),
    callback = function()
      if state.breaking then
        -- destroy & recreate overlay to fit new size
        teardown_overlay()
        state.backdrop_buf, state.backdrop_win = create_backdrop()
        state.card_buf, state.card_win = create_card()
      end
    end,
  })
end

function M.skip_break()
  if not state.breaking then return end
  if state.break_timer then
    state.break_timer:stop()
    state.break_timer:close()
    state.break_timer = nil
  end
  teardown_overlay()
  state.breaking = false
  state.active_ms = 0
end

function M.snooze(mins)
  mins = tonumber(mins) or M.opts.snooze_minutes
  state.snoozed_until = now_ms() + (mins * 60 * 1000)
  M.skip_break()
  vim.notify(("👀 EyeCare snoozed for %d min"):format(mins))
end

-- Scheduler ---------------------------------------------------------------
local function start_ticker()
  if state.ticker then return end
  state.ticker = vim.loop.new_timer()
  state.ticker:start(
    1000,
    1000,
    vim.schedule_wrap(function()
      if not M.opts.enabled then return end
      if state.breaking then return end

      local t = now_ms()
      if t < state.snoozed_until then return end

      -- Count as active if there was interaction recently
      local delta = 1000
      if (t - state.last_activity) <= M.opts.activity_grace_ms then state.active_ms = state.active_ms + delta end

      local needed = M.opts.work_minutes * 60 * 1000
      if state.active_ms >= needed then begin_break() end
    end)
  )
end

local function stop_ticker()
  if state.ticker then
    state.ticker:stop()
    state.ticker:close()
    state.ticker = nil
  end
end

-- Public API --------------------------------------------------------------
function M.setup(opts)
  M.opts = vim.tbl_deep_extend("force", M.opts, opts or {})
  enable_activity_hooks()
  start_ticker()

  vim.api.nvim_create_user_command("EyeCareStart", function()
    M.opts.enabled = true
    start_ticker()
    vim.notify "👀 EyeCare started"
  end, {})

  vim.api.nvim_create_user_command("EyeCareStop", function()
    M.opts.enabled = false
    stop_ticker()
    if state.breaking then M.skip_break() end
    vim.notify "👀 EyeCare stopped"
  end, {})

  vim.api.nvim_create_user_command("EyeCareToggle", function()
    M.opts.enabled = not M.opts.enabled
    if M.opts.enabled then
      start_ticker()
    else
      stop_ticker()
    end
    vim.notify("👀 EyeCare " .. (M.opts.enabled and "enabled" or "disabled"))
  end, {})

  vim.api.nvim_create_user_command("EyeCareSkipBreak", function() M.skip_break() end, {})

  vim.api.nvim_create_user_command("EyeCareSnooze", function(args)
    local mins = tonumber(args.args) or M.opts.snooze_minutes
    M.snooze(mins)
  end, { nargs = "?" })

  vim.api.nvim_create_user_command("EyeCareSnooze5", function() M.snooze(5) end, {})
  vim.api.nvim_create_user_command("EyeCareSnooze10", function() M.snooze(10) end, {})
  vim.api.nvim_create_user_command("EyeCareSnooze20", function() M.snooze(20) end, {})
end

function M.statusline()
  if not M.opts.enabled then return "" end
  if state.breaking then
    local total = M.opts.break_seconds * 1000
    local rem = math.max(total - state.progress_ms, 0)
    return ("👀 %s"):format(fmt_time(rem))
  else
    local needed = M.opts.work_minutes * 60 * 1000
    local rem = math.max(needed - state.active_ms, 0)
    return ("👀 %s"):format(fmt_time(rem))
  end
end

function M.test_break()
  -- helper to trigger a break instantly for design/testing
  begin_break()
end

return M
