# 8. 문제 해결

## 연결 자체가 안 됨 / 계속 "연결 중"

1. **양쪽 Tailscale 켜져 있나?** 클라이언트에서 `tailscale ping 100.x.y.z` (Android/iPad는 앱에서 상대 기기가 보이는지)
2. **호스트에서 IP 직접 접속이 켜져 있나?**
   - Linux: `grep direct-server ~/.config/rustdesk/RustDesk2.toml` → `'Y'`, `ss -ltn | grep 21118`
   - Windows: RustDesk 설정 → 보안 → IP 직접 접속 허용
3. **방화벽**: Windows 방화벽에서 RustDesk가 허용됐는지, Linux `ufw` 를 썼다면 `tailscale0` 에서 21118 허용됐는지
4. **호스트가 잠들었나?** 절전 모드 끄기 ([3-3](03-host-windows.md#3-3-절전-모드-끄기))
5. Tailscale 키 만료: 관리 페이지에서 호스트가 "Expired" 면 재로그인 후 **Disable key expiry** ([1-4](01-tailscale.md#1-4-호스트-컴퓨터에서-꼭-할-것-키-만료-끄기))

## "No Displays"

호스트에 연결된 모니터가 없음(꺼짐/뽑힘). → [모니터 없이 쓰기](05-headless-linux-nvidia.md)

```bash
DISPLAY=:0 xrandr --listmonitors   # Monitors: 0 이면 이 문제
```

## 검은 화면 / 로그인 화면에서 멈춤 (Linux)

- Wayland 세션일 가능성: `echo $XDG_SESSION_TYPE` 가 `wayland` 면 [X11로 전환](02-host-linux.md#2-2-wayland-끄고-x11-쓰기-중요)
- 재부팅 후 아무도 로그인 안 한 상태: [자동 로그인](02-host-linux.md#2-3-자동-로그인-켜기-권장) 켜기
- RustDesk 서비스 재시작: `sudo systemctl restart rustdesk`

## 느리거나 끊김

- `tailscale status` 에서 상대가 `direct` 인지 확인. `relay` 면 중계를 거치는 중 — 네트워크 환경(학교·회사 방화벽)에 따라 어쩔 수 없을 수 있음
- RustDesk 툴바 → 화질을 **속도 우선**으로
- 호스트 해상도가 4K면 낮추기 (가상 모니터라면 `install.sh DFP-N 1920 1080`)
- Wi-Fi보다 유선이 훨씬 안정적

## 관리자 권한 창(UAC)이 원격에서 안 눌림 (Windows)

RustDesk를 **설치하지 않고 포터블로 실행** 중인 경우입니다. → [3-1](03-host-windows.md#3-1-rustdesk-설치-꼭-설치-버전으로) 처럼 정식 설치

## 원격에서 화면 설정을 바꿨다가 화면이 사라짐

SSH로 들어가 되돌립니다. 가상 모니터 설정이 원인이면:

```bash
sudo rm /etc/X11/xorg.conf.d/20-virtual-monitor.conf /etc/X11/virtual-monitor-edid.bin
sudo systemctl restart gdm3
```

## 한글 입력이 이상함

클라이언트 쪽 키보드는 영문으로 두고, **원격 PC 쪽에서 한/영 전환**하세요. RustDesk 툴바의 키보드 모드(Map / Translate / Legacy)를 바꿔 보는 것도 방법입니다.
