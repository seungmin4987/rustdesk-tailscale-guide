# 5. 모니터 없이 쓰기 — "No Displays" 해결 (Linux + NVIDIA)

## 증상

Linux 호스트의 모니터를 끄거나, 다른 입력으로 바꾸거나, 뽑은 상태에서 접속하면 RustDesk에 **"No Displays"** 가 뜨고 화면이 안 나옵니다.

## 원인

NVIDIA 드라이버는 모니터가 꺼지면 해당 포트(DP/HDMI)를 **"연결 안 됨"** 으로 처리합니다. 그러면 X 서버에 모니터가 0개가 되고, RustDesk는 보낼 화면이 없습니다.

```bash
DISPLAY=:0 xrandr --listmonitors
# Monitors: 0       ← 이 상태
```

## 해결 방법 비교

| 방법 | 장점 | 단점 |
|---|---|---|
| 모니터 켜 두기 | 즉시 | 끄면 또 발생 |
| **HDMI/DP 더미 플러그** | 가장 확실, 설정 불필요 | 1만 원 안팎 구매 |
| **가상 모니터 설정 (이 문서)** | 무료 | 설정 1회, 화면 세션 재시작 필요 |

## 가상 모니터 방식: "모니터 포트 하나를 항상 연결된 것으로 고정"

모니터를 **하나 더 만드는 게 아닙니다.** 평소 모니터를 꽂는 포트를 드라이버에 "항상 연결됨"으로 고정하고, 모니터 정보(EDID)는 가상으로 만든 4K 60Hz 정보를 씁니다.

- 모니터를 끄면 → 가상 4K 화면이 살아 있어 RustDesk 접속 가능
- 모니터를 켜면 → 같은 화면이 그대로 모니터에 나옴
- 화면은 **항상 1개** → 창이 안 보이는 화면으로 넘어가거나 마우스가 사라지는 문제 없음

모니터를 켰을 때도 실제 모니터 대신 가상 EDID의 해상도·주사율(기본 3840×2160 60Hz)을 씁니다. 대부분의 4K 모니터는 문제없이 표시하지만, 모니터 내장 스피커(DP 오디오)나 HDR 같은 부가 기능은 쓰지 못할 수 있습니다.

### 1) 모니터가 꽂히는 포트 이름 찾기

모니터가 **켜져 있던 때**의 X 로그에서 찾습니다.

```bash
grep -h "connected" ~/.local/share/xorg/Xorg.0.log /var/log/Xorg.0.log 2>/dev/null | grep -v disconnected | tail -3
# NVIDIA(GPU-0): DELL U2720Q (DFP-1): connected     ← "DFP-1" 이 포트 이름
```

`xrandr` 의 이름(`DP-0` 등)이 아니라 괄호 안의 **`DFP-N`** 을 씁니다.

### 2) 설치

```bash
git clone https://github.com/seungmin4987/rustdesk-tailscale-guide.git
cd rustdesk-tailscale-guide/scripts/virtual-monitor
sudo ./install.sh DFP-1              # 기본 3840x2160
# sudo ./install.sh DFP-1 1920 1080  # 원격 전송을 가볍게 하려면 1080p
```

생성되는 파일:

- `/etc/X11/virtual-monitor-edid.bin` — 가상 모니터 정보 (`make_edid.py` 로 생성, CVT reduced blanking 60Hz)
- `/etc/X11/xorg.conf.d/20-virtual-monitor.conf` — NVIDIA 드라이버 옵션

```
Section "Device"
    Identifier "nvidia-virtual-monitor"
    Driver     "nvidia"
    BusID      "PCI:1:0:0"
    Option     "ConnectedMonitor" "DFP-1"
    Option     "CustomEDID" "DFP-1:/etc/X11/virtual-monitor-edid.bin"
    Option     "AllowEmptyInitialConfiguration" "true"
EndSection
```

### 3) 적용 — 재부팅 대신 화면 세션만 재시작해도 됨

```bash
sudo systemctl restart gdm3
```

- 서버 전원, SSH, Tailscale, 백그라운드 작업은 그대로입니다. **원격(밖)에서도 SSH로 안전하게** 할 수 있습니다.
- 화면에 떠 있던 GUI 프로그램은 닫힙니다.
- 자동 로그인([2-3](02-host-linux.md#2-3-자동-로그인-켜기-권장))이 켜져 있으면 10~20초 뒤 데스크톱과 RustDesk가 다시 올라옵니다.

### 4) 확인

```bash
DISPLAY=:0 xrandr --listmonitors
# Monitors: 1
#  0: +*DP-0 3840/620x2160/349+0+0  DP-0      ← 모니터가 꺼져 있어도 1개
```

### 되돌리기

```bash
sudo ./install.sh remove
sudo systemctl restart gdm3
```

`install.sh` 가 없으면 파일 두 개만 지우면 됩니다:

```bash
sudo rm /etc/X11/xorg.conf.d/20-virtual-monitor.conf /etc/X11/virtual-monitor-edid.bin
sudo systemctl restart gdm3
```

## 참고

- NVIDIA 독점 드라이버(`nvidia`) 전용입니다. AMD/Intel(오픈소스 드라이버)은 `xserver-xorg-video-dummy` 나 커널 파라미터 `drm.edid_firmware=` / `video=...:e` 방식을 찾아보세요.
- 그래픽 드라이버를 크게 업데이트한 뒤에는 `xrandr --listmonitors` 로 한 번 확인하세요.
- 화면이 아예 안 뜨는 등 문제가 생겨도 SSH로 위 "되돌리기"를 하면 원래대로 돌아옵니다.
