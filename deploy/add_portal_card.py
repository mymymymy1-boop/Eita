#!/usr/bin/env python3
"""apps.bizsp.net ポータルの index.html に「焼肉屋えいた」カードを追加する。

ポータルの HTML は git 管理外（/opt/apps/portal/index.html）なので、
既存カードの構造をそのまま複製して文言・リンクだけ差し替える方式。
デザイン・クラス名は既存のものが自動で引き継がれる。

  python3 add_portal_card.py /opt/apps/portal/index.html --href /eita/            # 差分プレビューのみ
  python3 add_portal_card.py /opt/apps/portal/index.html --href /eita/ --write    # 書き込み

- 既に data-app="eita" か eita へのリンクを含むカードがあれば何もしない（重複防止）
- 指定ジャンル（既定「仕事」を含む見出し）の直後の grid 先頭に挿入
- ジャンル見出しの件数バッジ（数字）を +1
- 標準ライブラリのみ・外部依存なし
"""
import argparse
import difflib
import re
import sys
import unicodedata

TITLE = "焼肉屋えいた"
DESC = "小伝馬町の焼肉・ホルモン「Horumon.えいた」公式サイト（電話・Instagram予約）"
EMOJI = "🥩"
MARK = 'data-app="eita"'


def is_emoji_text(s: str) -> bool:
    s = s.strip()
    if not s:
        return False
    return all(unicodedata.category(ch) in ("So", "Sk", "Cf", "Mn", "Zs") or ord(ch) >= 0x1F000 or ch in "‍️"
               for ch in s)


def has_letters(s: str) -> bool:
    return any(unicodedata.category(ch)[0] == "L" for ch in s)


def find_element_end(html: str, start: int, tag: str) -> int:
    """start = 開始タグ '<tag' の位置。同名タグの入れ子を数えて閉じタグ末尾の位置を返す。"""
    pat = re.compile(r"<(/?)(%s)\b[^>]*?(/?)>" % re.escape(tag), re.I)
    depth = 0
    for m in pat.finditer(html, start):
        if m.group(1):  # closing
            depth -= 1
            if depth == 0:
                return m.end()
        elif not m.group(3):  # opening (not self-closing)
            depth += 1
    raise ValueError(f"<{tag}> の閉じタグが見つかりません")


def locate(html: str, genre: str):
    """(grid_open_end, card_start, card_end, badge_span) を返す。"""
    gpos = html.find(genre)
    if gpos < 0:
        raise ValueError(f"ジャンル見出し「{genre}」が見つかりません")
    grid = re.compile(r'<(\w+)\b[^>]*class="[^"]*\bgrid\b[^"]*"[^>]*>', re.I)
    g = grid.search(html, gpos)
    if not g:
        raise ValueError("ジャンル見出しの後に grid が見つかりません")
    card = re.compile(r'<(a|div|article|li)\b[^>]*class="[^"]*card[^"]*"[^>]*>', re.I)
    c = card.search(html, g.end())
    if not c:
        raise ValueError("grid 内にカード要素（class に card を含む a/div/article/li）が見つかりません")
    c_end = find_element_end(html, c.start(), c.group(1))
    # 件数バッジ: 見出し〜grid の間で最初に出る「>数字<」
    badge = None
    m = re.compile(r">(\s*)(\d+)(\s*)<").search(html, gpos, g.start())
    if not m:
        m = re.compile(r">(\s*)(\d+)(\s*)<").search(html, max(0, gpos - 400), gpos)
    if m:
        badge = (m.start(2), m.end(2), int(m.group(2)))
    return g.end(), c.start(), c_end, badge


