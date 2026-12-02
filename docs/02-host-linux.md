# 2. Linux (Ubuntu) 호스트 설정

> 💡 **자동으로 하려면:** `sudo bash scripts/setup-linux-host.sh` 가 이 문서의 내용을 단계별로 물어보며 대신 해 줍니다. ([README 빠른 시작](../README.md#-직접-하기-빠른-시작-3단계)) 아래는 직접 하거나 원리를 알고 싶을 때 보세요.

조작당할 Linux 컴퓨터에 RustDesk를 설치하고, 재부팅 후에도 항상 원격 접속이 되도록 만듭니다.
Ubuntu 22.04 / 24.04 + GNOME 기준입니다.

## 2-1. RustDesk 설치

https://github.com/rustdesk/rustdesk/releases 에서 최신 `rustdesk-<버전>-x86_64.deb` 를 받아 설치합니다.

```bash
sudo apt install ./rustdesk-1.5.3-x86_64.deb
```

설치하면 `rustdesk` 시스템 서비스가 등록되어 부팅 시 자동으로 시작됩니다.

```bash
systemctl is-enabled rustdesk   # enabled
systemctl status rustdesk       # active (running)
```

## 2-2. Wayland 끄고 X11 쓰기 (중요)

RustDesk는 Linux에서 **X11** 세션일 때 가장 안정적입니다. Wayland에서는 화면 공유 승인 창이 뜨거나 로그인 화면 조작이 안 되는 등 제약이 많습니다.

```bash
sudo nano /etc/gdm3/custom.conf
```

`[daemon]` 섹션에서 다음 줄의 `#` 을 지우거나 추가합니다.

```ini
[daemon]
WaylandEnable=false
```

확인 (재로그인 후):

```bash
echo $XDG_SESSION_TYPE   # x11
```

## 2-3. 자동 로그인 켜기 (권장)

재부팅 후 아무도 로그인하지 않으면 RustDesk가 데스크톱 화면을 잡지 못하는 경우가 있습니다. 원격 전용 PC라면 자동 로그인을 켜 두는 게 가장 편합니다.

같은 `/etc/gdm3/custom.conf` 의 `[daemon]` 섹션에:

```ini
[daemon]
WaylandEnable=false
AutomaticLoginEnable=true
AutomaticLogin=<내 리눅스 사용자 이름>
```

또는 설정 → 사용자 → **자동 로그인** 켜기.

> 자동 로그인은 컴퓨터 앞에 앉은 누구나 바로 데스크톱을 쓸 수 있다는 뜻이기도 합니다. 연구실처럼 다른 사람이 접근할 수 있는 곳이면 [보안 체크리스트](07-security.md)를 함께 보세요.

`custom.conf` 를 바꾼 뒤에는 재부팅(또는 `sudo systemctl restart gdm3`)해야 적용됩니다.

## 2-4. RustDesk 보안 설정

RustDesk 창을 열고 ID 옆 `⋮` → **설정(Settings)** → **보안(Security)** 탭. 잠금 해제 버튼을 누르면 관리자 비밀번호를 물어봅니다.

1. **비밀번호 → 고정 비밀번호 사용(Use permanent password)** 선택 → **고정 비밀번호 설정**
   - 일회용 비밀번호는 바뀌므로 원격 전용 PC에는 맞지 않습니다.
   - 길고 추측하기 어렵게 정하세요.
2. **IP 직접 접속 허용(Enable direct IP access)** 켜기 — 포트는 기본값 `21118`
   - 이걸 켜야 클라이언트에서 Tailscale IP로 바로 접속할 수 있습니다.

설정 파일로 확인:

```bash
grep direct-server ~/.config/rustdesk/RustDesk2.toml   # direct-server = 'Y'
ss -ltn | grep 21118                                    # LISTEN ... *:21118
```

## 2-5. 방화벽: 21118 포트는 Tailscale에만 열기 (강력 권장)

RustDesk의 직접 접속 포트는 **모든 네트워크 인터페이스**에서 열립니다. 컴퓨터가 학교·회사망처럼 **공인 IP를 직접 받는 환경**이라면 인터넷 전체에 21118 포트가 노출됩니다. Tailscale에서만 받도록 막아 두세요.

```bash
sudo ufw allow in on tailscale0 to any port 21118 proto tcp
sudo ufw allow in on tailscale0 to any port 21118 proto udp
sudo ufw deny 21118
sudo ufw allow OpenSSH        # SSH를 쓰고 있다면 잠기지 않도록 먼저!
sudo ufw enable
sudo ufw status
```

> ⚠️ 원격으로 작업 중이라면 `ufw enable` 전에 SSH 허용 규칙을 반드시 먼저 넣으세요.

## 2-6. (선택) SSH 켜 두기

화면이 안 나오는 등 문제가 생겼을 때 SSH로 들어가 고칠 수 있으면 매우 편합니다.

```bash
sudo apt install openssh-server
systemctl is-enabled ssh   # enabled
```

클라이언트에서 `ssh <사용자>@100.x.y.z` 로 접속합니다. VS Code의 **Remote - SSH** 확장을 쓰면 코드 작업은 원격 화면보다 훨씬 빠릅니다.

## 2-7. 모니터 없이 쓸 예정이라면

모니터를 끄거나 뽑으면 접속 시 **"No Displays"** 가 뜰 수 있습니다(특히 NVIDIA). → [모니터 없이 쓰기](05-headless-linux-nvidia.md)

다음: [클라이언트에서 접속하기](04-clients.md)
