#!/usr/bin/env python3
"""Builds assets/fonts/KanjiAccent.ttf: a tiny subset of Dela Gothic One
(SIL Open Font License) holding only the kanji used by the game.

Usage:  python3 tools/make_kanji_font.py <DelaGothicOne-Regular.ttf> [output]
"""
import os
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

TEXT = (
    "忍嵐風雷影勝敗刃命気疾扇貫吸速遠瞬球返蘇泉斬陣替極夕月雨鴉紙鬼技術始終闘強敵襲門炎闇光剣盾爆封滅誉夢望怒恐悟覚醒"
    "戦乱世界天地人心体力魂念願祈祝祭礼愛熱冷空虚実真善悪美正邪剛柔陰陽動静進退攻守誘伏奇突蹴投射砕裂断切磨研修練鍛習"
    "学問答話語言声音楽歌舞絵書道茶花鳥雪山水川海森林竹松梅桜楓紅葉落根幹枝育成成長衰老少青春白黒赤黄緑紫金銀銅鉄鋼"
    "石岩砂塵泥火木土日星雲霧霞虹電滝潮波浪島岸崖峰谷峡野原田園庭寺社宮城塔橋戸窓壁床畳巻物刀槍斧弓矢甲冑兜鎧足手覆面"
    "仮装束衣袴帯紐結縄網罠針糸布筆墨印符札護守玉鏡鍵錠扉開閉破壊亡絶祖伝承継続連鎖縁果報恩仇復讐恨怨呪祟妖魔怪異変"
    "化幻現構造秩序混沌法則規律禁忌秘密隠蔽潜黒黎明曙輝煌燦爛眩閃耀灼焔煙灰燃焼発轟鳴響寂沈黙無零壱弐参肆伍陸漆捌玖拾"
    "百千万億兆"
)


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    src = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "fonts", "KanjiAccent.ttf")
    font = TTFont(src)
    cmap = font.getBestCmap()
    missing = [c for c in dict.fromkeys(TEXT) if ord(c) not in cmap]
    if missing:
        print("missing glyphs:", "".join(missing))
    opts = subset.Options()
    opts.layout_features = ["*"]
    opts.name_IDs = ["*"]
    opts.notdef_outline = True
    sub = subset.Subsetter(opts)
    sub.populate(text=TEXT)
    sub.subset(font)
    for rec in font["name"].names:
        if rec.nameID in (1, 4, 6, 16):
            rec.string = "KanjiAccent"
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    font.save(out)
    print("wrote", out, os.path.getsize(out), "bytes,", len(set(TEXT)), "glyphs")


if __name__ == "__main__":
    main()
