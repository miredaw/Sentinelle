<div align="center">

<img src="docs/images/hero.webp" alt="Sentinelle: the management panel, the desktop app and the phone app side by side" width="100%">

<br><br>

[![Release](https://img.shields.io/github/v/release/miredaw/Sentinelle?style=flat-square&color=3fd6b8&labelColor=0b1517)](https://github.com/miredaw/Sentinelle/releases/latest)
[![Android](https://img.shields.io/github/actions/workflow/status/miredaw/Sentinelle/android.yml?style=flat-square&label=android&labelColor=0b1517)](https://github.com/miredaw/Sentinelle/actions/workflows/android.yml)
[![Windows](https://img.shields.io/github/actions/workflow/status/miredaw/Sentinelle/windows.yml?style=flat-square&label=windows&labelColor=0b1517)](https://github.com/miredaw/Sentinelle/actions/workflows/windows.yml)
[![macOS](https://img.shields.io/github/actions/workflow/status/miredaw/Sentinelle/macos.yml?style=flat-square&label=macos&labelColor=0b1517)](https://github.com/miredaw/Sentinelle/actions/workflows/macos.yml)
[![Linux](https://img.shields.io/github/actions/workflow/status/miredaw/Sentinelle/linux.yml?style=flat-square&label=linux&labelColor=0b1517)](https://github.com/miredaw/Sentinelle/actions/workflows/linux.yml)
[![Licence](https://img.shields.io/badge/licence-GPL--3.0-3fd6b8?style=flat-square&labelColor=0b1517)](LICENSE)

**[Download the apps](https://sentinelle.mireda.app)** &nbsp;·&nbsp;
**[Install the panel](#run-your-own)** &nbsp;·&nbsp;
**[All releases](https://github.com/miredaw/Sentinelle/releases)**

</div>

<br>

Sentinelle is a self-hosted VPN in three parts: a **panel** that runs the service,
**apps** for the people who use it, and **ipxtun**, a tunnel for getting traffic
out of a filtered network. Each part also works without the other two.

| | What it is | Built with |
|---|---|---|
| [**Panel**](panel) | Users, inbounds, quotas, subscriptions and resellers | Python, React |
| [**Apps**](clients/sentinelle) | Android, Windows, macOS and Linux | Flutter |
| [**ipxtun**](ipxtun) | Encrypted tunnel over raw IP or ICMP | Go |

<br>

## The app

<img src="docs/images/app-desktop.webp" alt="Desktop app connected from France to Tokyo, with the route drawn over a photographic Earth" width="100%">

The home page is the real Earth, day and night, with your route drawn on it. The
address and country it shows are measured through the tunnel, so you see where
you actually come out.

<table>
<tr>
<td width="50%"><img src="docs/images/app-locations.webp" alt="Locations page: a list with live latency beside a world map"></td>
<td width="50%"><img src="docs/images/app-socks5.webp" alt="SOCKS5 page: four local ports, each coming out in a different country"></td>
</tr>
<tr>
<td valign="top"><b>Every location, with live latency.</b> Panel accounts, subscription links and pasted configs share one list.</td>
<td valign="top"><b>Several exits at once.</b> Each local SOCKS5 port has a country of its own, separate from the main connection.</td>
</tr>
</table>

- **Kill switch and leak guards** for DNS, IPv6, WebRTC, LAN and time zone. The app
  tests each one and tells you which are holding.
- **Split tunnelling**, and on desktop a separate exit for each program.
- **Ad and tracker blocking** built in.
- **Signed updates.** Windows downloads a new version in the background, checks its
  signature and leaves you one button.
- **VLESS, VMess, Trojan and Shadowsocks**, with REALITY or TLS.

<img src="docs/images/app-phone.webp" alt="Android app: ready to connect, connected to Istanbul, and the locations page" width="100%">

<br>

## The panel

<img src="docs/images/panel-dashboard.webp" alt="Panel dashboard: a route map with latency to every exit, people online, traffic and server load" width="100%">

<table>
<tr>
<td width="50%"><img src="docs/images/panel-users.webp" alt="Users page with data used, expiry, devices and one user's details"></td>
<td width="50%"><img src="docs/images/panel-inbounds.webp" alt="Inbounds grouped by the country websites see"></td>
</tr>
<tr>
<td valign="top"><b>Users.</b> Data quota, expiry, device and speed limits. Each person gets a link, an app login, or both.</td>
<td valign="top"><b>Inbounds.</b> Sorted by where they come out, with every hop on the way.</td>
</tr>
<tr>
<td><img src="docs/images/panel-traffic.webp" alt="Traffic page with a 24 hour chart and top users"></td>
<td><img src="docs/images/panel-light.webp" alt="The same dashboard in the light theme"></td>
</tr>
<tr>
<td valign="top"><b>Traffic.</b> For the whole server and for each user.</td>
<td valign="top"><b>Light and dark.</b> Nothing loads from a CDN, so it opens on filtered networks too.</td>
</tr>
</table>

- **Resellers and admins.** A reseller sells from the capacity you give them and never
  sees anyone else's customers.
- **Xray, handled.** The panel installs it, writes its config and restarts it when
  something changes.
- **Tunnels between servers** with backhaul, frp, gost, rathole, HAProxy or iptables.

<sub>The people, addresses and numbers in these pictures are made up.</sub>

<br>

## ipxtun

A tunnel between two Linux servers that needs no TCP or UDP port. It carries
traffic in raw IP packets or ICMP echo replies, encrypted with AES-256-GCM, and
forwards ports over the top. It has no dependencies and no licence server.
[Read how to set it up](ipxtun/README.md).

```mermaid
flowchart LR
    A["Apps<br/>phone and desktop"] -->|"VLESS · VMess · Trojan · Shadowsocks"| X["Xray"]
    A -.->|"sign in, configs, quota"| P["Panel"]
    P -->|"writes config, counts traffic"| X
    R["Server in a filtered network"] <==>|"ipxtun, optional"| X
    A -->|"when the direct way is blocked"| R
    X --> W(("Internet"))
```

<br>

## Run your own

On a Linux server with a public IP and Python 3.10 or newer:

```bash
git clone https://github.com/miredaw/Sentinelle.git
cd Sentinelle/panel
python3 -m venv venv && ./venv/bin/pip install -r requirements.txt
./venv/bin/python app.py
```

1. Open `http://your-server:5000` and sign in as `admin` with the password it printed.
2. Add an inbound. VLESS with REALITY is a good first one.
3. Add a user, then give them the link or the app login.

| Guide | |
|---|---|
| [Panel](panel/README.md) | Service, TLS, settings and backups |
| [Apps](clients/sentinelle/README.md) | Building for each system, signing, how it works |
| [ipxtun](ipxtun/README.md) | Profiles, keys and deployment |

### Before you open it to anyone

- **The first login is `admin` with a random password**, printed once when the
  panel first starts. Set `ADMIN_PASSWORD` beforehand to choose your own.
- **The panel stores VPN passwords in clear text**, deliberately: an operator has
  to be able to read a customer's password back to them. Treat the database as a
  secret, and take backups accordingly.
- **Put TLS in front of the panel.** It ships plain HTTP on port 5000 and expects
  a reverse proxy. Credentials cross the network on every sign-in.
- **`ipxtun` needs `CAP_NET_RAW` or root**, because it writes raw IP packets. Its
  pre-shared key is the only thing authenticating a peer; generate a fresh one
  per deployment with `openssl rand -base64 32`.
- The example configs in `ipxtun/configs/` use RFC 5737 documentation addresses
  (`203.0.113.x`, `198.51.100.x`) and placeholder keys. They will not work until
  you put your own values in.

<br>

## Licence

[GPL-3.0](LICENSE). If you distribute a modified version, the source has to go
with it, including if you run a modified panel as a service for other people.

Third-party components keep their own licences:

| Component | Licence | Where |
|---|---|---|
| [Xray-core](https://github.com/XTLS/Xray-core) | MPL-2.0 | downloaded by the panel at runtime; bundled in the Android client as `libv2ray.aar` |
| [sing-box](https://github.com/SagerNet/sing-box) | GPL-3.0 | downloaded by the Windows client on first run |
| [flutter_v2ray](https://github.com/blueboytm/flutter_v2ray) by Arshia Eihami | MIT | vendored and patched at `clients/sentinelle/packages/flutter_v2ray` |
| [Natural Earth](https://www.naturalearthdata.com/) country outlines | public domain | the client's world map |
| Earth photographs: NASA, [Solar System Scope](https://www.solarsystemscope.com/textures/) | CC BY 4.0 | `clients/sentinelle/assets/earth` |
| Red Hat Display, Text and Mono | OFL-1.1 | `panel/static/vendor` |

The `flutter_v2ray` fork is not upstream. It repaints the ongoing notification
with live throughput, and adds `setConnectionMode` so switching between proxy
and tunnel modes stops the previous service first. Both changes are described
in the client README.

<br>

<div align="center">
<img src="docs/images/logo.webp" alt="" width="56"><br>
<sub><a href="https://sentinelle.mireda.app">sentinelle.mireda.app</a></sub>
</div>
