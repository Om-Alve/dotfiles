local M = {}

M.opts = {
  enabled = true,
  work_minutes = 20,
  rest_seconds = 20,
  dim = 30,
  zindex = 200,
  border = "rounded",
  message = "Take a break.",
  refresh_ms = 100,
  postpone_ms_on_trigger = 1200,
  activaty_grace_ms = 8000,
  min_lines = 7,
  min_cols = 48,
}

local state = {
  active_ms = 0,
  last_activity = vim.loop.hrtime() / 1e6,
  ticker = nil,
  breaking = false,
  backdrop_buf = nil,
  backdrop_win = nil,
  card_buf = nil,
  card_win = nil,
  key_listener_ns = nil,
  break_timer = nil,
  progress_ms = 0,
}

local function get_curr_time_ms() return vim.loop.hrtime() / 1e6 end

local function get_win_size()
  local ui = vim.api.nvim_list_uis()[1]
  if not ui then return vim.o.columns, vim.o.lines end
  return ui.width, ui.height
end

local function hl(name, spec) pcall(vim.api.nvim_set_hl, 0, name, spec) end

local function win_setblend(win, val) pcall(vim.api.nvim_win_set_option, win, "winblend", val) end

local function close_win(win)
  if win and vim.api.nvim_win_is_valid(win) then pcall(vim.api.nvim_win_close, win, true) end
end

local function wipe_buf()
  if buf and vim.api.nvim_buf_is_valid(buf) then
    pcall(vim.api.nvim_buf_delete, buf, { force =  true })
  end
end

local function format_time(ms)
  local s = math.floor(ms / 1000)
  local m = math.floor(s / 60)
  s = s % 60
  return string.format("%02d:%02d", m, s)
end

local function mark_activity()
  state.last_activity  = get_curr_time_ms()
end

local function enable_activity_hooks()
  if state.key_listener_ns then return end
  --TODO Understand
  state.key_listener_ns = vim.api.nvim_create_namespace("eyecare_on_key")
  
  vim.on_key(function() mark_activity() end, state.key_listener_ns)
  --TODO doubt 
  vim.api.nvim_create_autocmd({"CursorMoved", "CursorMovedI", "InsertEnter", "BufEnter"}, {
      group = vim.api.nvim_create_augroup("eyecare_activity", {clear =  true}), callback=mark_activity
  })
end

local function create_backdrop()
  local cols, lines  = get_win_size()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_option_value("bufhidding", "wipe", {buf = buf})
  vim.api.nvim_set_option_value("buftype", "nofile", {buf=buf})
  hl('EyeCareBackdrop', {bg = '#000000'})
  
  local opts = {
    relative = "editor",
    row = 0,
    col = 0,
    width = cols,
    height = lines,
    style = "minimal"
  }

  if M.opts.zindex then opts.zindex = M.opts.zindex end
  
  local win = vim.api.nvim_open_win(buf, false, opts)
  vim.api.nvim_set_option_value("winhl", "Normal:EyeCareBackdrop", {win=win})
  win_setblend(win, M.opts.dim)
  return buf, win
  














