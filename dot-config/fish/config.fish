#
# ░█▀▀░▀█▀░█▀▀░█░█
# ░█▀▀░░█░░▀▀█░█▀█
# ░▀░░░▀▀▀░▀▀▀░▀░▀
#
# A smart and user-friendly command line
# https://fishshell.com/

# Set initial working directory.
set -g IWD $PWD

if status is-interactive; and test "$HERDR_ENV" != "1"; and type -q herdr
    exec herdr
end
