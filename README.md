# RustDesk + Tailscale 원격 데스크톱 가이드

> **English summary:** A step-by-step guide to remote-control Linux and Windows PCs from Android, iPad, or another PC using **RustDesk** (open-source remote desktop) over **Tailscale** (private WireGuard VPN). No port forwarding, no self-hosted relay server — you connect straight to the Tailscale IP. Includes a fix for headless NVIDIA Linux machines ("No Displays").

공유기 포트포워딩이나 자체 중계 서버 없이, **Tailscale로 만든 사설 네트워크 안에서 RustDesk로 바로 접속**하는 구성입니다.
연구실 리눅스 서버, 집 Windows PC를 태블릿·아이패드·노트북에서 조작하는 상황을 기준으로 정리했습니다.

```
 [조작하는 기기]                                    [조작당하는 컴퓨터]
 Android / iPad / Windows        Tailscale          Linux (X11) / Windows
 ┌───────────────────┐      (WireGuard 암호화)      ┌───────────────────┐
 │ RustDesk (클라이언트) │ ─────────────────────────▶ │ RustDesk (호스트)    │
 │ Tailscale         │   100.x.y.z:21118 직접 연결   │ Tailscale         │
 └───────────────────┘                             └───────────────────┘
```

## 왜 이 조합인가

| | RustDesk 기본 (ID로 접속) | **RustDesk + Tailscale (이 가이드)** |
|---|---|---|
| 연결 경로 | 공용 중계 서버를 거칠 수 있음 | 기기끼리 직접 연결 (P2P) |
| 지연 | 중계 서버 위치에 따라 느릴 수 있음 | 대부분 낮음 |
| 포트 노출 | 없음 | 없음 (Tailscale 안에서만 접속) |
| 학교·회사망 | 막히는 경우 있음 | Tailscale이 NAT를 대부분 뚫어 줌 |
| 비용 | 무료 | 무료 (Tailscale Personal 플랜) |

## 순서

1. [Tailscale 설치 (모든 기기)](docs/01-tailscale.md)
2. 조작당할 컴퓨터(호스트) 설정
   - [Linux (Ubuntu) 호스트](docs/02-host-linux.md)
   - [Windows 호스트](docs/03-host-windows.md)
3. [조작하는 기기(클라이언트)에서 접속 — Android / iPad / Windows / Linux](docs/04-clients.md)
4. 필요할 때
   - [모니터 없이 쓰기 — "No Displays" 해결 (Linux + NVIDIA)](docs/05-headless-linux-nvidia.md)
   - [원격으로 끄기·켜기 (SSH, Wake-on-LAN, 스마트 플러그)](docs/06-power.md)
   - [보안 체크리스트](docs/07-security.md)
   - [문제 해결 모음](docs/08-troubleshooting.md)

## 빠른 요약 (이미 익숙한 분용)

1. 모든 기기에 Tailscale 설치 → **같은 계정**으로 로그인.
2. 호스트에 RustDesk 설치 → 설정 → 보안:
   - **고정 비밀번호** 설정
   - **IP 직접 접속 허용(Enable direct IP access)** 켜기 (포트 21118)
3. Linux 호스트는 **X11 세션**(Wayland 끄기) + **자동 로그인** 권장.
4. 클라이언트 RustDesk의 ID 입력칸에 **호스트의 Tailscale IP(100.x.y.z)** 를 입력 → 연결.

## 테스트한 환경

- 호스트: Ubuntu 22.04 (GNOME, X11, NVIDIA RTX 50 시리즈 드라이버 590), Windows 11
- 클라이언트: Android 16 (Samsung Galaxy Tab), iPadOS, Windows 11
- RustDesk 1.5.3, Tailscale 1.104

## 라이선스

[MIT](LICENSE). RustDesk와 Tailscale은 각 프로젝트의 라이선스를 따릅니다. 이 저장소는 두 프로젝트와 무관한 개인 가이드입니다.
