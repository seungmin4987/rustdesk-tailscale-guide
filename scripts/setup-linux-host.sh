#!/usr/bin/env bash
# =============================================================================
#  RustDesk + Tailscale  —  Linux 호스트(조작당할 컴퓨터) 자동 설정
#
#  사용법:
#     git clone https://github.com/seungmin4987/rustdesk-tailscale-guide.git
#     cd rustdesk-tailscale-guide
#     sudo bash scripts/setup-linux-host.sh
#
#  단계마다 무엇을 하는지 설명하고 [Y/n] 으로 물어봅니다.
#  이미 되어 있는 단계는 건너뜁니다. 여러 번 실행해도 안전합니다.
#  대상: Ubuntu 22.04 / 24.04 (GNOME, GDM)
# =============================================================================
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GDM_CONF=/etc/gdm3/custom.conf
RD_PORT=21118
NEED_SESSION_RESTART=0
SUMMARY=()

# ---------- 출력 도우미 ----------
if [ -t 1 ]; then B=$'\e[1m'; G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; C=$'\e[36m'; N=$'\e[0m'
else B=; G=; Y=; R=; C=; N=; fi
step()  { echo; echo "${B}${C}━━━ $* ━━━${N}"; }
info()  { echo "  $*"; }
ok()    { echo "  ${G}✔${N} $*"; }
warn()  { echo "  ${Y}!${N} $*"; }
fail()  { echo "  ${R}✘${N} $*"; }
note()  { SUMMARY+=("$*"); }

# [Y/n] 질문. 기본값은 두 번째 인자 (y 또는 n)
ask() {
  local q="$1" def="${2:-y}" a hint="[Y/n]"
  [ "$def" = n ] && hint="[y/N]"
  read -r -p "  ${B}? ${q} ${hint}${N} " a </dev/tty || a=""
  a="${a:-$def}"
  [[ "$a" =~ ^[Yy] ]]
}

# ---------- 사전 확인 ----------
if [ "$(id -u)" -ne 0 ]; then
  echo "관리자 권한이 필요합니다. 이렇게 실행하세요:"
  echo "  sudo bash $0"
  exit 1
fi
TARGET_USER="${SUDO_USER:-}"
if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" = root ]; then
  read -r -p "평소 로그인하는 리눅스 사용자 이름: " TARGET_USER </dev/tty
fi
id "$TARGET_USER" >/dev/null 2>&1 || { fail "사용자 '$TARGET_USER' 가 없습니다."; exit 1; }
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
command -v apt-get >/dev/null || { fail "apt 기반 배포판(Ubuntu/Debian)만 지원합니다."; exit 1; }

cat <<EOF

${B}RustDesk + Tailscale 원격 데스크톱 — Linux 호스트 설정${N}

이 스크립트가 하는 일 (각 단계마다 물어봅니다):
  1. Tailscale 설치 및 로그인
  2. RustDesk 설치
  3. RustDesk 고정 비밀번호 + IP 직접 접속 켜기
  4. 화면 설정: Wayland 끄기(X11 사용), 자동 로그인
  5. 절전 모드 끄기
  6. SSH 서버 설치 (문제 생겼을 때 원격 복구용)
  7. 방화벽: RustDesk 포트($RD_PORT)를 Tailscale에서만 허용
  8. (NVIDIA만) 모니터 없이도 화면 유지 — 가상 모니터

대상 사용자: ${B}$TARGET_USER${N}
EOF
ask "시작할까요?" y || exit 0

apt_updated=0
apt_install() {
  if [ $apt_updated = 0 ]; then apt-get update -qq; apt_updated=1; fi
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$@"
}

# INI 파일의 [section] 안에 key=value 를 설정 (있으면 바꾸고, 주석이면 풀고, 없으면 추가)
ini_set() {
  local file="$1" section="$2" key="$3" value="$4"
  python3 - "$file" "$section" "$key" "$value" <<'PY'
import re, sys
path, section, key, value = sys.argv[1:]
lines = open(path).read().splitlines()
out, in_sec, done = [], False, False
for ln in lines:
    s = ln.strip()
    if s.startswith("[") and s.endswith("]"):
        if in_sec and not done:
            out.append(f"{key}={value}"); done = True
        in_sec = (s == f"[{section}]")
    elif in_sec and not done and re.match(rf"^#?\s*{re.escape(key)}\s*=", s):
        out.append(f"{key}={value}"); done = True; continue
    out.append(ln)
if not done:
    if not in_sec:
        out += ["", f"[{section}]"]
    out.append(f"{key}={value}")
open(path, "w").write("\n".join(out) + "\n")
PY
}

