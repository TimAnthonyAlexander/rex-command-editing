# rex-command-editing

Warp-style command line editing for zsh in [Rex](https://www.superlogical.com/rex) on macOS.

<img src="docs/bar-cursor.png" alt="Bar cursor while typing a command" width="218"> <img src="docs/cmd-a-selection.png" alt="Cmd+A selects the typed command" width="192">

- **Cmd+A** selects the command you're typing
- **Backspace / Delete** remove the selection
- **Typing or pasting** replaces the selection
- **Cmd+C / Cmd+X** copy / cut the selection
- **← / →** jump to the start / end of the selection
- **Click** in the command to move the cursor there
- **Bar cursor** while you type a command

Outside a zsh prompt (vim, less, Claude Code), Cmd+A, Cmd+C and the mouse work as usual.

It works over ssh too, once the server has the zsh part (see [On servers](#on-servers-ssh)).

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

## On servers (ssh)

zsh tells Rex whether it is at a prompt with OSC 7501 status reports, and those pass through ssh. So a server only needs the zsh file; the Lua file stays on your Mac.

Copy the zsh file to the server:

```sh
scp ~/rex-command-editing/command-editing.zsh myserver:~/.rex-command-editing.zsh
```

On the server, add this line to `~/.zshrc`. With oh-my-zsh, put it after `source $ZSH/oh-my-zsh.sh`; with zsh-syntax-highlighting, before that:

```sh
[[ -r ~/.rex-command-editing.zsh ]] && source ~/.rex-command-editing.zsh
```

Then open a new Rex tab and ssh in.

The server's zsh knows it runs in Rex through `LC_TERMINAL=rex`, which `command-editing.zsh` exports on your Mac. macOS's ssh sends `LC_*` and Debian's and Ubuntu's sshd accept it by default. If yours doesn't, add `AcceptEnv LC_*` to `/etc/ssh/sshd_config` and restart sshd; without it, the server's zsh stays quiet and Rex treats it as a server without the zsh file.

On a server without the zsh file, Cmd+A selects the pane as before. Copying on a server goes through OSC 52.

## Notes

- **Click to move:** while the command line has text, zsh takes over the mouse. The first scroll or drag gives it back to Rex until your next key, so that one scroll tick or drag is lost.
- **Clicks feel slow sometimes?** Turn off cursor blinking (Settings → Terminal → Cursor → Blink speed → Off).
- **Cursor stays a block?** Turn off Force Cursor Style in the same settings.
- **Long commands** that wrap over several lines, and wide characters such as emoji, can make a click land a little off.
