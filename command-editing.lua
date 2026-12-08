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

-- What zsh last reported about its command line, through OSC 7501 record
-- "rex-cmdline": "prompt", "selection" or "busy". nil if no zsh with
-- command-editing.zsh has reported in this pane. zsh reports from inside ssh
-- too, so this also covers a zsh on a server.
local function cmdline_state(ctx)
  if not ctx.block_id then return nil end
  local ok, st = pcall(terminal, ctx, "program_status")
  if not ok or not st or not st.records then return nil end
  for _, r in ipairs(st.records) do
    if r.id == "rex-cmdline" then return r.msg end
  end
  return nil
end

-- Cmd+A: at a zsh prompt, select the command being typed; else the whole pane.
rex.action{
  name  = "select_command_line",
  title = "Select Command Line",
  description = "At a zsh prompt, selects the typed command; otherwise selects everything in the pane.",
  run = function(ctx)
    local s = cmdline_state(ctx)
    if s == "prompt" or s == "selection" then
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
    if cmdline_state(ctx) == "selection" then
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
    if cmdline_state(ctx) == "selection" then
      terminal(ctx, "write", { data = "\27[27;9;120~" })
    end
  end,
}
rex.bind("cmd+x", "cut_command_line_selection")
