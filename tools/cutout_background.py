#!/usr/bin/env python3
"""将纯色背景素材抠成透明底 RGBA PNG（PIL）。

用法：python3 tools/cutout_background.py <输入.png> <输出.png> [容差=48]
做法：取顶部两角平均色为背景色，从四边向内 flood fill 剔除与背景色接近（RGB 绝对差之和 ≤ 容差）
的连通区域；紧邻透明区的 1px 保留边缘按与背景色距离映射半透明 alpha；最后做一遍绿幕去溢色清理
（绿通道明显高于红通道的像素置透明），去掉绿底上的接触阴影与边缘绿边。
"""
import sys
from collections import deque

from PIL import Image


def cutout(src_path, dst_path, tolerance=48):
    image = Image.open(src_path).convert("RGBA")
    width, height = image.size
    px = image.load()
    bg = tuple((px[0, 0][i] + px[width - 1, 0][i]) // 2 for i in range(3))

    def is_bg(x, y):
        r, g, b, _ = px[x, y]
        return abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) <= tolerance

    visited = [[False] * width for _ in range(height)]
    queue = deque()
    for x in range(width):
        for y in (0, height - 1):
            if not visited[y][x] and is_bg(x, y):
                visited[y][x] = True
                queue.append((x, y))
    for y in range(height):
        for x in (0, width - 1):
            if not visited[y][x] and is_bg(x, y):
                visited[y][x] = True
                queue.append((x, y))
    while queue:
        x, y = queue.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < width and 0 <= ny < height and not visited[ny][nx] and is_bg(nx, ny):
                visited[ny][nx] = True
                queue.append((nx, ny))

    for y in range(height):
        for x in range(width):
            if visited[y][x]:
                px[x, y] = (0, 0, 0, 0)

    is_green_bg = bg[1] > bg[0] + 16 and bg[1] > bg[2] + 16

    edge = []
    for y in range(height):
        for x in range(width):
            if visited[y][x]:
                continue
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < width and 0 <= ny < height and visited[ny][nx]:
                    edge.append((x, y))
                    break
    for x, y in edge:
        r, g, b, _ = px[x, y]
        dist = abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2])
        alpha = max(40, min(255, int(255 * dist / (tolerance * 2))))
        px[x, y] = (r, g, b, alpha)

    if is_green_bg:
        for y in range(height):
            for x in range(width):
                r, g, b, a = px[x, y]
                if a and g > r + 6:
                    px[x, y] = (0, 0, 0, 0)

    image.save(dst_path)


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    tolerance = int(sys.argv[3]) if len(sys.argv) > 3 else 48
    cutout(sys.argv[1], sys.argv[2], tolerance)


if __name__ == "__main__":
    main()