def build_card(template: str, href: str, title: str, desc: str, emoji: str) -> str:
    card = template
    # href
    card, n = re.subn(r'href="[^"]*"', f'href="{href}"', card, count=1)
    if n == 0:
        raise ValueError("テンプレートカードに href がありません")
    # 外部サイトの target/rel は不要
    card = re.sub(r'\s+target="[^"]*"', "", card)
    card = re.sub(r'\s+rel="[^"]*"', "", card)
    # テキストノードを集める（タグの間の非空テキスト）
    nodes = [(m.start(1), m.end(1), m.group(1)) for m in re.finditer(r">([^<>]+)<", card)]
    nodes = [(s, e, t) for s, e, t in nodes if t.strip() and t.strip().upper() != "NEW"]
    if not nodes:
        raise ValueError("テンプレートカードにテキストがありません")
    repl = {}
    i = 0
    first = nodes[0][2].strip()
    if is_emoji_text(first):
        repl[nodes[0][:2]] = emoji
        i = 1
    elif not has_letters(first):
        i = 1
    # タイトル
    if i < len(nodes):
        t = nodes[i][2]
        lead = t[: len(t) - len(t.lstrip())]
        trail = t[len(t.rstrip()):]
        stripped = t.strip()
        # 絵文字＋タイトルが同一ノードの場合
        head = stripped.split(" ")[0] if " " in stripped else ""
        if head and is_emoji_text(head):
            repl[nodes[i][:2]] = f"{lead}{emoji} {title}{trail}"
        else:
            repl[nodes[i][:2]] = f"{lead}{title}{trail}"
        i += 1
    else:
        raise ValueError("タイトルにあたるテキストが見つかりません")
    # 説明
    if i < len(nodes):
        t = nodes[i][2]
        lead = t[: len(t) - len(t.lstrip())]
        trail = t[len(t.rstrip()):]
        repl[nodes[i][:2]] = f"{lead}{desc}{trail}"
        i += 1
    # 残りのテキスト（タグ・補足など）は空にせず残す
    for (s, e), v in sorted(repl.items(), reverse=True):
        card = card[:s] + v + card[e:]
    # 識別マーカー
    card = re.sub(r"^<(\w+)", rf"<\1 {MARK}", card, count=1)
    return card


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("portal_index")
    ap.add_argument("--href", required=True, help="カードのリンク先（例 /eita/ または https://eita.bizsp.net/）")
    ap.add_argument("--genre", default="仕事", help="挿入先ジャンル見出しに含まれる文字列")
    ap.add_argument("--title", default=TITLE)
    ap.add_argument("--desc", default=DESC)
    ap.add_argument("--emoji", default=EMOJI)
    ap.add_argument("--write", action="store_true", help="実際に書き込む（省略時はプレビューのみ）")
    ap.add_argument("--force", action="store_true", help="重複チェックを無視")
    a = ap.parse_args()

    with open(a.portal_index, encoding="utf-8", newline="") as f:
        html = f.read()

    if not a.force and (MARK in html or re.search(r'href="[^"]*\beita\b[^"]*"', html)):
        print("既に「えいた」のカードがあります。重複登録を避けるため何もしません（--force で強制）")
        return 0

    grid_end, c_start, c_end, badge = locate(html, a.genre)
    template = html[c_start:c_end]
    indent = html[grid_end:c_start]  # 元の1枚目の前にある改行・インデントをそのまま再利用
    if not indent.strip() == "":
        indent = "\n"
    card = build_card(template, a.href, a.title, a.desc, a.emoji)

    new = html[:grid_end] + indent + card + html[grid_end:]
    if badge:
        s, e, n = badge
        new = new[:s] + str(n + 1) + new[e:]
        print(f"件数バッジ: {n} → {n + 1}")
    else:
        print("!! 件数バッジ（数字）が見つからなかったので更新していません")

    print("---- 追加するカード ----")
    print(card)
    print("---- 差分 ----")
    for line in difflib.unified_diff(html.splitlines(), new.splitlines(), "before", "after", lineterm="", n=1):
        print(line)

    if a.write:
        with open(a.portal_index, "w", encoding="utf-8", newline="") as f:
            f.write(new)
        print(f"書き込みました: {a.portal_index}")
    else:
        print("（プレビューのみ。--write で書き込み）")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except ValueError as e:
        print(f"XX {e}", file=sys.stderr)
        sys.exit(2)
