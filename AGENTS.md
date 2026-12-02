# AGENTS.md — RustDesk + Tailscale remote desktop, set up by an AI agent

This file is the runbook for an AI coding agent (Claude Code, Codex, Cursor, Gemini CLI, Copilot, …)
that a person has asked to **set up remote desktop access** on their machine using
**RustDesk over Tailscale**. Follow it top to bottom. It is written so the whole setup can be done
by the agent, with the human only doing the few things that must stay human (logins, passwords,
physical/BIOS steps, OS permission dialogs).

Talk to the user **in the language they use**. Keep them informed with one short line per phase.

---

## 0. Goal and "done" criteria

The user wants to control a computer (**host**) from another device (**client**: Android, iPad,
another PC). Final architecture:

```
client: Tailscale + RustDesk  ── WireGuard (Tailscale) ──▶  host: Tailscale + RustDesk (direct IP, port 21118)
```

The setup is **done** when every item is true and you have shown the evidence:

| # | Check | How to verify on the host |
|---|---|---|
| D1 | Tailscale running, logged in, has a 100.x IP | `tailscale ip -4` prints `100.x.y.z` |
| D2 | RustDesk installed and auto-starts | Linux `systemctl is-enabled rustdesk` = enabled · Windows `Get-Service RustDesk` StartType Automatic · macOS app in Login Items |
| D3 | Permanent password set | user confirms they know it (never print it after the user has seen it once) |
| D4 | Direct IP access on | Linux `grep direct-server ~/.config/rustdesk/RustDesk2.toml` = `'Y'` · listening: `ss -ltn \| grep 21118` / `Get-NetTCPConnection -LocalPort 21118` |
| D5 | Host never sleeps | Linux `systemctl is-enabled suspend.target` = masked · Windows `powercfg /q` standby AC = 0 |
| D6 | (Linux) X11 session + auto-login | `loginctl show-session $(loginctl \| awk '/seat0/{print $1}') -p Type` = x11 |
| D7 | A display exists even with monitor off (only if user needs headless) | `DISPLAY=:0 xrandr --listmonitors` shows ≥1 monitor |
| D8 | Port 21118 not exposed outside Tailscale (if host has a public IP) | ufw/firewall rule present (see §5.7) |
| D9 | User connected from the client and saw the desktop | user confirms |

Finish with the **report** in §9.

---

## 1. Hard rules (safety)

1. **Never type, guess, store or echo the user's OS/sudo password, Tailscale password, or SSO credentials.**
   If a command needs `sudo` and `sudo -n true` fails, ask the user to run that exact command
   themselves (in Claude Code they can type `! sudo -v` once to cache sudo for a few minutes,
   then you continue), or to run the provided script interactively.
2. **RustDesk permanent password:** either the user types it themselves (preferred:
   `sudo rustdesk --password '<their password>'` run by them), or — only if they ask you to —
   generate a strong random one (≥16 chars), set it, show it **once**, and tell them to save it
   in a password manager. Never write it to a file, commit, log, or later message.
3. **Tailscale auth keys** (`tskey-…`) are secrets. If the user gives one, use it in a single
   command and do not repeat it.
4. **Do not lock the user out.** Before enabling any firewall, add an allow rule for SSH.
   Before restarting the display manager or rebooting, ask for explicit approval and say what
   closes (all GUI apps, possibly this agent if it runs inside the GUI session).
   Check: `ps -o args= -p $PPID` / `echo $SSH_CONNECTION` to know if you are inside the GUI.
5. **Ask before** anything that changes login/security behaviour: auto-login, disabling Wayland,
   firewall changes, masking sleep targets, writing Xorg config. Explain the trade-off in one line.
6. **Back up before editing system files** (`cp -n file file.before-rustdesk-setup`).
7. Do not open router port-forwarding, do not install anything from sources other than the
   official vendors (tailscale.com, github.com/rustdesk/rustdesk releases, OS package managers,
   winget/brew), and do not disable OS security features beyond what this file lists.
8. Be idempotent: check state first, skip steps already done, report "already done".

---

## 2. Ask the user first (one message, then proceed)

Collect only what you cannot detect:

1. **Which device is the host** (this machine?) and **which clients** (Android / iPad / PC)?
2. Will the host be used **with the monitor off / unplugged**? (→ headless step)
3. Is this a **shared/physical-access** place (lab, office)? (→ affects auto-login advice)
4. RustDesk password: **they type it** or **you generate it**?
5. Do they already have a **Tailscale account**? If not, they create one at https://tailscale.com (free).

