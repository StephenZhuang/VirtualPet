#!/usr/bin/env python3
"""把 2×2 四帧套图切片并放大为 1024×1024 RGBA 序列帧（PIL）。

用法：python3 tools/slice_action_sheet.py <已抠透明底的套图.png> <输出目录> <主题名>
输入：1024×1024 RGBA 透明底四宫格套图；输出：<输出目录>/turtle_<主题名>_v1_01.png … _04.png
顺序：左上 → 右上 → 左下 → 右下；每格 512×512 用 LANCZOS 放大到 1024×1024。
"""
import os
import sys

from PIL import Image

FRAME_SIZE = 1024


def main():
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(1)
    src_path, out_dir, theme = sys.argv[1], sys.argv[2], sys.argv[3]
    sheet = Image.open(src_path).convert("RGBA")
    half_w, half_h = sheet.width // 2, sheet.height // 2
    boxes = [
        (0, 0, half_w, half_h),
        (half_w, 0, sheet.width, half_h),
        (0, half_h, half_w, sheet.height),
        (half_w, half_h, sheet.width, sheet.height),
    ]
    os.makedirs(out_dir, exist_ok=True)
    for index, box in enumerate(boxes, start=1):
        frame = sheet.crop(box).resize((FRAME_SIZE, FRAME_SIZE), Image.LANCZOS)
        frame.save(os.path.join(out_dir, f"turtle_{theme}_v1_{index:02d}.png"))
        print(f"turtle_{theme}_v1_{index:02d}.png", frame.size, frame.mode, frame.getchannel("A").getbbox())


if __name__ == "__main__":
    main()
