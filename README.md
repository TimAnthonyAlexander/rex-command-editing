# rex-command-editing

Warp-style command line editing for zsh in [Rex](https://www.superlogical.com/rex) on macOS.

- **Cmd+A** selects the command you're typing
- **Backspace / Delete** remove the selection
- **Typing or pasting** replaces the selection
- **Cmd+C / Cmd+X** copy / cut the selection
- **← / →** jump to the start / end of the selection
- **Click** in the command to move the cursor there
- **Bar cursor** while you type a command

Outside a zsh prompt (vim, less, Claude Code), Cmd+A, Cmd+C and the mouse work as usual.

zsh tells Rex whether it is at a prompt with OSC 7501 status reports, which pass through ssh. So it works on servers too, once their `~/.zshrc` sources `command-editing.zsh` (the Lua file is only needed on your Mac). On a server without it, Cmd+A selects the pane as before.

## Setup

```sh
git clone https://github.com/TimAnthonyAlexander/rex-command-editing.git ~/rex-command-editing
mkdir -p ~/.config/rex
ln -s ~/rex-command-editing/command-editing.lua ~/.config/rex/command-editing.lua
```

Add this line to `~/.config/rex/init.lua`:

```lua
require("command-editing")
```

Add this line to `~/.zshrc`, **before** zsh-syntax-highlighting if you use it:

```sh
source ~/rex-command-editing/command-editing.zsh
```

Then run `rex config reload` and open a new tab.

## Notes

- **Click to move:** while the command line has text, zsh takes over the mouse. The first scroll or drag gives it back to Rex until your next key, so that one scroll tick or drag is lost.
- **Clicks feel slow sometimes?** Turn off cursor blinking (Settings → Terminal → Cursor → Blink speed → Off).
- **Cursor stays a block?** Turn off Force Cursor Style in the same settings.
- **Over ssh** the script finds Rex through `LC_TERMINAL=rex`, which it exports locally and ssh passes on (`SendEnv LC_*` on macOS, `AcceptEnv LC_*` on Debian). Copying on a server goes through OSC 52.
- **Long commands** that wrap over several lines, and wide characters such as emoji, can make a click land a little off.