Defaults if the user says "just do it": host = this machine, headless = yes on Linux+NVIDIA,
auto-login = yes, firewall = yes, user types the password.

---

## 3. Detect the environment

Run read-only commands and summarise in one or two lines.

**Linux**
```bash
. /etc/os-release; echo "$ID $VERSION_ID"; uname -m
echo "session=$XDG_SESSION_TYPE desktop=$XDG_CURRENT_DESKTOP"
cat /etc/X11/default-display-manager 2>/dev/null || systemctl status display-manager --no-pager | head -2
command -v tailscale rustdesk nvidia-smi ufw firewall-cmd sshd 2>/dev/null
tailscale ip -4 2>/dev/null; sudo -n true 2>/dev/null && echo "sudo: cached" || echo "sudo: needs password"
ip -4 -br addr | grep -v '^lo'          # public IP on an interface? (→ §5.7 matters)
DISPLAY=:0 xrandr --listmonitors 2>/dev/null | head -1
```

**Windows (PowerShell)**
```powershell
[Environment]::OSVersion.Version; $env:PROCESSOR_ARCHITECTURE
Get-Command winget, tailscale -ErrorAction SilentlyContinue
Test-Path "$env:ProgramFiles\RustDesk\rustdesk.exe"; Get-Service RustDesk -ErrorAction SilentlyContinue
([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')
```

**macOS**
```bash
sw_vers; uname -m; command -v brew tailscale; ls /Applications | grep -iE 'rustdesk|tailscale'
```

Pick the matching section: **§5 Linux host**, **§6 Windows host**, **§7 macOS host**. Then **§8 clients**.

---

## 4. Fast path: the bundled scripts

If the user is happy with defaults and can type sudo/admin passwords, the simplest correct path is
to have **the user** run the interactive script (it asks Y/n per step and prints the result):

- Linux (Ubuntu/Debian + GDM): `sudo bash scripts/setup-linux-host.sh`
- Windows: double-click `scripts\setup-windows-host.bat` (or run `scripts\setup-windows-host.ps1` as admin)

These scripts prompt via `/dev/tty` / `Read-Host`, so **you cannot drive them non-interactively**.
After the user finishes, run the §0 checks yourself and fix anything missing with §5/§6.
Otherwise, perform the steps below directly.

---

## 5. Linux host

Package-manager mapping: Debian/Ubuntu `apt`, Fedora/RHEL `dnf`, Arch `pacman`, openSUSE `zypper`.
Commands below show `apt`; translate as needed.

