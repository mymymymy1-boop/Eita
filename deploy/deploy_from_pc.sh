#!/usr/bin/env bash
# 自宅PC（Git Bash / WSL / macOS）から VPS に「焼肉屋えいた」を配置する。
#   bash deploy/deploy_from_pc.sh            # 既定: main ブランチ・ポータル追加・certbot あり
#   EITA_BRANCH=main SKIP_PORTAL=0 SKIP_CERTBOT=0 bash deploy/deploy_from_pc.sh
set -euo pipefail
KEY=${VPS_KEY:-$HOME/.ssh/vps_bizsp}
HOST=${VPS_HOST:-root@162.43.39.140}
REMOTE=/opt/apps/eita-deploy
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
[ -f "$KEY" ] || { echo "SSH 鍵が見つかりません: $KEY" >&2; exit 1; }

echo "== 1/3 スクリプトを VPS へ転送 ($REMOTE)"
ssh -i "$KEY" "$HOST" "mkdir -p $REMOTE"
scp -i "$KEY" "$HERE/vps_setup.sh" "$HERE/add_portal_card.py" "$HOST:$REMOTE/"

echo "== 2/3 VPS 上で配置スクリプトを実行"
ssh -i "$KEY" "$HOST" "sed -i 's/\r\$//' $REMOTE/vps_setup.sh $REMOTE/add_portal_card.py && chmod +x $REMOTE/vps_setup.sh && EITA_BRANCH=${EITA_BRANCH:-main} EITA_SUBDOMAIN=${EITA_SUBDOMAIN:-eita} SKIP_PORTAL=${SKIP_PORTAL:-0} SKIP_CERTBOT=${SKIP_CERTBOT:-0} bash $REMOTE/vps_setup.sh"

echo "== 3/3 外部から確認"
bash "$HERE/verify.sh"
