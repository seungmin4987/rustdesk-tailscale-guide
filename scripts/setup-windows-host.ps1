# =============================================================================
#  RustDesk + Tailscale  —  Windows 호스트(조작당할 컴퓨터) 자동 설정
#
#  가장 쉬운 방법: 같은 폴더의 setup-windows-host.bat 을 더블클릭
#  (관리자 권한 요청 창이 뜨면 '예')
#
#  하는 일 (단계마다 물어봅니다):
#    1. Tailscale 설치 + 로그인
#    2. RustDesk 설치 (서비스로 정식 설치)
#    3. RustDesk 고정 비밀번호 + IP 직접 접속 켜기
#    4. 절전 모드 끄기
# =============================================================================
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Step($t) { Write-Host ""; Write-Host "━━━ $t ━━━" -ForegroundColor Cyan }
function Info($t) { Write-Host "  $t" }
function Ok($t)   { Write-Host "  ✔ $t" -ForegroundColor Green }
function Warn($t) { Write-Host "  ! $t" -ForegroundColor Yellow }
function Ask($q, $def = 'y') {
    $hint = if ($def -eq 'y') { '[Y/n]' } else { '[y/N]' }
    $a = Read-Host "  ? $q $hint"
    if ([string]::IsNullOrWhiteSpace($a)) { $a = $def }
    return $a -match '^[Yy]'
}

# ---------- 관리자 권한 확인 ----------
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "관리자 권한으로 다시 실행합니다..."
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

Write-Host ""
Write-Host "RustDesk + Tailscale 원격 데스크톱 — Windows 호스트 설정" -ForegroundColor White
Write-Host ""
if (-not (Ask "시작할까요?")) { exit }

$hasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)
if (-not $hasWinget) {
    Warn "winget 이 없습니다. Microsoft Store에서 '앱 설치 관리자(App Installer)'를 설치한 뒤 다시 실행하거나,"
    Warn "https://tailscale.com/download 와 https://github.com/rustdesk/rustdesk/releases 에서 직접 설치하세요."
}
function Install-Pkg($id, $name) {
    if (-not $hasWinget) { Warn "$name 설치를 건너뜁니다 (winget 없음)"; return }
    Info "$name 설치 중... (1~2분 걸릴 수 있습니다)"
    winget install --id $id -e --silent --accept-source-agreements --accept-package-agreements | Out-Host
}

# =============================================================================
Step "1/4  Tailscale"
# =============================================================================
Info "기기들끼리만 통하는 사설 네트워크를 만듭니다. 이 PC에 100.x.y.z 주소가 생깁니다."
$ts = "$env:ProgramFiles\Tailscale\tailscale.exe"
if (Test-Path $ts) { Ok "이미 설치됨" }
elseif (Ask "Tailscale을 설치할까요?") { Install-Pkg 'Tailscale.Tailscale' 'Tailscale' }

if (Test-Path $ts) {
    $ip = (& $ts ip -4 2>$null | Select-Object -First 1)
    if ($ip) { Ok "로그인됨 — 이 PC의 Tailscale IP: $ip" }
    else {
        Info "브라우저가 열리면 로그인하세요. (조작할 태블릿·PC와 같은 계정!)"
        & $ts up | Out-Host
        $ip = (& $ts ip -4 2>$null | Select-Object -First 1)
        if ($ip) { Ok "로그인 완료 — IP: $ip" } else { Warn "로그인이 끝나지 않았습니다. 작업 표시줄 Tailscale 아이콘에서 Log in 하세요." }
    }
}

# =============================================================================
Step "2/4  RustDesk 설치"
# =============================================================================
$rd = "$env:ProgramFiles\RustDesk\rustdesk.exe"
if (Test-Path $rd) { Ok "이미 설치됨" }
elseif (Ask "RustDesk를 설치할까요?") { Install-Pkg 'RustDesk.RustDesk' 'RustDesk' }

if (Test-Path $rd) {
    $svc = Get-Service -Name RustDesk -ErrorAction SilentlyContinue
    if ($svc) {
        Set-Service RustDesk -StartupType Automatic
        if ($svc.Status -ne 'Running') { Start-Service RustDesk }
        Ok "RustDesk 서비스 실행 중 (재부팅·로그인 화면에서도 접속 가능)"
    } else {
        Warn "RustDesk 서비스가 없습니다. RustDesk 창을 열고 '설치' 버튼을 눌러 정식 설치하세요."
    }
}

# =============================================================================
Step "3/4  RustDesk 비밀번호 + IP 직접 접속"
# =============================================================================
if (Test-Path $rd) {
    Start-Sleep -Seconds 3
    if (Ask "고정 비밀번호를 설정할까요? (원격 접속할 때 입력할 비밀번호)") {
        while ($true) {
            $p1 = Read-Host "  비밀번호 (8자 이상)" -AsSecureString
            $p2 = Read-Host "  한 번 더" -AsSecureString
            $s1 = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($p1))
            $s2 = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($p2))
            if ($s1.Length -lt 8) { Warn "8자 이상으로 해 주세요."; continue }
            if ($s1 -ne $s2) { Warn "두 번 입력한 값이 다릅니다."; continue }
            break
        }
        & $rd --password $s1 | Out-Null
        Remove-Variable s1, s2, p1, p2
        Ok "고정 비밀번호 설정 요청 완료"
    }
    & $rd --option direct-server Y | Out-Null
    Ok "IP 직접 접속 켜기 요청 완료 (포트 21118)"
    Info "확인: RustDesk 창 → ⋮ → 설정 → 보안 에서 '고정 비밀번호'와 'IP 직접 접속 허용'이 켜져 있는지 봐 주세요."
}

# =============================================================================
Step "4/4  절전 모드 끄기"
# =============================================================================
Info "PC가 잠들면 원격 접속이 안 됩니다. (화면 꺼짐은 괜찮습니다)"
if (Ask "전원이 연결된 상태에서 절전/최대 절전을 끌까요?") {
    powercfg /change standby-timeout-ac 0
    powercfg /change hibernate-timeout-ac 0
    Ok "절전 꺼짐 (되돌리기: 설정 → 시스템 → 전원)"
}

# =============================================================================
Step "완료"
# =============================================================================
$ip = if (Test-Path $ts) { & $ts ip -4 2>$null | Select-Object -First 1 } else { $null }
if (-not $ip) { $ip = '<Tailscale 아이콘에서 확인>' }
Write-Host ""
Write-Host "  조작하는 기기(태블릿·아이패드·PC)에서:" -ForegroundColor White
Write-Host "    1. Tailscale 앱 설치 → 같은 계정으로 로그인 → 켜기"
Write-Host "    2. RustDesk 앱 설치 → 접속 칸에 " -NoNewline; Write-Host $ip -ForegroundColor Green -NoNewline; Write-Host " 입력 → 연결"
Write-Host "    3. 방금 정한 고정 비밀번호 입력"
Write-Host ""
Warn "Tailscale 관리 페이지(https://login.tailscale.com/admin/machines)에서 이 PC의 '⋯ → Disable key expiry' 를 눌러 두세요."
Write-Host ""
Read-Host "  Enter 를 누르면 닫힙니다"