### 5.1 Tailscale
```bash
command -v tailscale || curl -fsSL https://tailscale.com/install.sh | sh   # official, all distros
sudo systemctl enable --now tailscaled
tailscale ip -4 || sudo tailscale up            # prints a login URL
```
`tailscale up` blocks until the user logs in. Run it in the background or with a timeout, **show
the URL to the user**, ask them to open it on any device and log in with the account they will
use on the clients, then poll `tailscale ip -4` until it returns an address.
Alternative: user gives an auth key → `sudo tailscale up --auth-key=tskey-…` (secret; don't echo).

Tell the user to disable key expiry for this host:
admin console → Machines → host → `⋯` → **Disable key expiry** (otherwise access stops after 180 days).

### 5.2 RustDesk
Latest release `.deb`/`.rpm` from GitHub (assets: `rustdesk-<ver>-x86_64.deb`, `-aarch64.deb`,
`-0.x86_64.rpm`, …):
```bash
ARCH=$(uname -m | sed 's/arm64/aarch64/')
URL=$(curl -fsSL https://api.github.com/repos/rustdesk/rustdesk/releases/latest \
  | python3 -c "import json,re,sys;print(next(a['browser_download_url'] for a in json.load(sys.stdin)['assets'] if re.fullmatch(r'rustdesk-[\d.]+-$ARCH\.deb',a['name'])))")
TMP=$(mktemp -d); curl -fL -o "$TMP/rustdesk.deb" "$URL" && sudo apt install -y "$TMP/rustdesk.deb"
sudo systemctl enable --now rustdesk
```
Flatpak/AppImage builds cannot run as a system service — prefer the native package.

### 5.3 Password + direct IP access
RustDesk's CLI needs root and an installed, running service:
```bash
sudo rustdesk --password '<password>'          # see §1 rule 2 about who types this
sudo rustdesk --option direct-server Y         # enables direct IP access on TCP/UDP 21118
rustdesk --get-id                              # RustDesk ID (fallback when Tailscale is off)
```
Verify D4. If `--option` fails on an older build, tell the user: RustDesk window → `⋮` → Settings →
Security → unlock → **Enable direct IP access**.

### 5.4 X11 + auto-login (display manager)
RustDesk on Linux is reliable on **X11**; on Wayland it needs per-session screen-share approval and
cannot control the login screen.

- **GDM** (`/etc/gdm3/custom.conf` on Debian/Ubuntu, `/etc/gdm/custom.conf` on Fedora/Arch), section `[daemon]`:
  ```ini
  WaylandEnable=false
  AutomaticLoginEnable=true
  AutomaticLogin=<linux user>
  ```
  Edit by replacing commented/existing keys inside `[daemon]` (the script's `ini_set` helper in
  `scripts/setup-linux-host.sh` does exactly this; reuse it).
- **LightDM**: `/etc/lightdm/lightdm.conf` → `[Seat:*]` `autologin-user=<user>`; sessions are X11 already.
- **SDDM (KDE)**: `/etc/sddm.conf.d/autologin.conf` → `[Autologin] User=<user>` `Session=plasmax11` (KDE 6: `plasmax11`; KDE 5: `plasma`).

Changes apply after display-manager restart or reboot (§1 rule 4).

### 5.5 No sleep
```bash
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
```

### 5.6 SSH (recovery path)
```bash
systemctl is-enabled ssh 2>/dev/null || { sudo apt install -y openssh-server && sudo systemctl enable --now ssh; }
```
(`sshd` on Fedora/Arch.)

### 5.7 Firewall: 21118 only via Tailscale
Matters most when the host has a **public IP on an interface** (universities, offices, servers).
RustDesk listens on all interfaces.

ufw (Debian/Ubuntu) — if ufw was **inactive**, keep the previous "allow everything" behaviour and
only restrict 21118, so you don't break the user's other services:
```bash
sudo ufw status | grep -q "Status: active" || { sudo ufw default allow incoming; sudo ufw default allow outgoing; }
sudo ufw allow OpenSSH
sudo ufw allow in on tailscale0 to any port 21118 proto tcp
sudo ufw allow in on tailscale0 to any port 21118 proto udp
sudo ufw deny 21118
sudo ufw --force enable
```
firewalld (Fedora/RHEL):
```bash
sudo firewall-cmd --permanent --zone=trusted --add-interface=tailscale0
sudo firewall-cmd --permanent --remove-port=21118/tcp --remove-port=21118/udp 2>/dev/null
sudo firewall-cmd --reload
```

### 5.8 Headless: "No Displays"
Symptom: client shows **No Displays**; `DISPLAY=:0 xrandr --listmonitors` → `Monitors: 0`
(the GPU reports every output disconnected when the monitor is off/unplugged).

Ask the user which they prefer:
- **HDMI/DP dummy plug** (hardware, most robust), or
- **Virtual monitor** (software):
  - **NVIDIA proprietary driver** → bundled script. Find the output the monitor normally uses:
    ```bash
    grep -hoE '\((DFP-[0-9]+)\): connected' ~/.local/share/xorg/Xorg.0.log /var/log/Xorg.0.log 2>/dev/null | tail -1
    sudo bash scripts/virtual-monitor/install.sh DFP-1            # 3840x2160@60
    sudo bash scripts/virtual-monitor/install.sh DFP-1 1920 1080  # lighter for streaming
    ```
    It pins that one output as "connected" with a generated EDID — **no second screen** is created,
    so windows/cursor never get lost. Undo: `sudo bash scripts/virtual-monitor/install.sh remove`.
  - **AMD/Intel (Mesa)**: either `xserver-xorg-video-dummy` with an Xorg dummy config (replaces
    the real output — only for machines that are always headless), or force the connector with
    kernel params `video=<connector>:e drm.edid_firmware=<connector>:edid/virtual.bin`
    (generate the EDID with `scripts/virtual-monitor/make_edid.py`, copy to `/lib/firmware/edid/`,
    add to initramfs). Explain the trade-off and get approval first.

Apply with display-manager restart (§1 rule 4). Verify D7.

---

## 6. Windows host

Run in an **elevated** PowerShell (if not elevated, ask the user to open "Terminal (Admin)" or to
run `scripts\setup-windows-host.bat`).

```powershell
winget install --id Tailscale.Tailscale -e --silent --accept-source-agreements --accept-package-agreements
winget install --id RustDesk.RustDesk  -e --silent --accept-source-agreements --accept-package-agreements
$ts = "$env:ProgramFiles\Tailscale\tailscale.exe"; $rd = "$env:ProgramFiles\RustDesk\rustdesk.exe"
& $ts ip -4; if (-not $?) { & $ts up }            # opens browser login; wait for the user
Set-Service RustDesk -StartupType Automatic; Start-Service RustDesk
& $rd --password '<password>'                      # §1 rule 2
& $rd --option direct-server Y
powercfg /change standby-timeout-ac 0; powercfg /change hibernate-timeout-ac 0
```
Notes:
- Without winget: download from https://tailscale.com/download/windows and
  https://github.com/rustdesk/rustdesk/releases, and make sure RustDesk is **installed** (the
  "Install" button), not portable — only the installed service works at the login screen/UAC.
