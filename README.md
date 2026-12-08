# mdm-flatpak

Flatpak packaging for [Mister Download Manager](https://github.com/anefzaoui/misterdownloadmanager)
(MDM), a GPL-3.0 download manager written in Rust.

- **App ID:** `io.github.anefzaoui.MisterDownloadManager`
- **Version:** 0.5.2
- **Runtime:** `org.gnome.Platform//51`. MDM's file dialogs load GTK 3, and the runtime ships `ffmpeg`, which MDM uses to merge video and audio.
- **Arch:** x86_64. Upstream publishes no Linux arm64 build for 0.5.2.

## How it is built

There are two manifests:

| Manifest | What it does | Browser integration |
|---|---|---|
| `io.github.anefzaoui.MisterDownloadManager.yml` | **From source** at the `v0.5.2` tag, offline, with Rust 1.98 from `org.freedesktop.Sdk.Extension.rust-stable//26.08` | Yes |
| `io.github.anefzaoui.MisterDownloadManager.binary.yml` | Repackages upstream's official x86_64 release tarball, pinned by the SHA-256 in upstream's `SHA256SUMS.txt`. Builds in a minute. | No |

The source build's crates are listed in `cargo-sources.json`, which is generated from upstream's
`Cargo.lock`. Regenerate it on every version bump, using
[flatpak-cargo-generator](https://github.com/flatpak/flatpak-builder-tools/tree/master/cargo):

```bash
python3 flatpak-cargo-generator.py path/to/misterdownloadmanager/Cargo.lock -o cargo-sources.json
```

Both manifests carry `x-checker-data` for
[flatpak-external-data-checker](https://github.com/flathub-infra/flatpak-external-data-checker).

## Build and install

```bash
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

```bash
flatpak-builder --user --install --force-clean --install-deps-from=flathub build-dir io.github.anefzaoui.MisterDownloadManager.yml
```

The first source build compiles about 1,000 crates and takes a while. Use the `.binary.yml`
manifest for a quick build without browser integration.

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
| `--filesystem=~/Downloads:create` | Fallback for desktops that set no Downloads folder. There Flatpak shares nothing for `xdg-download` and MDM still saves to `~/Downloads`, so without this its files would land in the sandbox's temporary filesystem and disappear when it quits. |
| `org.freedesktop.Notifications`, `org.kde.StatusNotifierWatcher` | Notifications and the tray icon |
| `org.freedesktop.ScreenSaver`, `org.gnome.SessionManager` | Keeping the system awake while downloads run |

To save outside `~/Downloads`, pick the folder in the app's dialog, which goes through the
document portal. To grant a folder permanently, use Flatseal or run:

```bash
flatpak override --user --filesystem=~/Videos io.github.anefzaoui.MisterDownloadManager
```

## Browser integration

The MDM extension, from the Chrome Web Store or addons.mozilla.org, talks to MDM through a
native messaging host, `misterdownloadmanager-nmhost`. Browsers start that program themselves,
outside any sandbox, so three things are needed. The patch `patches/0001-flatpak-browser-integration.patch`
handles the first two, and the manifest's permissions handle the third.

1. **A program the browser can run.** `/app/bin/...` only exists inside the sandbox. In a
   Flatpak, the helper writes a launcher script to
   `~/.var/app/io.github.anefzaoui.MisterDownloadManager/data/misterdownloadmanager/browser-host/misterdownloadmanager-nmhost`,
   which has the same path inside and outside the sandbox. The script runs
   `flatpak run --command=misterdownloadmanager-nmhost io.github.anefzaoui.MisterDownloadManager`,
   and the browser's host manifest names it.
2. **The host's config folder.** Inside the sandbox, `XDG_CONFIG_HOME` is the app's own folder,
   so manifests for Chromium-based browsers are written to the host's `~/.config` instead
   (`HOST_XDG_CONFIG_HOME` when set).
3. **Write access to just the manifest folders**, not the browser profiles:

   | Browser | Folder |
   |---|---|
   | Firefox, Zen, Floorp, Waterfox | `~/.mozilla/native-messaging-hosts` |
   | LibreWolf | `~/.librewolf/native-messaging-hosts` |
   | Chrome | `~/.config/google-chrome/NativeMessagingHosts` |
   | Chromium | `~/.config/chromium/NativeMessagingHosts` |
   | Edge | `~/.config/microsoft-edge/NativeMessagingHosts` |
   | Brave | `~/.config/BraveSoftware/Brave-Browser/NativeMessagingHosts` |
   | Vivaldi | `~/.config/vivaldi/NativeMessagingHosts` |

   Flatpak creates these folders on first run, whether or not the browser is installed. For
   another browser (Opera, a beta channel), grant its folder and restart MDM:

   ```bash
   flatpak override --user --filesystem=xdg-config/google-chrome-beta/NativeMessagingHosts:create io.github.anefzaoui.MisterDownloadManager
   ```

The helper inside its sandbox reads MDM's `ipc.json` (port and token) from the shared data folder.
It then reaches the running app over `127.0.0.1`, since both share the network. If MDM isn't
running, the helper starts it.

**Not supported:** browsers installed as a Flatpak or Snap. Their sandbox can't start
`flatpak run`. Upstream doesn't support those either.

## Notes and known limitations

- **Self-update is handed to Flatpak.** MDM's "Update now" replaces its own files when it thinks
  it came from the plain `.tar.gz`. In a Flatpak `/app` is read-only, so the manifest puts a tiny
  `pacman` stand-in (`pacman-shim.sh`) first on `PATH`.
  The stand-in answers "owned by a package manager" for MDM's own programs only, and MDM then
  leaves updates to the system, as it does for `.deb` and `.rpm` installs. Update with
  `flatpak update`.
- **The patch is meant to go upstream.** It is about 70 lines, does nothing outside a Flatpak
  (`FLATPAK_ID` plus `/.flatpak-info`), and is gated to Linux. Once upstream carries it, drop the
  `patch` source.

## Tested

Built with flatpak-builder 1.4.2 against GNOME 51 on Ubuntu 24.04. Both manifests build. The
source build was tested installed:

- `desktop-file-validate` and `appstreamcli validate` pass.
- `misterdownloadmanager-cli get` downloaded a 48 MB file into `~/Downloads` on the host, and its
  SHA-256 checked out.
- The GUI starts under Xvfb with no errors (screenshot without a window manager:
  [docs/screenshot-xvfb.png](docs/screenshot-xvfb.png)).
- **Browser integration, end to end.** A script played the browser: it read the host manifest,
  ran the program it names from outside the sandbox, and exchanged native messaging frames.
  - On start, MDM wrote manifests to the host's `~/.config/google-chrome/NativeMessagingHosts`
    and `~/.mozilla/native-messaging-hosts`, naming the launcher in its data folder.
  - Chrome-style call: `hello` got MDM's capture rules, and a download request got `{"ok":true}`,
    with MDM's Download File Info dialog opening for that URL.
  - Firefox-style call with MDM closed: the helper started MDM and delivered the download.
- The `pacman` stand-in says yes for `/app/bin/misterdownloadmanager` and no for anything else.

Not tested: a real Chrome or Firefox with the store extension installed.

## License

The packaging in this repository (the Flatpak manifests, `pacman-shim.sh`, the `.desktop` file
and the generated `cargo-sources.json`) is licensed under the
[GNU Affero General Public License v3.0](LICENSE).

Some files keep their own licence:

- `patches/0001-flatpak-browser-integration.patch` changes Mister Download Manager's code, so it
  is under MDM's licence, GPL-3.0-or-later, and can be taken upstream as is.
- The metainfo file's metadata is CC0-1.0, as Flathub requires.
- The icons are Mister Download Manager's, under its licence.

Mister Download Manager itself is GPL-3.0-or-later; see its
[repository](https://github.com/anefzaoui/misterdownloadmanager).