# =============================================================================
step "1/8  Tailscale"
# =============================================================================
info "기기들끼리만 통하는 사설 네트워크를 만듭니다. 이 컴퓨터에 100.x.y.z 주소가 생깁니다."
if ! command -v tailscale >/dev/null; then
  if ask "Tailscale을 설치할까요?" y; then
    apt_install curl ca-certificates
    curl -fsSL https://tailscale.com/install.sh | sh && ok "Tailscale 설치 완료" || fail "Tailscale 설치 실패"
  fi
else
  ok "이미 설치됨 ($(tailscale version | head -1))"
fi
if command -v tailscale >/dev/null; then
  systemctl enable --now tailscaled >/dev/null 2>&1
  if tailscale ip -4 >/dev/null 2>&1; then
    ok "로그인됨 — 이 컴퓨터의 Tailscale IP: ${B}$(tailscale ip -4 | head -1)${N}"
  else
    info "아래에 나오는 로그인 주소를 ${B}아무 기기의 브라우저${N}에서 열어 로그인하세요."
    info "(조작할 태블릿·PC에서 쓸 계정과 ${B}같은 계정${N}이어야 합니다)"
    tailscale up && ok "로그인 완료 — IP: ${B}$(tailscale ip -4 | head -1)${N}" || fail "Tailscale 로그인 실패 — 나중에 'sudo tailscale up' 을 실행하세요"
  fi
  note "Tailscale 관리 페이지(https://login.tailscale.com/admin/machines)에서 이 컴퓨터의 '⋯ → Disable key expiry' 를 눌러 두세요. (안 하면 180일 후 접속이 끊깁니다)"
fi

# =============================================================================
step "2/8  RustDesk 설치"
# =============================================================================
if command -v rustdesk >/dev/null; then
  ok "이미 설치됨 ($(rustdesk --version 2>/dev/null | head -1))"
