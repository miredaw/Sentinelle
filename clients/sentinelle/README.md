# Sentinelle client

<img src="../../docs/images/app-desktop.webp" alt="The desktop app, connected" width="100%">

VPN client for Android, Windows, macOS and Linux, in one Flutter codebase.

Sign into a [Sentinelle panel](../../panel), paste a subscription link from any
panel, or paste raw configs. All three work at once and land in a single list of
locations.

```
Android   Xray, via a patched flutter_v2ray, on top of VpnService
Windows   sing-box, in proxy mode or a full TUN tunnel
macOS     sing-box, same two modes — TUN needs root, see below
Linux     sing-box, same again — GNOME for the system proxy
```

---

## Features

- **The Earth on the home page** — real photographs, day and night, with the
  route from you to the exit; plus a flat map of every location with live latency
- **Three kinds of source** — panel accounts, subscription URLs, pasted
  `vless://` / `vmess://` / `trojan://` / `ss://` configs, mixed freely
- **Leak guards** — force DNS through the tunnel, drop IPv6, block WebRTC's STUN
  discovery, silence mDNS/NetBIOS, optionally refuse QUIC; the app reports which
  are actually holding
- **Split tunnelling** — include or exclude apps (Android), or bind individual
  processes to their own exit (desktop)
- **SOCKS5 ports** — several local ports at once, each with its own exit,
  untouched by VPN mode (desktop)
- **Ad and tracker blocking** — in both modes and on the SOCKS5 ports
- **The exit you really have** — address, country, speed and usage, measured
  through the tunnel
- **Signed updates** — Windows downloads a new version in the background, checks
  its signature and leaves one press to install; see below
- **Recovery** — notices a dropped tunnel and reconnects with backoff; on
  Windows it can hold the system proxy closed so traffic fails rather than
  leaking
- **Home screen widget and quick settings tile** (Android), **system tray /
  menu bar with recent/favourite/fastest locations** (desktop)

---

## Building