- Windows Firewall: the RustDesk installer adds rules; if a prompt appears, allow private+public.
  Home PCs behind NAT do not expose 21118; no extra rule needed. If the PC has a public IP,
  restrict the RustDesk inbound rule's remote address to `100.64.0.0/10`.
- `rustdesk.exe` is a GUI binary; its CLI output may not appear. Verify in the GUI
  (Settings → Security) or with `Get-NetTCPConnection -LocalPort 21118 -State Listen`.

---

## 7. macOS host

```bash
brew install --cask tailscale rustdesk     # or the official downloads
open -a Tailscale                          # user logs in from the menu-bar icon
open -a RustDesk
```
macOS requires the **user** to grant, in System Settings → Privacy & Security:
**Screen Recording**, **Accessibility**, and (for input) **Input Monitoring** to RustDesk — you
cannot do this for them; walk them through it and wait. Then in RustDesk → Settings → Security:
set the permanent password and enable direct IP access (GUI; root CLI is not reliable on macOS).
Prevent sleep: `sudo pmset -c sleep 0 disablesleep 1` (ask first). Add RustDesk to Login Items.

---

## 8. Clients

The user installs two apps and logs into Tailscale with the **same account**:

| Client | Apps |
|---|---|
| Android | Play Store: Tailscale, RustDesk (or APK from GitHub releases) |
| iPad / iPhone | App Store: Tailscale, "RustDesk Remote Desktop" |
| Windows / macOS / Linux | tailscale.com/download, rustdesk.com |

Connect: RustDesk → in the ID box type the **host's Tailscale IP** `100.x.y.z` → Connect →
permanent password. Optional tips: Android "Always-on VPN" for Tailscale; iPad "VPN On Demand";
mouse mode vs touch mode in the RustDesk toolbar; switch Korean/English IME on the **host**.

If the agent also runs on a client machine (e.g. a Windows laptop), install the apps there the
same way (winget/brew) and test with `tailscale ping <host-ip>`.

---

## 9. Verify and report

Run every §0 check that applies and paste the actual outputs (short). Then give the user:

```
✅ Host: <hostname> (<OS>)
   Tailscale IP: 100.x.y.z   ← type this in RustDesk on the client
   RustDesk ID:  <id>        (fallback without Tailscale)
✅ Auto-start, no-sleep, X11/auto-login, firewall, headless: <done / skipped + why>
⏳ Still for you to do: <e.g. disable key expiry in the admin console, install apps on iPad,
   restart the session at a convenient time>
↩️ Undo: <exact commands for anything you changed>
```

## 10. Troubleshooting (for the agent)

| Symptom | Likely cause → fix |
|---|---|
| Client stuck "Connecting" | client Tailscale off; host D4 failing; host asleep; Tailscale key expired |
| `No Displays` | §5.8 |
| Black screen / login screen only | Wayland session or no logged-in user → §5.4 |
| `Installation and administrative privileges required!` | RustDesk CLI run without root / service not installed |
| Slow / laggy | `tailscale status` shows `relay` instead of `direct`; lower quality in RustDesk toolbar; reduce host resolution |
| UAC dialogs not clickable (Windows) | portable RustDesk → install it as a service |
| Lost GUI after Xorg change | via SSH: `sudo bash scripts/virtual-monitor/install.sh remove && sudo systemctl restart display-manager` |

Human-readable docs for each step are in [`docs/`](docs/) (Korean).
