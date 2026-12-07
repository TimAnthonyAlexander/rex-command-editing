-- rex-command-editing: Cmd+A / Cmd+C / Cmd+X for the zsh command line in Rex.
-- Load it from ~/.config/rex/init.lua with:  require("command-editing")
-- zsh side: command-editing.zsh

-- Calls a method of the terminal block the action runs on, such as "write".
local function terminal(ctx, method, args)
  return rex.call("block.method", {
    session_id = ctx.session_id,
    block_id   = ctx.block_id,
    method     = method,
    args       = args or {},
  })
end

local SEL_DIR = (os.getenv("HOME") or "") .. "/.cache/rex/zsh-sel/"

-- The PID of the zsh in the foreground of the pane, or nil.
local function foreground_zsh(ctx)
  if not ctx.block_id then return nil end
  local proc = terminal(ctx, "process")
  local fg = proc and proc.foreground
  if fg and fg.name == "zsh" then return fg.pid end
  return nil
end

-- True while that zsh has a command-line selection (it keeps a marker file).
local function zsh_has_selection(pid)
  local f = pid and io.open(SEL_DIR .. pid, "r")
  if f then f:close() return true end
  return false
end

-- Cmd+A: at a zsh prompt, select the command being typed; else the whole pane.
rex.action{
  name  = "select_command_line",
  title = "Select Command Line",
  description = "At a zsh prompt, selects the typed command; otherwise selects everything in the pane.",
  run = function(ctx)
    if foreground_zsh(ctx) then
      terminal(ctx, "write", { data = "\27[27;9;97~" })
    else
      rex.client.queue("pane.select_all")
    end
  end,
}
rex.bind("cmd+a", "select_command_line")

-- Cmd+C: copy zsh's command-line selection if there is one; else the pane's.
rex.action{
  name  = "copy_command_line_selection",
  title = "Copy (Command Line Aware)",
  description = "Copies zsh's command-line selection if there is one, otherwise the pane's selection.",
  run = function(ctx)
    if zsh_has_selection(foreground_zsh(ctx)) then
      terminal(ctx, "write", { data = "\27[27;9;99~" })
    else
      rex.client.queue("pane.copy")
    end
  end,
}
rex.bind("cmd+c", "copy_command_line_selection")

-- Cmd+X: cut zsh's command-line selection if there is one; else do nothing.
rex.action{
  name  = "cut_command_line_selection",
  title = "Cut Command Line Selection",
  description = "Copies zsh's command-line selection and removes it.",
  run = function(ctx)
    if zsh_has_selection(foreground_zsh(ctx)) then
      terminal(ctx, "write", { data = "\27[27;9;120~" })
    end
  end,
}
rex.bind("cmd+x", "cut_command_line_selection")
