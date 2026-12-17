#!/usr/bin/env python3
"""把 2×2 商品套图切 4 格并放大为 1024×1024 RGBA 商品图（PIL）。

用法：python3 tools/slice_item_sheet.py <已抠透明底的套图.png> <输出目录> <左上id> <右上id> <左下id> <右下id>
输出：<输出目录>/item_<id>_v1.png；顺序：左上 → 右上 → 左下 → 右下；每格 512×512 用 LANCZOS 放大到 1024×1024。
id 传 `-` 表示该格留空跳过。
"""
import os
import sys

from PIL import Image

FRAME_SIZE = 1024


def main():
    args = sys.argv[1:]
    if len(args) < 6:
        print(__doc__)
        sys.exit(1)
    src_path, out_dir = args[0], args[1]
    names = args[2:6]
    sheet = Image.open(src_path).convert("RGBA")
    half_w, half_h = sheet.width // 2, sheet.height // 2
    boxes = [
        (0, 0, half_w, half_h),
        (half_w, 0, sheet.width, half_h),
        (0, half_h, half_w, sheet.height),
        (half_w, half_h, sheet.width, sheet.height),
    ]
    os.makedirs(out_dir, exist_ok=True)
    for name, box in zip(names, boxes):
        if name == "-":
            continue
        frame = sheet.crop(box).resize((FRAME_SIZE, FRAME_SIZE), Image.LANCZOS)
        path = os.path.join(out_dir, f"item_{name}_v1.png")
        frame.save(path)
        print(f"item_{name}_v1.png", frame.size, frame.mode, frame.getchannel("A").getbbox())


if __name__ == "__main__":
    main()
