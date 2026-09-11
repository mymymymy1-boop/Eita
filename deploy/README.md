# 焼肉屋えいた サイトの VPS 公開手順（bizsp.net）

`index.html`（画像は base64 埋め込み）＋ `hero_video.mp4` の静的サイトを、いつもの
**XServer VPS（162.43.39.140 / bizsp.net）** に置き、ポータル **apps.bizsp.net** にカードを追加する。

| 項目 | 値 |
|---|---|
| 公開URL（即時・DNS 不要） | https://apps.bizsp.net/eita/ |
| 公開URL（本命・DNS 追加後） | https://eita.bizsp.net/ |
| VPS 配置場所 | `/opt/apps/eita`（配信用・.git なし）／ `/opt/apps/eita-src`（GitHub クローン） |
| ポータル | `/opt/apps/portal/index.html`（変更前に `index.html.bak-eita` を自動作成） |
| ポータル symlink | `/opt/apps/portal/eita → /opt/apps/eita` |
| nginx | `/etc/nginx/sites-available/eita`（静的配信・pm2 不使用・`.git` 拒否） |
| ジャンル | 💼 仕事＆プライベート（先頭に NEW カード・件数バッジ +1） |

サイトは相対パス（`hero_video.mp4`）しか使っていないので、サブパス `/eita/` でもサブドメイン直下でも
画像・動画はそのまま読み込める。

## 実行（自宅PC から 1 コマンド）

```powershell
# Windows PowerShell（リポジトリのルートで）
powershell -ExecutionPolicy Bypass -File deploy\deploy_from_pc.ps1
```
```bash
# Git Bash / WSL / macOS
bash deploy/deploy_from_pc.sh
```

やること: `vps_setup.sh` と `add_portal_card.py` を scp で VPS に送り、VPS 上で `vps_setup.sh` を実行する。
`vps_setup.sh` は何度実行しても安全（冪等）で、以下を順に行う。

1. GitHub `mymymymy1-boop/Eita`（public）を `/opt/apps/eita-src` に clone / 更新
2. `.git`・`deploy/`・重複ファイル `hero video.mp4` を除いて `/opt/apps/eita` に配信ファイルを生成（既存があれば `.bak-日時` に退避）
3. `/opt/apps/portal/eita` に symlink → **https://apps.bizsp.net/eita/ で即公開**
4. nginx server block `eita.bizsp.net` を作成（既にあれば触らない）→ `nginx -t` → reload
5. 権威 DNS に `eita.bizsp.net` の A レコードがあれば `certbot --nginx -d eita.bizsp.net --redirect`
6. ポータル `index.html` をバックアップし、`add_portal_card.py` でカードを追加（既にあれば何もしない）
7. VPS 内から HTTP ステータス・動画の Range 応答・ポータルのカード有無を確認

### あなたの唯一の手作業（本命 URL を使う場合）

Value-Domain の「DNS 情報変更」に 1 行追加（既存行は消さない）:

```
a  eita  162.43.39.140
```

追加後にもう一度 `deploy_from_pc.ps1` を実行すると certbot が走り、https://eita.bizsp.net/ が有効になる。
その回でポータルカードのリンク先も `https://eita.bizsp.net/` に切り替えたい場合は、
VPS で `python3 /opt/apps/eita-deploy/add_portal_card.py /opt/apps/portal/index.html --href https://eita.bizsp.net/ --force --write`
の前に `index.html.bak-eita` から戻すか、`href="/eita/"` を手で置換する（`/eita/` のままでも動作に問題はない）。

## 公開後の確認

```bash
bash deploy/verify.sh
```

- ページ 200 / `hero_video.mp4` HEAD 200・Range 206（`Content-Type: video/mp4`）
- https://apps.bizsp.net/ に `data-app="eita"` のカードがあり、クリックで遷移
- スマホ: Chrome DevTools の iPhone 幅（390px）で横スクロールなし・動画（muted autoplay）再生

## 戻し方

```bash
cp -a /opt/apps/portal/index.html.bak-eita /opt/apps/portal/index.html   # ポータル
rm /opt/apps/portal/eita                                                  # 暫定 URL
rm /etc/nginx/sites-enabled/eita && nginx -t && systemctl reload nginx    # サブドメイン
```

## 各ファイル

| ファイル | 役割 |
|---|---|
| `vps_setup.sh` | VPS 上で実行する本体（root・冪等） |
| `add_portal_card.py` | ポータルに既存カード構造を複製してカードを追加（重複検出・件数バッジ +1・差分表示） |
| `deploy_from_pc.ps1` / `deploy_from_pc.sh` | 自宅PC からの実行ランチャー（scp + ssh） |
| `verify.sh` | 外部からの公開確認 |
| `portal_card_eita.html` | 自動追加できなかった場合の手動用カード |
