#!/usr/bin/env bash
# 公開後の外部確認（bizsp.net に到達できる PC から実行）。
#   bash deploy/verify.sh
SUB=${EITA_SUBDOMAIN:-eita}.bizsp.net
ok=0; ng=0
chk() { # label expected-regex url [curl args...]
  local label=$1 exp=$2 url=$3; shift 3
  local code; code=$(curl -sS -o /dev/null -w '%{http_code}' --max-time 20 "$@" "$url" 2>/dev/null || echo ERR)
  if [[ "$code" =~ $exp ]]; then printf '  OK  %-46s %s\n' "$label" "$code"; ok=$((ok+1)); else printf '  NG  %-46s %s\n' "$label" "$code"; ng=$((ng+1)); fi
}
echo "== 焼肉屋えいた 公開確認"
chk "ページ  https://apps.bizsp.net/eita/"          '^200$' https://apps.bizsp.net/eita/
chk "動画    hero_video.mp4 (HEAD)"                 '^200$' https://apps.bizsp.net/eita/hero_video.mp4 -I
chk "動画    Range 0-1023 → 206"                    '^206$' https://apps.bizsp.net/eita/hero_video.mp4 -r 0-1023
chk "ポータル https://apps.bizsp.net/"              '^200$' https://apps.bizsp.net/
if curl -sS --max-time 20 https://apps.bizsp.net/ | grep -q 'data-app="eita"'; then
  echo "  OK  ポータルに「焼肉屋えいた」カードあり"; ok=$((ok+1))
else
  echo "  NG  ポータルにカードが見つからない"; ng=$((ng+1))
fi
ct=$(curl -sSI --max-time 20 https://apps.bizsp.net/eita/hero_video.mp4 2>/dev/null | tr -d '\r' | awk -F': ' 'tolower($1)=="content-type"{print $2}')
echo "      動画 Content-Type: ${ct:-?}（video/mp4 であること）"
if getent hosts "$SUB" >/dev/null 2>&1 || nslookup "$SUB" >/dev/null 2>&1; then
  chk "本命    https://$SUB/"                        '^200$' "https://$SUB/"
  chk "本命    http→https リダイレクト"              '^30[18]$' "http://$SUB/"
else
  echo "  --  $SUB は DNS 未登録（Value-Domain に  a  ${EITA_SUBDOMAIN:-eita}  162.43.39.140  を追加）"
fi
echo "== OK $ok / NG $ng"
echo "スマホ表示: Chrome DevTools の端末エミュレーション（iPhone 幅 390px）で横スクロールが出ないこと・動画が再生されることを目視"
[ "$ng" = 0 ]
