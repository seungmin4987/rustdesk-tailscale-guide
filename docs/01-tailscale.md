# 1. Tailscale 설치 (모든 기기)

Tailscale은 내 기기들끼리만 통하는 사설 네트워크(VPN)를 만들어 줍니다. 기기마다 `100.x.y.z` 형태의 고정 IP가 생기고, 집·학교·카페 어디에 있든 이 IP로 서로 접속됩니다.

> 핵심: **조작하는 기기와 조작당하는 컴퓨터 모두** 설치하고, **같은 계정**으로 로그인해야 합니다.

## 1-1. 계정 만들기

https://tailscale.com 에서 Google / Microsoft / GitHub 계정 등으로 가입합니다. 개인 용도는 무료(Personal 플랜)입니다.

## 1-2. 기기별 설치

### Linux (Ubuntu)

```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up
```

`sudo tailscale up` 을 실행하면 로그인 URL이 나옵니다. 브라우저에서 열어 로그인하면 끝입니다.
설치 스크립트가 `tailscaled` 서비스를 부팅 시 자동 시작으로 등록합니다. 확인:

```bash
systemctl is-enabled tailscaled   # enabled
tailscale ip -4                   # 100.x.y.z  ← 이 IP를 메모
```

### Windows

1. https://tailscale.com/download/windows 에서 설치 파일을 받아 설치
2. 작업 표시줄 Tailscale 아이콘 → **Log in** → 같은 계정으로 로그인
3. 아이콘 메뉴에서 이 PC의 IP(`100.x.y.z`) 확인

### Android

1. Play 스토어에서 **Tailscale** 설치 → 같은 계정으로 로그인
2. VPN 연결 허용 창이 뜨면 **허용**
3. (권장) 설정 → 네트워크 → VPN → Tailscale → **상시 VPN** 켜기 — 재부팅 후에도 자동 연결

### iPad / iPhone

1. App Store에서 **Tailscale** 설치 → 같은 계정으로 로그인
2. VPN 구성 추가 허용
3. (권장) 앱 설정에서 **VPN On Demand** 켜기

## 1-3. 확인

아무 기기에서나 Tailscale 관리 페이지(https://login.tailscale.com/admin/machines)를 열면 모든 기기와 IP가 보입니다.
Linux에서는:

```bash
tailscale status
# 100.70.x.x   my-server   you@  linux    -
# 100.95.x.x   my-windows  you@  windows  active; direct ...
# 100.86.x.x   my-tablet   you@  android  -
```

`direct` 라고 나오면 기기끼리 직접 연결된 것(가장 빠름), `relay "tok"` 등은 Tailscale 중계(DERP)를 거치는 것입니다. 중계여도 동작은 합니다.

## 1-4. 호스트 컴퓨터에서 꼭 할 것: 키 만료 끄기

Tailscale은 기본적으로 **180일마다 재로그인**을 요구합니다. 원격으로만 쓰는 서버가 만료되면 접속이 끊깁니다.

관리 페이지 → Machines → 호스트 컴퓨터 옆 `⋯` → **Disable key expiry**

## 팁: IP 대신 이름으로 접속 (MagicDNS)

관리 페이지 → DNS → **MagicDNS** 가 켜져 있으면 `100.x.y.z` 대신 기기 이름(예: `my-server`)으로도 접속할 수 있습니다. RustDesk 직접 접속에는 IP를 쓰는 편이 가장 확실합니다.

다음: [Linux 호스트 설정](02-host-linux.md) / [Windows 호스트 설정](03-host-windows.md)
