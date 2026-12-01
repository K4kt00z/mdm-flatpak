# mdm-flatpak

Flatpak packaging for [Mister Download Manager](https://github.com/anefzaoui/misterdownloadmanager)
(MDM), a GPL-3.0 download manager written in Rust.

- **App ID:** `io.github.anefzaoui.MisterDownloadManager`
- **Version:** 0.5.2
- **Runtime:** `org.gnome.Platform//51`. MDM's file dialogs load GTK 3, and the runtime ships `ffmpeg`, which MDM uses to merge video and audio.
- **Arch:** x86_64. Upstream publishes no Linux arm64 build for 0.5.2.

## How it is built

The manifest repackages upstream's official Linux release tarball
(`MisterDownloadManager-0.5.2-linux-x86_64.tar.gz`). The tarball is built by upstream's GitHub
Actions and pinned here by the SHA-256 that upstream publishes in `SHA256SUMS.txt`. Nothing is
compiled. The `x-checker-data` block lets
[flatpak-external-data-checker](https://github.com/flathub-infra/flatpak-external-data-checker)
propose updates when upstream tags a new release.

## Build and install

```bash
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

```bash
flatpak-builder --user --install --force-clean --install-deps-from=flathub build-dir io.github.anefzaoui.MisterDownloadManager.yml
```

```bash
flatpak run io.github.anefzaoui.MisterDownloadManager
```

The command-line tools are included as well:

```bash
flatpak run --command=misterdownloadmanager-cli io.github.anefzaoui.MisterDownloadManager --help
```

To make a single-file bundle that can be installed on another machine:

```bash
flatpak-builder --repo=repo --force-clean build-dir io.github.anefzaoui.MisterDownloadManager.yml
```

```bash
flatpak build-bundle repo mdm.flatpak io.github.anefzaoui.MisterDownloadManager --runtime-repo=https://dl.flathub.org/repo/flathub.flatpakrepo
```

## Sandbox permissions

| Permission | Why |
|---|---|
| `--share=network` | Downloading |
| `--socket=x11`, `--socket=wayland`, `--device=dri`, `--share=ipc` | The OpenGL window. Upstream uses XWayland by default, so X11 is a full socket. |
| `--socket=pulseaudio` | Sound when a download finishes |
| `--filesystem=xdg-download` | The default save folder, `~/Downloads` |
| `org.freedesktop.Notifications`, `org.kde.StatusNotifierWatcher` | Notifications and the tray icon |
| `org.freedesktop.ScreenSaver`, `org.gnome.SessionManager` | Keeping the system awake while downloads run |

To save outside `~/Downloads`, pick the folder in the app's dialog, which goes through the
document portal. To grant a folder permanently, use Flatseal or run:

```bash
flatpak override --user --filesystem=~/Videos io.github.anefzaoui.MisterDownloadManager
```

## Notes and known limitations

- **Self-update is handed to Flatpak.** MDM's "Update now" replaces its own files when it thinks
  it came from the plain `.tar.gz`. In a Flatpak `/app` is read-only, so the launcher
  (`misterdownloadmanager.sh`) puts a tiny `pacman` stand-in (`pacman-shim.sh`) first on `PATH`.
  The stand-in answers "owned by a package manager" for MDM's own programs only, and MDM then
  leaves updates to the system, as it does for `.deb` and `.rpm` installs. Update with
  `flatpak update`.
- **Browser integration is not wired up.** The extension talks to MDM through a native messaging
  host (`misterdownloadmanager-nmhost`). A sandboxed app can't register that host in the browser's
  real config folders, and the browser couldn't run `/app/...` paths anyway. The extensions are
  shipped in `/app/share/misterdownloadmanager/` for reference. Upstream says Flatpak browsers
  aren't supported either.
- **Not built from source.** A from-source build is possible: Rust 1.98 from
  `org.freedesktop.Sdk.Extension.rust-stable//26.08`, `llvm22` for bindgen, and a
  `cargo-sources.json` generated from upstream's `Cargo.lock` with
  [flatpak-cargo-generator](https://github.com/flatpak/flatpak-builder-tools/tree/master/cargo).
  That would be needed before submitting to Flathub.

## Tested

Built with flatpak-builder 1.4.2 against GNOME 51 on Ubuntu 24.04, then:

- `desktop-file-validate` and `appstreamcli validate` pass.
- `misterdownloadmanager-cli get` downloaded a 48 MB file into `~/Downloads` on the host, and its
  SHA-256 checked out.
- The GUI starts under Xvfb with no errors (screenshot without a window manager:
  [docs/screenshot-xvfb.png](docs/screenshot-xvfb.png)).
- The `pacman` stand-in says yes for `/app/lib/misterdownloadmanager/misterdownloadmanager` and no
  for anything else.
