#!/bin/sh
# Stand-in for `pacman --query --owns <path>` (see misterdownloadmanager.sh): succeeds only for
# MDM's programs inside the Flatpak, fails for everything else.
if [ "$#" -eq 3 ] && [ "$1" = "--query" ] && [ "$2" = "--owns" ]; then
  case "$3" in
    /app/lib/misterdownloadmanager/*|/app/bin/*) echo "$3 is owned by flatpak"; exit 0 ;;
  esac
fi
exit 1
