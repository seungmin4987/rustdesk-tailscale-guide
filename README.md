# RustDesk + Tailscale 원격 데스크톱 가이드

> **English summary:** Remote-control Linux and Windows PCs from Android, iPad, or another PC using **RustDesk** over **Tailscale**. No port forwarding, no self-hosted relay. One-command setup scripts for Linux (`scripts/setup-linux-host.sh`) and Windows (`scripts/setup-windows-host.bat`), plus a fix for headless NVIDIA Linux machines ("No Displays").

집이나 연구실 컴퓨터를 **태블릿·아이패드·노트북에서 어디서든** 조작하는 방법입니다.
공유기 설정(포트포워딩)도, 따로 서버를 빌릴 필요도 없습니다. 둘 다 무료입니다.

- **Tailscale**: 내 기기들끼리만 통하는 비밀 통로(VPN)를 만들어 줍니다. 기기마다 `100.x.y.z` 주소가 생깁니다.
- **RustDesk**: 그 통로로 상대 컴퓨터의 화면을 보고 마우스·키보드를 조작합니다.

```
  조작하는 기기                                    조작당하는 컴퓨터
  (태블릿 · 아이패드 · 노트북)                      (Linux · Windows)
  ┌──────────────────┐                          ┌──────────────────┐
  │ RustDesk         │ ── Tailscale 비밀 통로 ──▶ │ RustDesk         │
  │ Tailscale        │      100.x.y.z 로 접속     │ Tailscale        │
  └──────────────────┘                          └──────────────────┘
```

---

## 🤖 가장 쉬운 방법: AI 에이전트에게 맡기기

Claude Code, Codex, Cursor, Gemini CLI 같은 AI 코딩 에이전트가 있다면, 이 저장소를 **조작당할 컴퓨터**에 받아 에이전트에게 맡기면 됩니다.
에이전트는 [`AGENTS.md`](AGENTS.md)(에이전트용 작업 지침서)를 읽고 환경을 스스로 파악해 설치·설정·검증까지 진행합니다.
OS(Ubuntu/Fedora/Arch, Windows, macOS), 그래픽카드, 로그인 관리자 차이도 지침서에 들어 있습니다.

```bash
git clone https://github.com/seungmin4987/rustdesk-tailscale-guide.git
cd rustdesk-tailscale-guide
claude          # 또는 codex, gemini, cursor 등 쓰는 에이전트 실행
```

에이전트에게 이렇게 말하세요:

> 이 컴퓨터를 원격으로 조작할 수 있게 AGENTS.md대로 RustDesk + Tailscale 설정해 줘. 조작은 아이패드로 할 거야.

Claude Code라면 슬래시 명령 하나로도 됩니다: `/setup-remote-desktop 아이패드로 조작할 거야`

**사람이 직접 해야 하는 것** (에이전트가 그때그때 안내합니다):

- Tailscale 로그인 (에이전트가 보여 주는 주소를 브라우저에서 열기)
- 관리자(sudo) 비밀번호 입력 — 에이전트는 비밀번호를 대신 입력하지 않습니다. Claude Code에서는 `! sudo -v` 를 한 번 입력하면 몇 분간 에이전트가 이어서 진행할 수 있습니다.
- RustDesk 접속 비밀번호 정하기
- 화면 세션 재시작·재부팅 승인, macOS의 화면 기록 권한 허용
- 조작할 기기(태블릿·아이패드)에 앱 2개 설치

에이전트는 끝나면 **접속 주소(100.x.y.z)와 되돌리는 방법**을 정리해 보고합니다.

---

## 🚀 직접 하기: 빠른 시작 (3단계)

### 0단계. Tailscale 계정 만들기 (1분)

https://tailscale.com 에서 Google/Microsoft/GitHub 계정으로 가입합니다.
**앞으로 모든 기기에서 이 계정 하나로 로그인**합니다.

### 1단계. 조작당할 컴퓨터에 자동 설정 스크립트 실행 (5분)

스크립트가 단계마다 설명하고 `[Y/n]` 으로 물어봅니다. 그냥 **Enter만 눌러도** 권장 설정으로 진행됩니다.

<details open>
<summary><b>🐧 Linux (Ubuntu)</b></summary>

터미널을 열고 한 줄씩 붙여 넣으세요.

```bash
sudo apt install -y git
git clone https://github.com/seungmin4987/rustdesk-tailscale-guide.git
cd rustdesk-tailscale-guide
sudo bash scripts/setup-linux-host.sh
```

스크립트가 해 주는 것:

| | 내용 |
|---|---|
| 1 | Tailscale 설치 → 로그인 주소가 나오면 브라우저에서 로그인 |
| 2 | RustDesk 최신 버전 설치, 부팅 시 자동 시작 |
| 3 | **고정 비밀번호** 설정 (원격 접속할 때 입력할 비밀번호), IP 직접 접속 켜기 |
| 4 | Wayland 끄고 X11 쓰기, 자동 로그인 (재부팅 후에도 바로 접속되게) |
| 5 | 절전 모드 끄기 |
| 6 | SSH 서버 설치 (문제 생겼을 때 원격 복구용) |
| 7 | 방화벽: RustDesk 포트는 Tailscale에서만 허용 (다른 포트는 그대로) |
| 8 | (NVIDIA) 모니터를 꺼도 화면이 유지되도록 가상 모니터 설정 — 선택 |

