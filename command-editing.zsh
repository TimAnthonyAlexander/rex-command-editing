# rex-command-editing: Warp-style command line editing for zsh in Rex
# (command-editing.lua). Rex sends these keys while zsh is in the foreground:
#   Cmd+A  ESC [27;9;97~   select the whole command line
#   Cmd+C  ESC [27;9;99~   copy the selection   (only while one is active)
#   Cmd+X  ESC [27;9;120~  cut the selection    (only while one is active)
# While a selection is active, zsh keeps a marker file named after its PID in
# ~/.cache/rex/zsh-sel/, so Rex knows whether Cmd+C/X belong to zsh or to the pane.
# Source this BEFORE zsh-syntax-highlighting so it wraps these widgets too.

zmodload -F zsh/files b:zf_rm b:zf_mkdir 2>/dev/null
typeset -g _rex_sel_dir=~/.cache/rex/zsh-sel
typeset -g _rex_sel_file=$_rex_sel_dir/$$
typeset -gi _rex_sel=0
zf_mkdir -p $_rex_sel_dir 2>/dev/null

_rex-sel-on()  { _rex_sel=1; : >| $_rex_sel_file }
_rex-sel-off() { REGION_ACTIVE=0; _rex_sel=0; [[ -e $_rex_sel_file ]] && zf_rm -f $_rex_sel_file }
zshexit_functions+=(_rex-sel-off)

# The selected text, or nothing (returns 1) when there is no selection.
_rex-sel-text() {
  (( _rex_sel && REGION_ACTIVE )) || return 1
  local a=$(( MARK < CURSOR ? MARK : CURSOR )) b=$(( MARK > CURSOR ? MARK : CURSOR ))
  REPLY=${BUFFER[a+1,b]}
}

# Puts $1 on the clipboard: pbcopy on a Mac, else OSC 52 through the terminal.
_rex-clip() {
  if (( $+commands[pbcopy] )); then
    print -rn -- "$1" | pbcopy
  else
    printf '\e]52;c;%s\a' "$(print -rn -- "$1" | base64 | tr -d '\n')" > /dev/tty
  fi
}