You need [Flutter](https://docs.flutter.dev/get-started/install) with a Dart SDK
of at least **3.11.4**.

```bash
cd clients/sentinelle
flutter pub get
```

### Android

There are two product flavours and **`sideload` is the one you want**:

```bash
flutter build apk --release --flavor sideload
# → build/app/outputs/flutter-apk/app-sideload-release.apk
```

| Flavour | applicationId | Self-update | For |
|---|---|---|---|
| `sideload` | `app.veil.veil_client` | yes | handing the APK out yourself |
| `play` | `app.Mireda.Sentinelle` | removed | the maintainer's Google Play listing |

`--flavor` is required; there is no default Android build.

The `play` flavour exists because Google Play forbids an app it distributes from
updating itself, so that variant has the updater stripped in three places — the
manifest, `BuildConfig.SELF_UPDATE`, and a Dart flag. **If you fork this, change
the `play` applicationId in `android/app/build.gradle.kts`** or delete the
flavour; `app.Mireda.Sentinelle` belongs to the upstream listing.

For a debug run:

```bash
flutter run --flavor sideload
```

### Windows

```bash
flutter build windows --release
# → build/windows/x64/runner/Release/Sentinelle.exe
```

sing-box is not bundled. The app downloads it on first use, or you can point at
an existing binary in Settings.

### macOS

```bash
flutter build macos --release
# → build/macos/Build/Products/Release/Sentinelle.app
```

Needs Xcode. Without a Mac, push to GitHub and let
[`.github/workflows/macos.yml`](../../.github/workflows/macos.yml) do it — run
it from the Actions tab, or tag `v*` to get a release with a `.dmg` and `.zip`
attached.

**The App Sandbox is off, and has to be.** A sandboxed app cannot launch the
sing-box binary it downloaded, run `networksetup`, or open a utun device; all
three failures arrive as unexplained "operation not permitted" lines in the core
log. That rules out the Mac App Store, which is not where this is distributed.

**Opening it.** CI builds are ad-hoc signed, not notarised — there is no Apple
Developer account behind them — so macOS quarantines the download and refuses to
open it. Clear the flag once:

```bash
xattr -dr com.apple.quarantine /Applications/Sentinelle.app
```

**VPN mode needs root.** Proxy mode runs as an ordinary user; a full TUN tunnel
creates a utun device, which does not. The app cannot elevate itself the way it
does on Windows — doing that properly needs a privileged helper installed with
`SMAppService`, and that needs a Developer ID-signed build — so the honest
version is:

```bash
sudo /Applications/Sentinelle.app/Contents/MacOS/Sentinelle
```

A `sudo` session has root's home directory, so it starts signed out and with
default settings. That is the trade until there is a signed helper.

### Linux

```bash
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev \
  libstdc++-12-dev libayatana-appindicator3-dev libnotify-dev
flutter build linux --release
# → build/linux/x64/release/bundle/sentinelle
```

The last two packages belong to plugins rather than to Flutter: `tray_manager`
needs appindicator for the system tray, `local_notifier` needs libnotify for
desktop notifications. Both compile without them and then silently do nothing at
runtime, which is the failure worth avoiding.

[`.github/workflows/linux.yml`](../../.github/workflows/linux.yml) builds a
`.tar.gz` and a `.deb`. It runs on **ubuntu-22.04 deliberately**: a Flutter
binary links against the glibc it was built with and will not start on anything
older, so building on the newest runner would quietly drop Debian 12 and Ubuntu
22.04 users.

```bash
sudo apt install ./sentinelle_*_amd64.deb    # installs to /opt/sentinelle
```

Two things are narrower here than on the other desktops:

- **The system proxy is set through `gsettings`**, so it applies to GNOME and to
  apps that read the GNOME settings. On KDE or a bare WM, proxy mode still
  serves a working local proxy — nothing points the rest of the desktop at it,
  so aim apps at `127.0.0.1` yourself.
- **The tray needs a host that shows one.** GNOME 40+ dropped tray icons unless
  the AppIndicator extension is installed. The app checks whether its icon
  actually landed and falls back to quitting on window close rather than hiding
  into a tray that is not there.

VPN (TUN) mode needs root, the same as macOS:

```bash
sudo /opt/sentinelle/sentinelle
```

### Everything else, plus checks

`tool/build_release.ps1` builds every target and verifies the Play bundle has
not accidentally kept the updater:

```powershell
.\tool\build_release.ps1              # sideload + play + windows
.\tool\build_release.ps1 -Only sideload
```

---

## Signing

Debug-key builds are fine for local use. For anything you distribute:

Create `android/key.properties` — it is git-ignored, and it holds a password in
plain text, so keep it out of version control:

```properties
storeFile=my-upload-key.jks
storePassword=…
keyAlias=upload
keyPassword=…
```

Generate the keystore next to it:

```bash
keytool -genkeypair -v -keystore android/my-upload-key.jks \
  -keyalg RSA -keysize 4096 -validity 10000 -alias upload
```

Without `key.properties` the release build falls back to the debug key and still
works — it just cannot be published.

> **The sideload flavour deliberately uses the debug key**, and changing that
> would break every existing install. Android refuses an update whose signing
> certificate differs from the installed one, so a sideloaded app signed with a
> new key fails with "App not installed" and the user has to uninstall — losing
> their accounts — to recover. That makes `~/.android/debug.keystore` as
> important as any release key on this project. **Back it up.**

### Update signatures

`tool/sign_update.py` signs a release's platform, version and SHA-256. The
signature travels in the download link after a `#`, so a panel reached over plain
HTTP can still offer an update nobody could have swapped:

```bash
python tool/sign_update.py windows 1.8.1.21 SentinelleSetup-1.8.1.21.exe https://…
```

The public half of the key is in `lib/services/update_signature.dart`. **If you
fork this, make your own key** (`openssl genrsa -out update-signing.pem 3072`),
put its modulus there, and keep the private half out of the repository.

---

## How it works

### Two cores, on purpose

Android runs **Xray** through a fork of
[`flutter_v2ray`](https://github.com/blueboytm/flutter_v2ray), vendored at
`packages/flutter_v2ray` and wired in with `dependency_overrides`. Two changes
against upstream:

- the ongoing notification is repainted every second with live throughput,
  instead of being built once and never touched
- `setConnectionMode` stops the running service before switching between proxy
  and tunnel modes, because `AppConfigs.V2RAY_CONNECTION_MODE` is a process-wide
  static that upstream only ever sets

Windows and macOS run **sing-box**, which handles a TUN device and per-process
routing that Xray on desktop does not.

### Things that are not obvious

Collected here because each one cost real time to find, and they all present
identically — "the VPN says connected and nothing loads".

- **`useLegacyPackaging = true` is mandatory on Android.** `flutter_v2ray`
  *executes* `libtun2socks.so` with `ProcessBuilder` from `nativeLibraryDir`.
  Modern AGP leaves native libraries compressed inside the APK, so no real file
  is ever written there, the exec fails, and the plugin swallows it. The TUN
  device is still established, so Android reports a working VPN while nothing
  reads the fd. Debug builds hide this — AGP only defaults to non-legacy for
  release.
- **Xray routing must be `AsIs` on Android.** `IPIfNonMatch` pre-resolves
  hostnames through Xray's DNS inside the tunnel and retries on a four-second
  timeout.
- **`dns.servers` must be plain strings**, not objects. The plugin feeds them
  straight to `VpnService.Builder.addDnsServer`.
- **REALITY `dest` needs a small certificate chain.** `www.microsoft.com` has an
  8 KB chain that overflows REALITY's handshake buffer; no client can connect to
  an inbound configured that way. `www.cloudflare.com:443` works.
- **Turning the Windows system proxy off** needs
  `INTERNET_OPTION_PER_CONNECTION_OPTION`, not just `ProxyEnable=0` — WinINet
  keeps its own flag in `DefaultConnectionSettings` and readers follow that.
- **A port being open only means the core started.** Both engines prove the
  tunnel carries a real request before reporting "connected", because sing-box
  and Xray both bind their inbounds before speaking to the server.

### Layout

```
lib/
  main.dart              app root, theme, window and lifecycle
  state/app_state.dart   single source of truth
  models/                ServerConfig, Profile, LocationSource
  services/
    api.dart             panel client
    source_registry.dart accounts + subscriptions + pasted configs, merged
    geo/                 Natural Earth projection and country outlines
    vpn/
      android_engine.dart  Xray via flutter_v2ray
      desktop_engine.dart  sing-box
      socks_pool.dart      the extra SOCKS5 ports
      exit_lookup.dart     where the tunnel really comes out
      leak_guard.dart      DNS / IPv6 / WebRTC / LAN / QUIC probes
  screens/
  widgets/map/           the map is painted, not composed from widgets
  widgets/earth/         the Earth: camera, pictures, shaders/earth.frag
packages/flutter_v2ray/  vendored fork (MIT, Arshia Eihami)
tool/                    release build and screenshot scripts
test/                    220+ tests, including rendered map/screen checks
```

---

## Tests

```bash
flutter test
flutter analyze
```

Some tests dump PNGs so layout can be eyeballed:

```bash
VEIL_SHOT_DIR=/tmp/shots flutter test test/locations_screen_test.dart
```

Fonts are not available under `flutter test`, so text renders as boxes — judge
geometry and layout from those images, not typography.

---

## Licence

[GPL-3.0](../../LICENSE), except `packages/flutter_v2ray`, which stays MIT under
its original copyright (Arshia Eihami) with our patches on top.
