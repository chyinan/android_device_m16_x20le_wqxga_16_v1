#!/usr/bin/env python3
"""按 TWRP 语言 XML 实际使用的字符生成可复现字体子集。"""

import argparse
import os
import tempfile

from fontTools.subset import Options, Subsetter
from fontTools.ttLib import TTFont


def parse_args():
    parser = argparse.ArgumentParser(description="生成 TWRP 语言字体子集")
    parser.add_argument("--font", required=True, help="上游完整字体路径")
    parser.add_argument(
        "--language-xml",
        action="append",
        required=True,
        dest="language_xmls",
        help="需要覆盖的语言 XML；可重复指定",
    )
    parser.add_argument("--output", required=True, help="输出 TTF 路径")
    return parser.parse_args()


def collect_unicodes(language_xmls):
    unicodes = set()
    for xml_path in language_xmls:
        with open(xml_path, "r", encoding="utf-8") as stream:
            unicodes.update(ord(character) for character in stream.read() if ord(character) >= 0x20)

    # 覆盖英文、常用标点、箭头、CJK 标点和全角字符，兼顾动态状态文本。
    for first, last in (
        (0x20, 0xFF),
        (0x2000, 0x206F),
        (0x2190, 0x21FF),
        (0x3000, 0x303F),
        (0xFF00, 0xFFEF),
    ):
        unicodes.update(range(first, last + 1))
    return unicodes


def build_subset(font_path, language_xmls, output_path):
    requested_unicodes = collect_unicodes(language_xmls)
    font = TTFont(font_path, recalcTimestamp=False)
    source_cmap = font.getBestCmap() or {}
    retained_unicodes = requested_unicodes.intersection(source_cmap)

    options = Options()
    options.hinting = True
    options.notdef_glyph = True
    options.notdef_outline = True
    options.recommended_glyphs = True
    options.layout_features = ["*"]
    options.name_legacy = True

    subsetter = Subsetter(options=options)
    subsetter.populate(unicodes=retained_unicodes)
    subsetter.subset(font)

    output_directory = os.path.dirname(os.path.abspath(output_path))
    os.makedirs(output_directory, exist_ok=True)
    descriptor, temporary_path = tempfile.mkstemp(prefix="twrp-font-", suffix=".ttf", dir=output_directory)
    os.close(descriptor)
    try:
        font.save(temporary_path)
        generated = TTFont(temporary_path, recalcTimestamp=False)
        generated_cmap = generated.getBestCmap() or {}
        missing = retained_unicodes.difference(generated_cmap)
        generated.close()
        if missing:
            raise RuntimeError("字体子集缺少 {} 个应保留字符".format(len(missing)))
        if os.path.getsize(temporary_path) >= os.path.getsize(font_path):
            raise RuntimeError("字体子集没有缩小")
        os.replace(temporary_path, output_path)
    finally:
        font.close()
        if os.path.exists(temporary_path):
            os.unlink(temporary_path)


def main():
    arguments = parse_args()
    build_subset(arguments.font, arguments.language_xmls, arguments.output)
    print("Generated font subset: {} ({} bytes)".format(arguments.output, os.path.getsize(arguments.output)))


if __name__ == "__main__":
    main()
