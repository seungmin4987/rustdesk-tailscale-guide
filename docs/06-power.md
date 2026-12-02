# 6. 원격으로 끄기·켜기

## 끄기 / 재부팅 — SSH로 바로 가능

호스트에 SSH가 켜져 있으면([2-6](02-host-linux.md#2-6-선택-ssh-켜-두기)) 어디서든:

```bash
ssh <사용자>@100.x.y.z
sudo poweroff     # 끄기
sudo reboot       # 재부팅
```

Windows 호스트는 RustDesk로 접속해 시작 메뉴에서 종료하거나, RustDesk 툴바의 동작 메뉴를 씁니다.

## 켜기 — 미리 준비가 필요

꺼진 컴퓨터는 Tailscale도 꺼져 있으므로 **밖에서 직접 깨울 수 없습니다.** 둘 중 하나를 준비하세요.

### 방법 A. 스마트 플러그 + BIOS "전원 복구 시 켜기" (가장 확실)

1. BIOS에서 정전 후 전원 복구 동작을 **항상 켜기**로 설정
   - 메뉴 이름은 제조사마다 다릅니다: `AC BACK`, `Restore on AC Power Loss`, `After Power Failure` → **Power On / Always On**
   - 예) Gigabyte: Settings → Platform Power → AC BACK → Always On
2. PC 전원 코드를 스마트 플러그(Tapo, 헤이홈 등 앱으로 제어되는 것)에 꽂기
3. **켤 때**: 앱에서 플러그 끄기 → 켜기 → 전기가 들어오면서 자동 부팅
4. **끌 때**: 반드시 먼저 `sudo poweroff` 로 정상 종료 → 꺼진 뒤 플러그 끄기
   - 플러그만 끄면 전원 코드를 뽑는 것과 같아서 파일이 손상될 수 있습니다.

덤으로 정전 후 전기가 돌아오면 자동으로 켜집니다.

### 방법 B. Wake-on-LAN (추가 비용 없음, 조건 있음)

"매직 패킷"을 받으면 꺼진 PC가 켜지는 기능입니다.

**조건**: 매직 패킷은 보통 **같은 로컬 네트워크(같은 공유기/서브넷)** 안에서만 전달됩니다. 따라서 같은 네트워크에 **항상 켜져 있는 다른 기기**(라즈베리파이, NAS, 다른 상시 서버 등)가 있어야 하고, 그 기기에 Tailscale을 깔아 밖에서 그 기기를 통해 신호를 보냅니다. 학교·회사망에서는 공유기 설정을 바꿀 수 없으니 이 방식이 유일한 WOL 경로입니다.

1. BIOS
   - **ErP / Deep Sleep 끄기** (켜져 있으면 꺼진 상태에서 랜카드에 전원이 안 감)
   - **Wake on LAN / Resume by PCI-E / PME** 켜기
2. Linux 호스트: 랜카드 WOL 켜기

   ```bash
   sudo apt install ethtool
   ip -br link                       # 유선 인터페이스 이름 확인 (예: enp7s0)
   sudo ethtool enp7s0 | grep Wake   # Supports Wake-on: pumbg / Wake-on: d(꺼짐)
   sudo ethtool -s enp7s0 wol g      # 켜기
   ```

   재부팅 후에도 유지하려면 NetworkManager 설정에 저장:

   ```bash
   nmcli connection show             # 유선 연결 이름 확인
   sudo nmcli connection modify "<연결 이름>" 802-3-ethernet.wake-on-lan magic
   ```

3. 호스트의 MAC 주소 메모: `ip link show enp7s0` 의 `link/ether xx:xx:...`
4. 같은 네트워크의 상시 기기에서 깨우기:

   ```bash
   sudo apt install wakeonlan
   wakeonlan xx:xx:xx:xx:xx:xx
   ```

   밖에서는 `ssh <상시기기 Tailscale IP>` 로 들어가 위 명령을 실행합니다.

> Windows 호스트: 장치 관리자 → 네트워크 어댑터 → 속성 → **고급**: "Wake on Magic Packet" 사용, **전원 관리**: "이 장치로 컴퓨터의 대기 모드를 해제할 수 있음" 체크. 또한 "빠른 시작 켜기"를 끄면 WOL이 더 잘 됩니다.