# Cmd+A: select everything typed so far.
_rex-select-all() {
  (( ${#BUFFER} )) || return 0
  MARK=0
  CURSOR=${#BUFFER}
  REGION_ACTIVE=1
  _rex-sel-on
}
zle -N _rex-select-all
bindkey '\e[27;9;97~' _rex-select-all

# Removes the selection, if there is one. Returns 0 if it removed something.
_rex-delete-selection() {
  (( _rex_sel && REGION_ACTIVE )) || return 1
  local a=$(( MARK < CURSOR ? MARK : CURSOR )) b=$(( MARK > CURSOR ? MARK : CURSOR ))
  BUFFER=${BUFFER[1,a]}${BUFFER[b+1,-1]}
  CURSOR=$a
  _rex-sel-off
}

# Cmd+C: copy the selection and keep it selected.
_rex-copy() {
  local REPLY
  _rex-sel-text && _rex-clip "$REPLY"
}
zle -N _rex-copy
bindkey '\e[27;9;99~' _rex-copy

# Cmd+X: copy the selection, then remove it.
_rex-cut() {
  local REPLY
  _rex-sel-text || return 0
  _rex-clip "$REPLY"
  _rex-delete-selection
}
zle -N _rex-cut
bindkey '\e[27;9;120~' _rex-cut

# Backspace / Delete remove the selection, otherwise act as usual.
_rex-backward-delete-char() { _rex-delete-selection || zle .backward-delete-char -- "$@" }
_rex-delete-char()          { _rex-delete-selection || zle .delete-char -- "$@" }
zle -N backward-delete-char _rex-backward-delete-char
zle -N delete-char _rex-delete-char

# Typing or pasting replaces the selection.
_rex-self-insert()     { _rex-delete-selection; zle .self-insert -- "$@" }
_rex-bracketed-paste() { _rex-delete-selection; zle .bracketed-paste -- "$@" }
zle -N self-insert _rex-self-insert
zle -N bracketed-paste _rex-bracketed-paste

# Left / Right with a selection: jump to its start / end.
_rex-backward-char() {
  if (( _rex_sel && REGION_ACTIVE )); then
    CURSOR=$(( MARK < CURSOR ? MARK : CURSOR )); _rex-sel-off
  else
    zle .backward-char -- "$@"
  fi
}
_rex-forward-char() {
  if (( _rex_sel && REGION_ACTIVE )); then
    CURSOR=$(( MARK > CURSOR ? MARK : CURSOR )); _rex-sel-off
  else
    zle .forward-char -- "$@"
  fi
}
zle -N backward-char _rex-backward-char
zle -N forward-char _rex-forward-char

# Any other key drops the selection; a new or finished line never has one.
_rex-sel-pre-redraw() {
  (( _rex_sel )) || return 0
  [[ $LASTWIDGET == (_rex-select-all|_rex-copy) ]] && return 0
  _rex-sel-off
}
_rex-sel-reset() { (( _rex_sel )) && _rex-sel-off; return 0 }
autoload -Uz add-zle-hook-widget
add-zle-hook-widget zle-line-pre-redraw _rex-sel-pre-redraw
add-zle-hook-widget zle-line-init _rex-sel-reset
add-zle-hook-widget zle-line-finish _rex-sel-reset

# ---------------------------------------------------------------------------
# Click to move the cursor (Rex only).
# Rex doesn't do click-to-move at prompts itself, so while the command line has
# text, zsh turns on mouse reporting (SGR, mode 1000+1006) and handles clicks.
# A scroll tick, a drag, or a click with a modifier hands the mouse back to Rex
# until the next key, so scrolling and selecting still work (the first scroll
# tick or drag is swallowed). The empty prompt and running commands never have
# mouse reporting on.
# ---------------------------------------------------------------------------
if [[ $TERM_PROGRAM == rex ]]; then
  typeset -gi _rex_mouse=0 _rex_mouse_px=0 _rex_mouse_py=0

  # $1: 1 = mouse reporting on, 0 = off.
  _rex-mouse-set() {
    (( $1 == _rex_mouse )) && return 0
    _rex_mouse=$1
    if (( $1 )); then printf '\e[?1000h\e[?1006h' >/dev/tty
    else printf '\e[?1000l\e[?1006l' >/dev/tty; fi
  }

  # Handles one SGR mouse report: ESC [ < button ; column ; row (M|m).
  _rex-mouse() {
    local seq c
    while read -rsk1 c; do
      seq+=$c
      [[ $c == [Mm] ]] && break
      (( ${#seq} > 20 )) && return 0
    done
    local kind=${seq[-1]}
    local -a f=( ${(s:;:)seq[1,-2]} )
    local -i b=$f[1] x=$f[2] y=$f[3]

    if (( b != 0 )); then          # wheel, other button, or modifier held
      _rex-mouse-set 0
      return 0
    fi
    if [[ $kind == m ]]; then      # release: elsewhere than the press = a drag
      (( x != _rex_mouse_px || y != _rex_mouse_py )) && _rex-mouse-set 0
      return 0
    fi
    _rex_mouse_px=$x _rex_mouse_py=$y

    # Ask the terminal where the cursor is, then move by the difference.
    local pos
    printf '\e[6n' >/dev/tty
    read -rs -d R -t 1 pos </dev/tty || return 0
    pos=${pos##*\[}
    local -i cy=${pos%%;*} cx=${pos##*;}
    local -i new=$(( CURSOR + (y - cy) * COLUMNS + (x - cx) ))
    (( new < 0 )) && new=0
    (( new > ${#BUFFER} )) && new=${#BUFFER}
    CURSOR=$new
  }
  zle -N _rex-mouse
  bindkey '\e[<' _rex-mouse

  # After each key: reporting on while there is text, off on an empty line.
  _rex-mouse-pre-redraw() {
    [[ -z $KEYS || $LASTWIDGET == _rex-mouse ]] && return 0
    _rex-mouse-set $(( ${#BUFFER} > 0 ))
  }
  _rex-mouse-off() { _rex-mouse-set 0; return 0 }
  add-zle-hook-widget zle-line-pre-redraw _rex-mouse-pre-redraw
  add-zle-hook-widget zle-line-finish _rex-mouse-off
  precmd_functions+=(_rex-mouse-off)

  # Bar cursor while editing a command; Rex's default cursor (from its
  # settings) again before a command runs, so programs start from that.
  _rex-cursor-bar()     { printf '\e[6 q' >/dev/tty; return 0 }
  _rex-cursor-default() { printf '\e[0 q' >/dev/tty; return 0 }
  add-zle-hook-widget zle-line-init _rex-cursor-bar
  add-zle-hook-widget zle-line-finish _rex-cursor-default
fi