elif ask "GitHub에서 최신 RustDesk를 받아 설치할까요?" y; then
  apt_install curl ca-certificates python3
  case "$(uname -m)" in
    x86_64) ARCH=x86_64 ;; aarch64|arm64) ARCH=aarch64 ;;
    *) fail "지원하지 않는 CPU: $(uname -m)"; ARCH= ;;
  esac
  if [ -n "$ARCH" ]; then
    URL=$(curl -fsSL https://api.github.com/repos/rustdesk/rustdesk/releases/latest | python3 -c "
import json, re, sys
for a in json.load(sys.stdin)['assets']:
    if re.fullmatch(r'rustdesk-[\d.]+-$ARCH\.deb', a['name']):
        print(a['browser_download_url']); break")
    if [ -z "$URL" ]; then
      fail "다운로드 주소를 찾지 못했습니다. https://github.com/rustdesk/rustdesk/releases 에서 .deb 를 직접 받아 'sudo apt install ./파일.deb' 하세요."
    else
      TMP=$(mktemp -d)
      info "받는 중: $URL"
      curl -fL --progress-bar -o "$TMP/rustdesk.deb" "$URL" && apt_install "$TMP/rustdesk.deb" \
        && ok "RustDesk 설치 완료" || fail "RustDesk 설치 실패"
      rm -rf "$TMP"
    fi
  fi
fi
if command -v rustdesk >/dev/null; then
  systemctl enable --now rustdesk >/dev/null 2>&1 && ok "부팅 시 자동 시작 (rustdesk 서비스)"
fi

# =============================================================================
step "3/8  RustDesk 비밀번호 + IP 직접 접속"
# =============================================================================
if command -v rustdesk >/dev/null; then
  info "원격 접속할 때 입력할 ${B}고정 비밀번호${N}를 정합니다. (일회용 비밀번호는 계속 바뀌어서 불편)"
  if ask "고정 비밀번호를 설정할까요?" y; then
    while true; do
      read -r -s -p "  비밀번호 (8자 이상): " P1 </dev/tty; echo
      read -r -s -p "  한 번 더: " P2 </dev/tty; echo
      if [ "${#P1}" -lt 8 ]; then warn "8자 이상으로 해 주세요."; continue; fi
      if [ "$P1" != "$P2" ]; then warn "두 번 입력한 값이 다릅니다."; continue; fi
      break
    done
    rustdesk --password "$P1" >/dev/null 2>&1 && ok "고정 비밀번호 설정됨" \
      || warn "자동 설정 실패 — RustDesk 창 → ⋮ → 설정 → 보안에서 직접 설정하세요."
    unset P1 P2
  fi
  info "IP 직접 접속: 조작하는 기기에서 ${B}Tailscale IP${N}로 바로 연결하게 해 줍니다 (포트 $RD_PORT)."
  if rustdesk --option direct-server Y >/dev/null 2>&1; then
    ok "IP 직접 접속 켜짐"
  else
    warn "자동 설정 실패 — RustDesk 창 → ⋮ → 설정 → 보안 → 'IP 직접 접속 허용' 을 켜세요."
  fi
  sleep 2
  ss -ltn 2>/dev/null | grep -q ":$RD_PORT " && ok "포트 $RD_PORT 대기 중" \
    || warn "포트 $RD_PORT 가 아직 안 열렸습니다. 잠시 뒤 'ss -ltn | grep $RD_PORT' 로 확인하세요."
else
  warn "RustDesk가 없어 건너뜁니다."
fi

# =============================================================================
step "4/8  화면 설정 (X11, 자동 로그인)"
# =============================================================================
if [ -f "$GDM_CONF" ]; then
  cp -n "$GDM_CONF" "$GDM_CONF.before-rustdesk-setup"
  info "RustDesk는 Wayland보다 ${B}X11${N}에서 훨씬 안정적입니다 (로그인 화면 조작, 승인 창 없음)."
  if grep -qE '^\s*WaylandEnable\s*=\s*false' "$GDM_CONF"; then
    ok "이미 X11 사용 중"
  elif ask "Wayland를 끄고 X11을 쓸까요?" y; then
    ini_set "$GDM_CONF" daemon WaylandEnable false && ok "Wayland 끔" && NEED_SESSION_RESTART=1
  fi
  info "자동 로그인: 재부팅 후 아무도 로그인 안 해도 바로 원격 접속되게 합니다."
  info "(컴퓨터 앞의 누구나 바로 데스크톱을 쓸 수 있게 된다는 뜻이기도 합니다)"
  if grep -qE "^\s*AutomaticLogin\s*=\s*$TARGET_USER\s*$" "$GDM_CONF" \
     && grep -qE '^\s*AutomaticLoginEnable\s*=\s*true' "$GDM_CONF"; then
    ok "이미 자동 로그인 ($TARGET_USER)"
  elif ask "$TARGET_USER 로 자동 로그인을 켤까요?" y; then
    ini_set "$GDM_CONF" daemon AutomaticLoginEnable true
    ini_set "$GDM_CONF" daemon AutomaticLogin "$TARGET_USER"
    ok "자동 로그인 켬" && NEED_SESSION_RESTART=1
  fi
  info "원래 설정 백업: $GDM_CONF.before-rustdesk-setup"
else
  warn "GDM이 아닌 로그인 관리자입니다 ($GDM_CONF 없음). X11/자동 로그인은 직접 설정하세요."
fi

# =============================================================================
step "5/8  절전 모드 끄기"
# =============================================================================
info "컴퓨터가 잠들면 원격 접속이 안 됩니다. (화면 꺼짐은 괜찮습니다)"
if systemctl is-enabled suspend.target 2>/dev/null | grep -q masked; then
  ok "이미 절전 꺼짐"
elif ask "절전/최대 절전 모드를 끌까요?" y; then
  systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target >/dev/null 2>&1 \
    && ok "절전 꺼짐 (되돌리기: sudo systemctl unmask sleep.target suspend.target hibernate.target hybrid-sleep.target)"
fi

# =============================================================================
step "6/8  SSH 서버"
# =============================================================================
info "화면이 안 나오는 등 문제가 생겼을 때 SSH로 들어가 고칠 수 있습니다."
if systemctl list-unit-files ssh.service >/dev/null 2>&1 && systemctl is-enabled ssh >/dev/null 2>&1; then
  ok "이미 켜져 있음"
elif ask "SSH 서버(openssh-server)를 설치할까요?" y; then
  apt_install openssh-server && systemctl enable --now ssh >/dev/null 2>&1 && ok "SSH 켜짐"
fi

# =============================================================================
step "7/8  방화벽 (RustDesk 포트는 Tailscale에서만)"
# =============================================================================
info "RustDesk 포트($RD_PORT)는 모든 네트워크에 열립니다. 학교·회사처럼 공인 IP를 바로 받는 곳이면"
info "인터넷 전체에 노출됩니다. Tailscale(tailscale0)에서 오는 접속만 허용하도록 막습니다."
info "${B}다른 포트(웹 서버, Jupyter 등)는 건드리지 않습니다.${N}"
if ask "방화벽 규칙을 추가할까요?" y; then
  command -v ufw >/dev/null || apt_install ufw
  UFW_WAS_ACTIVE=0; ufw status | grep -q "Status: active" && UFW_WAS_ACTIVE=1
  if [ $UFW_WAS_ACTIVE = 0 ]; then
    # 처음 켜는 경우: 기존처럼 모든 접속을 허용한 채로 RustDesk 포트만 제한
    ufw default allow incoming >/dev/null
    ufw default allow outgoing >/dev/null
  fi
  ufw allow OpenSSH >/dev/null 2>&1 || ufw allow 22/tcp >/dev/null
  ufw allow in on tailscale0 to any port $RD_PORT proto tcp >/dev/null
  ufw allow in on tailscale0 to any port $RD_PORT proto udp >/dev/null
  ufw deny $RD_PORT >/dev/null
  ufw --force enable >/dev/null && ok "방화벽 켜짐: $RD_PORT 은 Tailscale에서만 허용, SSH 허용"
  [ $UFW_WAS_ACTIVE = 0 ] && info "(그 밖의 포트는 이전처럼 모두 허용 상태입니다)"
fi

# =============================================================================
step "8/8  모니터 없이 쓰기 (NVIDIA)"
# =============================================================================
VM_DIR="$REPO_DIR/scripts/virtual-monitor"
if ! command -v nvidia-smi >/dev/null; then
  info "NVIDIA 드라이버가 없어 건너뜁니다. (모니터 없이 'No Displays' 가 뜨면 HDMI 더미 플러그를 쓰세요)"
elif [ -f /etc/X11/xorg.conf.d/20-virtual-monitor.conf ]; then
  ok "이미 설정됨"
else
  info "모니터를 끄거나 뽑으면 RustDesk에 'No Displays' 가 뜹니다."
  info "모니터 포트 하나를 '항상 연결됨'으로 고정해 해결합니다. 화면은 계속 1개라 마우스가 사라지지 않습니다."
  if ask "모니터 없이 쓸 일이 있나요? (가상 모니터 설정)" n; then
    PORT=$(grep -hoE '\((DFP-[0-9]+)\): connected' \
             "$TARGET_HOME/.local/share/xorg/Xorg.0.log" /var/log/Xorg.0.log 2>/dev/null \
           | tail -1 | grep -oE 'DFP-[0-9]+')
    if [ -n "$PORT" ]; then
      info "모니터가 꽂혀 있던 포트를 찾았습니다: ${B}$PORT${N}"
      ask "$PORT 로 설정할까요?" y || PORT=""
    fi
    if [ -z "$PORT" ]; then
      warn "포트를 자동으로 못 찾았습니다. 모니터를 켠 상태에서 다시 실행하거나, docs/05 를 보고 직접 입력하세요."
      read -r -p "  포트 이름 (예: DFP-1, 빈칸이면 건너뜀): " PORT </dev/tty
    fi
    if [ -n "$PORT" ]; then
      echo "  해상도: 1) 3840x2160 (4K)  2) 2560x1440  3) 1920x1080 (원격이 가장 가벼움)"
      read -r -p "  번호 [1]: " RES </dev/tty
      case "${RES:-1}" in 2) WH="2560 1440" ;; 3) WH="1920 1080" ;; *) WH="3840 2160" ;; esac
      # shellcheck disable=SC2086
      bash "$VM_DIR/install.sh" "$PORT" $WH && ok "가상 모니터 설정됨" && NEED_SESSION_RESTART=1
    fi
  fi
