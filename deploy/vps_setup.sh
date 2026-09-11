#!/usr/bin/env bash
# =============================================================================
# 焼肉屋えいた（Horumon.えいた）サイトを XServer VPS（bizsp.net）に配置する
#
#   実行場所 : VPS 上で root（ssh -i ~/.ssh/vps_bizsp root@162.43.39.140）
#   何度実行しても同じ結果になる（冪等）。
#
#   配置先   : /opt/apps/eita-src  … GitHub クローン（.git を含む・配信しない）
#              /opt/apps/eita      … nginx が配信する純静的ディレクトリ（.git なし）
#   公開URL  : https://apps.bizsp.net/eita/   … ポータル root への symlink（DNS 不要・即時）
#              https://eita.bizsp.net/        … 専用サブドメイン（Value-Domain に A レコード追加後）
#   ポータル : /opt/apps/portal/index.html にカード追加（事前に index.html.bak-eita を作成）
#
#   環境変数で調整:
#     EITA_BRANCH=main          クローンするブランチ
#     EITA_SUBDOMAIN=eita       サブドメイン（<sub>.bizsp.net）
#     SKIP_PORTAL=1             ポータルカード追加をしない
#     SKIP_CERTBOT=1            certbot を実行しない
#     PORTAL_GENRE="仕事"       カードを入れるジャンル見出しの文字列
# =============================================================================
set -euo pipefail

