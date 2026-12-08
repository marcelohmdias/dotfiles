#!/bin/sh
exec "${HERDR_BIN_PATH:-herdr}" plugin pane open \
  --plugin dotfiles.sesh-picker \
  --entrypoint picker