fi

# =============================================================================
step "완료"
# =============================================================================
TS_IP=$(tailscale ip -4 2>/dev/null | head -1)
RD_ID=$(sudo -u "$TARGET_USER" rustdesk --get-id 2>/dev/null | tail -1)
cat <<EOF

  ${B}조작하는 기기(태블릿·아이패드·PC)에서:${N}
    1. Tailscale 앱 설치 → ${B}같은 계정${N}으로 로그인 → 켜기
    2. RustDesk 앱 설치 → 접속 칸에 ${B}${G}${TS_IP:-<tailscale ip -4 결과>}${N} 입력 → 연결
    3. 방금 정한 고정 비밀번호 입력

  (참고) RustDesk ID: ${RD_ID:-확인 불가}  — Tailscale 없이 접속할 때만 사용
EOF
for s in "${SUMMARY[@]}"; do echo; echo "  ${Y}※${N} $s"; done

if [ $NEED_SESSION_RESTART = 1 ]; then
  echo
  warn "화면 관련 설정은 ${B}화면 세션을 재시작${N}해야 적용됩니다."
  info "재시작하면 열려 있는 GUI 프로그램은 닫힙니다. (터미널 백그라운드 작업, SSH, 서버 전원은 그대로)"
  if ask "지금 재시작할까요? (나중에: sudo systemctl restart gdm3 또는 재부팅)" n; then
    systemctl restart gdm3
  fi
fi
echo
ok "끝! 자세한 설명: https://github.com/seungmin4987/rustdesk-tailscale-guide"