NAME=eita
REPO_URL=${EITA_REPO_URL:-https://github.com/mymymymy1-boop/Eita.git}
BRANCH=${EITA_BRANCH:-main}
SUB=${EITA_SUBDOMAIN:-eita}.bizsp.net
VPS_IP=${VPS_IP:-162.43.39.140}
SRC=/opt/apps/${NAME}-src
WEB=/opt/apps/${NAME}
PORTAL=/opt/apps/portal
PORTAL_INDEX=${PORTAL}/index.html
SITE_AVAIL=/etc/nginx/sites-available/${NAME}
SITE_ENABLED=/etc/nginx/sites-enabled/${NAME}
STAMP=$(date +%Y%m%d-%H%M%S)
SKIP_PORTAL=${SKIP_PORTAL:-0}
SKIP_CERTBOT=${SKIP_CERTBOT:-0}
PORTAL_GENRE=${PORTAL_GENRE:-仕事}
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

log()  { printf '\n\033[1;36m== %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!! %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31mXX %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "root で実行してください"
for c in git nginx python3 curl; do command -v "$c" >/dev/null || die "$c が見つかりません"; done
[ -d "$PORTAL" ] || die "ポータル $PORTAL が見つかりません（VPS を間違えていませんか）"

# -----------------------------------------------------------------------------
log "1/7 GitHub から取得 ($REPO_URL @ $BRANCH) → $SRC"
if [ -d "$SRC/.git" ]; then
  git -C "$SRC" fetch --depth 1 origin "$BRANCH"
  git -C "$SRC" checkout -q -B "$BRANCH" FETCH_HEAD
else
  git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$SRC"
fi
[ -f "$SRC/index.html" ] || die "$SRC/index.html がありません"
[ -f "$SRC/hero_video.mp4" ] || die "$SRC/hero_video.mp4 がありません"
grep -q 'Horumon.えいた' "$SRC/index.html" || die "index.html の内容が想定と違います"

# -----------------------------------------------------------------------------
log "2/7 配信ディレクトリを作成 → $WEB（.git / deploy / 重複動画は除外）"
if [ -d "$WEB" ] && [ ! -L "$WEB" ]; then
  cp -a "$WEB" "$WEB.bak-$STAMP"
  echo "既存をバックアップ: $WEB.bak-$STAMP"
fi
NEW="$WEB.new-$STAMP"
rm -rf "$NEW"; mkdir -p "$NEW"
( cd "$SRC" && find . -mindepth 1 -maxdepth 1 \
    ! -name .git ! -name deploy ! -name '*.md' ! -name 'hero video.mp4' ! -name '.gitignore' \
    -exec cp -a {} "$NEW"/ \; )
if [ -e "$WEB" ]; then rm -rf "$WEB.old"; mv "$WEB" "$WEB.old"; fi
mv "$NEW" "$WEB"; rm -rf "$WEB.old"
chmod -R a+rX "$WEB"
echo "配信ファイル:"; ls -la "$WEB"

# -----------------------------------------------------------------------------
log "3/7 ポータル配下に公開（symlink）→ https://apps.bizsp.net/${NAME}/"
if [ -e "$PORTAL/$NAME" ] && [ ! -L "$PORTAL/$NAME" ]; then
  die "$PORTAL/$NAME が既に実体として存在します（別サイトと重複）。確認してから再実行してください"
fi
ln -sfn "$WEB" "$PORTAL/$NAME"
ls -la "$PORTAL/$NAME"

# -----------------------------------------------------------------------------
log "4/7 nginx server block（$SUB）"
if [ -f "$SITE_AVAIL" ]; then
  echo "既存の $SITE_AVAIL を保持（certbot 適用済みの可能性があるため上書きしません）"
  cp -a "$SITE_AVAIL" "$SITE_AVAIL.bak-$STAMP"
else
  cat > "$SITE_AVAIL" <<NGINX
# 焼肉屋えいた（静的サイト・pm2 不使用）。443 は certbot が追記する
server {
    listen 80;
    server_name ${SUB};
    root ${WEB};
    index index.html;

    location ~ /\\. { deny all; }                       # .git 等の露出防止
    location / { try_files \$uri \$uri/ =404; }
    location = /index.html { add_header Cache-Control "no-cache"; }
    location ~* \\.(mp4|jpg|jpeg|png|webp)\$ {
        add_header Cache-Control "public, max-age=604800";
    }
}
NGINX
  echo "作成: $SITE_AVAIL"
fi
ln -sfn "$SITE_AVAIL" "$SITE_ENABLED"
nginx -t
systemctl reload nginx

# -----------------------------------------------------------------------------
log "5/7 HTTPS（certbot）"
dns_ok=0
if command -v dig >/dev/null; then
  a=$(dig +short @dns1.name-services.com "$SUB" A 2>/dev/null | tail -n1 || true)
else
  a=$(getent hosts "$SUB" | awk '{print $1}' | tail -n1 || true)
fi
if [ "$a" = "$VPS_IP" ]; then dns_ok=1; fi
if [ -f "/etc/letsencrypt/live/$SUB/fullchain.pem" ]; then
  echo "証明書は取得済み: /etc/letsencrypt/live/$SUB/"
elif [ "$SKIP_CERTBOT" = 1 ]; then
  warn "SKIP_CERTBOT=1 のため certbot を実行しません"
elif [ "$dns_ok" = 1 ]; then
  if certbot --nginx -d "$SUB" --redirect -n --keep-until-expiring; then
    echo "certbot 成功"
  else
    warn "certbot がエラー終了。/etc/letsencrypt/live/$SUB/ に証明書があれば site config を手書き（メモ vps-subdomain-dns-certbot-tips §4）"
  fi
else
  warn "DNS 未反映（$SUB → '${a:-なし}'）。Value-Domain に  a  ${EITA_SUBDOMAIN:-eita}  ${VPS_IP}  を追加後、このスクリプトを再実行すると certbot が走ります"
  warn "それまでは https://apps.bizsp.net/${NAME}/ で公開済みです"
fi

# -----------------------------------------------------------------------------
log "6/7 ポータル apps.bizsp.net にカード追加"
if [ "$SKIP_PORTAL" = 1 ]; then
  warn "SKIP_PORTAL=1 のためポータルは変更しません"
else
  ADD="$HERE/add_portal_card.py"
  [ -f "$ADD" ] || ADD="$SRC/deploy/add_portal_card.py"
  [ -f "$ADD" ] || die "add_portal_card.py が見つかりません"
  if [ -f "/etc/letsencrypt/live/$SUB/fullchain.pem" ]; then
    CARD_HREF="https://${SUB}/"
  else
    CARD_HREF="/${NAME}/"
  fi
  if [ ! -f "$PORTAL_INDEX.bak-eita" ]; then
    cp -a "$PORTAL_INDEX" "$PORTAL_INDEX.bak-eita"
    echo "バックアップ: $PORTAL_INDEX.bak-eita"
  else
    cp -a "$PORTAL_INDEX" "$PORTAL_INDEX.bak-eita-$STAMP"
    echo "バックアップ: $PORTAL_INDEX.bak-eita-$STAMP"
  fi
  if python3 "$ADD" "$PORTAL_INDEX" --href "$CARD_HREF" --genre "$PORTAL_GENRE" --write; then
    echo "ポータル更新完了（リンク先 $CARD_HREF）"
  else
    warn "自動追加できませんでした。ポータルは変更していません。deploy/portal_card_eita.html を参考に手で追加してください"
  fi
fi

# -----------------------------------------------------------------------------
log "7/7 動作確認（VPS 内から）"
chk() { # label url [extra curl args]
  local label=$1 url=$2; shift 2
  local out; out=$(curl -ks -o /dev/null -w '%{http_code} %{content_type} %{size_download}B' "$@" "$url" || true)
  printf '  %-34s %s\n' "$label" "$out"
}
chk "portal top"       "https://apps.bizsp.net/"                     --resolve "apps.bizsp.net:443:127.0.0.1"
chk "eita page (path)" "https://apps.bizsp.net/${NAME}/"             --resolve "apps.bizsp.net:443:127.0.0.1"
chk "eita video (path)" "https://apps.bizsp.net/${NAME}/hero_video.mp4" --resolve "apps.bizsp.net:443:127.0.0.1" -r 0-1023
chk "eita page (http sub)" "http://${SUB}/"                          --resolve "${SUB}:80:127.0.0.1"
if [ -f "/etc/letsencrypt/live/$SUB/fullchain.pem" ]; then
  chk "eita page (https sub)" "https://${SUB}/"                      --resolve "${SUB}:443:127.0.0.1"
fi
if curl -ks --resolve "apps.bizsp.net:443:127.0.0.1" "https://apps.bizsp.net/" | grep -q 'data-app="eita"'; then
  echo "  portal card                        OK（data-app=\"eita\" あり）"
else
  echo "  portal card                        なし"
fi

log "完了"
echo "  公開URL（即時）: https://apps.bizsp.net/${NAME}/"
echo "  公開URL（本命）: https://${SUB}/  （DNS + certbot 後）"
echo "  配置場所      : $WEB   （クローン: $SRC）"
echo "  ポータル      : https://apps.bizsp.net/  （控え: $PORTAL_INDEX.bak-eita）"
echo "  更新方法      : このスクリプトを再実行（git pull → 配信ディレクトリ再生成）"
