#!/bin/sh

set -eu

tab=$(printf '\t')
format="{session}${tab}{name}"

selected=$(
  sesh list --icons --hide-duplicates --format "$format" |
    fzf \
      --ansi \
      --no-sort \
      --delimiter="$tab" \
      --with-nth=2.. \
      --accept-nth=1 \
      --bind "ctrl-a:change-prompt(  )+reload(sesh list --icons --hide-duplicates --format '$format')" \
      --bind "ctrl-d:change-prompt(󰒓  )+reload(sesh list --icons --hide-duplicates --config --format '$format')" \
      --bind "ctrl-z:change-prompt(󰉋  )+reload(sesh list --icons --hide-duplicates --zoxide --format '$format')" \
      --bind "ctrl-f:change-prompt(  )+reload(fd -H -d 2 -t d -E .Trash . ~ | awk -v tab='$tab' '{ print \$0 tab \$0 }')" \
      --bind 'ctrl-o:toggle-preview' \
      --border=vertical \
      --input-border=bottom \
      --color=bg+:#292c3c,bg:#292c3c,border:#292c3c,input-border:#c6d0f5,preview-border:#c6d0f5 \
      --preview-window=down,80%,hidden \
      --preview "sesh preview {1}" \
      --height=100% \
      --header "  ctrl+a all · 󰒓  ctrl+d configs · 󰉋  ctrl+z zoxide ·   ctrl+f find · 󰈈  ctrl+o preview
      "
) || exit 0

test -n "$selected" || exit 0
exec sesh connect "$selected"
