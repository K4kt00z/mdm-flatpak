#!/bin/sh
# Launcher for Mister Download Manager inside the Flatpak sandbox.
#
# MDM's "Update now" replaces its own programs when it thinks it was installed from the plain
# .tar.gz, which is what a program it finds outside /usr/bin and owned by no package manager looks
# like. /app is read-only and Flatpak does the updating, so a small `pacman` stand-in first on PATH
# answers "yes, a package manager owns this" for MDM's own programs only: MDM then leaves updates
# to the system, as it does for distribution packages.
PATH="/app/libexec/misterdownloadmanager:$PATH"
export PATH
exec /app/lib/misterdownloadmanager/misterdownloadmanager "$@"
