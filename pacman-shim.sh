#!/bin/sh
# Stand-in for `pacman --query --owns <path>` (the manifest puts this first on PATH): succeeds only for
# MDM's programs inside the Flatpak, fails for everything else.
if [ "$#" -eq 3 ] && [ "$1" = "--query" ] && [ "$2" = "--owns" ]; then
  case "$3" in
    /app/bin/*) echo "$3 is owned by flatpak"; exit 0 ;;
  esac
fi
exit 1