마지막에 **이 컴퓨터의 접속 주소(100.x.y.z)** 를 크게 보여 줍니다. 메모해 두세요.

</details>

<details open>
<summary><b>🪟 Windows</b></summary>

1. 이 페이지 위쪽 초록색 **`<> Code` → Download ZIP** → 압축 풀기
2. `scripts` 폴더의 **`setup-windows-host.bat` 더블클릭**
   - "Windows의 PC 보호" 창이 뜨면 **추가 정보 → 실행**
   - 관리자 권한 창이 뜨면 **예**
3. 질문에 답하면 Tailscale·RustDesk 설치, 고정 비밀번호, IP 직접 접속, 절전 끄기까지 해 줍니다.

마지막에 **이 PC의 접속 주소(100.x.y.z)** 를 보여 줍니다.

</details>

### 2단계. 조작하는 기기에 앱 2개 설치 (2분)

| 기기 | 설치할 앱 |
|---|---|
| Android 태블릿/폰 | Play 스토어: **Tailscale**, **RustDesk** |
| iPad / iPhone | App Store: **Tailscale**, **RustDesk Remote Desktop** |
| Windows / Mac 노트북 | https://tailscale.com/download , https://rustdesk.com |

Tailscale 앱은 **0단계와 같은 계정**으로 로그인하고 켜 둡니다.

### 3단계. 접속

RustDesk 앱을 열고 → 접속 칸에 **1단계에서 메모한 `100.x.y.z`** 입력 → **연결** → **고정 비밀번호** 입력

끝입니다! 🎉

---

## ✅ 꼭 한 번 해 둘 것

Tailscale 관리 페이지 https://login.tailscale.com/admin/machines 에서
**조작당할 컴퓨터 옆 `⋯` → Disable key expiry**
→ 안 하면 180일 뒤 로그인이 만료되어 원격 접속이 끊깁니다.

## 🤔 자주 겪는 문제

| 증상 | 해결 |
|---|---|
| 계속 "연결 중" | 조작하는 기기의 **Tailscale이 켜져 있는지** 확인 |
| "No Displays" | 컴퓨터 모니터가 꺼져 있음 → Linux 스크립트를 다시 실행해 8번(가상 모니터) 선택, 또는 [자세히](docs/05-headless-linux-nvidia.md) |
| 검은 화면 (Linux) | Wayland 세션 → 스크립트 4번 적용 후 재부팅 |
| 너무 느림 | RustDesk 상단 툴바 → 화면 → 화질 "속도 우선" |
| 한글 입력이 이상함 | 조작하는 기기 키보드는 영문으로 두고 **원격 PC에서 한/영 전환** |

더 많은 해결법: [문제 해결](docs/08-troubleshooting.md)

---

## 📚 자세한 설명 (스크립트가 하는 일을 손으로 하고 싶다면)

1. [Tailscale 설치 (모든 기기)](docs/01-tailscale.md)
2. 조작당할 컴퓨터 설정 — [Linux](docs/02-host-linux.md) / [Windows](docs/03-host-windows.md)
3. [조작하는 기기에서 접속 — Android / iPad / PC](docs/04-clients.md)
4. [모니터 없이 쓰기 — "No Displays" 해결 (Linux + NVIDIA)](docs/05-headless-linux-nvidia.md)
5. [원격으로 끄기·켜기 (SSH, Wake-on-LAN, 스마트 플러그)](docs/06-power.md)
6. [보안 체크리스트](docs/07-security.md)
7. [문제 해결 모음](docs/08-troubleshooting.md)

## 📁 저장소 구성

```
AGENTS.md                      AI 에이전트용 작업 지침서 (CLAUDE.md · GEMINI.md · .github/copilot-instructions.md 가 가리킴)
.claude/commands/              Claude Code 슬래시 명령 /setup-remote-desktop
scripts/
├── setup-linux-host.sh        Linux 자동 설정 (sudo bash 로 실행)
├── setup-windows-host.bat     Windows 자동 설정 (더블클릭)
├── setup-windows-host.ps1     ↑ 가 실행하는 PowerShell 스크립트
└── virtual-monitor/           모니터 없이 쓰기 (NVIDIA)
    ├── install.sh             sudo ./install.sh DFP-1  /  sudo ./install.sh remove
    └── make_edid.py           가상 모니터 정보(EDID) 생성기
docs/                          단계별 자세한 설명
```

## 테스트한 환경

- 조작당하는 컴퓨터: Ubuntu 22.04 (GNOME, X11, NVIDIA 드라이버 590), Windows 11
- 조작하는 기기: Android 16 (Galaxy Tab), iPadOS, Windows 11
- RustDesk 1.5.3, Tailscale 1.104

## 라이선스

[MIT](LICENSE). RustDesk와 Tailscale은 각 프로젝트의 라이선스를 따릅니다. 이 저장소는 두 프로젝트와 무관한 개인 가이드입니다.
