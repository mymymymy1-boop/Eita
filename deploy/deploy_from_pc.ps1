# =============================================================================
# 自宅PC（Windows / PowerShell）から VPS に「焼肉屋えいた」を配置する
#
#   使い方（リポジトリのルートで）:
#     powershell -ExecutionPolicy Bypass -File deploy\deploy_from_pc.ps1
#   オプション:
#     -Branch main            クローンするブランチ（既定 main）
#     -SkipPortal             ポータルにカードを追加しない
#     -SkipCertbot            certbot を実行しない
#     -KeyPath <path>         SSH 鍵（既定 %USERPROFILE%\.ssh\vps_bizsp）
#
#   中身: deploy/vps_setup.sh と deploy/add_portal_card.py を scp で VPS に送り、
#         VPS 上で vps_setup.sh を実行するだけ（改行コードは VPS 側で LF に統一）。
# =============================================================================
param(
  [string]$KeyPath = "$env:USERPROFILE\.ssh\vps_bizsp",
  [string]$VpsHost = "root@162.43.39.140",
  [string]$Branch = "main",
  [string]$Subdomain = "eita",
  [switch]$SkipPortal,
  [switch]$SkipCertbot
)
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$remoteDir = "/opt/apps/eita-deploy"

if (-not (Test-Path $KeyPath)) { throw "SSH 鍵が見つかりません: $KeyPath" }

Write-Host "== 1/3 スクリプトを VPS へ転送 ($remoteDir)"
ssh -i $KeyPath $VpsHost "mkdir -p $remoteDir"
scp -i $KeyPath "$here\vps_setup.sh" "$here\add_portal_card.py" "${VpsHost}:$remoteDir/"

Write-Host "== 2/3 VPS 上で配置スクリプトを実行"
$envs = "EITA_BRANCH=$Branch EITA_SUBDOMAIN=$Subdomain"
if ($SkipPortal)  { $envs += " SKIP_PORTAL=1" }
if ($SkipCertbot) { $envs += " SKIP_CERTBOT=1" }
ssh -i $KeyPath $VpsHost "sed -i 's/\r$//' $remoteDir/vps_setup.sh $remoteDir/add_portal_card.py && chmod +x $remoteDir/vps_setup.sh && $envs bash $remoteDir/vps_setup.sh"

Write-Host "== 3/3 外部から確認"
foreach ($u in @("https://apps.bizsp.net/eita/", "https://apps.bizsp.net/eita/hero_video.mp4", "https://$Subdomain.bizsp.net/")) {
  try {
    $r = Invoke-WebRequest -Uri $u -Method Head -UseBasicParsing -TimeoutSec 20
    Write-Host ("  {0,-48} {1} {2}" -f $u, $r.StatusCode, $r.Headers["Content-Type"])
  } catch {
    Write-Host ("  {0,-48} NG ({1})" -f $u, $_.Exception.Message)
  }
}
Write-Host "ブラウザで https://apps.bizsp.net/ を開き「焼肉屋えいた」カードから遷移できることを確認してください"
