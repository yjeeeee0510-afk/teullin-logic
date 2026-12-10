"""8.3 틀린그림 추가 그림(A-062·D-031) 누끼: art-src/spot83/X1~X10 (파란 바탕 #0047FF, 2줄×3칸).

사용법: python3 tools/matting/spot83.py [X1 X2 ...]   (없으면 10장 모두)
결과: tools/matting/out83/<이름>.webp(높이 260) + qa_<장>.png 검수표. 칸 순서는 art-src/request-spot-8.3.json.
"""
import os, sys, json
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import chroma

ROOT = chroma.ROOT
OUT = os.path.join(ROOT, 'tools', 'matting', 'out83')


from scipy import ndimage

# 물건별 손질 (칸 = 2줄×3칸, 512×512)
# solid: 파란 바탕 위 파란 물건이라 안쪽이 반투명해진 것 → 안쪽 불투명 + 원래 색 (기준 3)
# harden: 원본에 둘레 빛(글로)이 있어 뿌옇게 남은 것 → 경계 알파를 좁혀 빛 걷어내기 (기준 1)
# copy:칸:dy:dx: 같은 모양 짝(빨간 썰매, 겹침 99.5%)의 알파를 옮겨 쓰고 색은 자기 원본에서 — 파란 그늘과 바탕을 색으로 못 가를 때
# pocket: 의자 밑처럼 그늘진 파란 바탕이 물건 안에 남은 것 → 바탕 색 비율(R·G가 B보다 아주 작음)인 곳을 투명으로 (기준 3·4)
FIX = {'sledRed': 'pocket+blue', 'sledBlue': 'copy:3:0:-26', 'giftBoxBlue': 'solid', 'haloStand': 'harden', 'magicBook': 'deglow'}


def touch(rgba, rgb, cell, how):
    r, c = divmod(cell, 3)
    ys, xs = slice(r * 512, (r + 1) * 512), slice(c * 512, (c + 1) * 512)
    C = rgb[ys, xs].astype(np.float32)
    K = chroma.key_color(rgb.astype(np.float32))
    d = np.sqrt(((C - K) ** 2).sum(2))
    A = rgba[ys, xs, 3].astype(np.float32) / 255
    sub = rgba[ys, xs]
    if how.startswith('copy'):
        _, src, dy, dx = how.split(':'); sr, sc = divmod(int(src), 3)
        SA = rgba[sr * 512:(sr + 1) * 512, sc * 512:(sc + 1) * 512, 3]
        A2 = np.roll(np.roll(SA, int(dy), 0), int(dx), 1).astype(np.float32) / 255
        core = ndimage.binary_erosion(A2 > 0.98, iterations=1)
        sub[core, :3] = rgb[ys, xs][core]
        _, (iy, ix) = ndimage.distance_transform_edt(~core, return_indices=True)
        edge = ~core & (A2 > 0)
        sub[edge, :3] = sub[iy, ix][edge, :3]
        rgba[ys, xs, 3] = (A2 * 255).astype(np.uint8)
        return
    if 'pocket' in how:
        # 원본에서 바탕 색 비율인 큰 덩어리(150px 이상)만 → 구멍 채움 → 둘레 3px는 부드럽게, 색은 안쪽 물건 색으로
        r_, g_, b_ = C[..., 0], C[..., 1], C[..., 2]
        m = (b_ > 50) & (r_ < 0.12 * b_) & (g_ < 0.45 * b_) & (A > 0.08)
        if 'blue' in how:   # 파란 곳이 원래 없는 물건(빨간 썰매): 밝게 비친 바탕 조각도
            m |= (A > 0.08) & (b_ > 90) & (b_ > 2.2 * r_) & (b_ > 1.4 * g_)
        lab, n = ndimage.label(m)
        if n:
            sz = ndimage.sum(m, lab, range(1, n + 1))
            m = np.isin(lab, [i + 1 for i, v in enumerate(sz) if v >= (20 if 'blue' in how else 150)])
        m = ndimage.binary_closing(m, iterations=2) & (A > 0.02)
        dist = ndimage.distance_transform_edt(~m)
        A = A * np.clip((dist - 0.5) / 2.5, 0, 1)
        ring = (dist > 0) & (dist < 4) & (A > 0)
        _, (iy, ix) = ndimage.distance_transform_edt(dist < 4, return_indices=True)
        sub[ring, :3] = sub[iy, ix][ring, :3]
        rgba[ys, xs, 3] = (A * 255).astype(np.uint8)
        if how.startswith('pocket'): return
    A = rgba[ys, xs, 3].astype(np.float32) / 255
    if how.startswith('solid'):
        obj = ndimage.binary_opening(d >= 34, iterations=1)
        core = ndimage.binary_erosion(obj, iterations=2)
        sub[core, :3] = rgb[ys, xs][core]
        A = np.where(core & (A > 0), 1.0, np.where(d < 34, 0.0, A))   # 둘러싸인 바탕(리본 고리 속)도 투명
    elif how == 'deglow':
        # 보라 표지가 있는 마법책: 책 몸통(가장 큰 불투명 덩어리)에서 3px 넘게 떨어진 파랑 기운 픽셀(반짝이 둘레 연기·남색 소용돌이)을 지워 노란 별·금빛 줄만 남김
        P = sub[..., :3].astype(np.float32)
        lab, n = ndimage.label(A > 0.97)
        body = lab == (1 + int(np.argmax(ndimage.sum(np.ones_like(A), lab, range(1, n + 1))))) if n else np.zeros_like(A, bool)
        far = ndimage.distance_transform_edt(~body) > 3
        haze = far & (P[..., 2] > P[..., 0] * 0.9) & (P[..., 2] > P[..., 1])   # 노란 별·금빛 줄만 남김
        haze = ndimage.binary_dilation(haze, iterations=1) & far
        A = np.where(haze, 0, A)
        A = ndimage.gaussian_filter(A, 0.5); A[A < 0.05] = 0
    else:
        A = np.minimum(A, np.clip((d - 70) / 110, 0, 1))     # 바탕과 섞인 빛은 걷어냄
        P = sub[..., :3].astype(np.float32)
        lav = (A < 0.97) & (P[..., 2] > P[..., 0]) & (P[..., 2] > P[..., 1])   # 반투명 + 파랑 기운 = 남은 빛
        A = np.where(ndimage.binary_dilation(lav, iterations=1) & (A < 0.97), 0, A)
        A = ndimage.gaussian_filter(A, 0.6)
        A[A < 0.05] = 0
    A = ndimage.gaussian_filter(A, 0.4) if how.startswith('solid') else A
    rgba[ys, xs, 3] = (np.clip(A, 0, 1) * 255).astype(np.uint8)


def run(sheets):
    req = json.load(open(os.path.join(ROOT, 'art-src', 'request-spot-8.3.json'), encoding='utf-8'))
    meta = {s['id']: s for s in req['sheets']}
    sheets = sheets or list(meta)
    os.makedirs(OUT, exist_ok=True)
    rep = {}
    for sh in sheets:
        rgb = np.asarray(Image.open(os.path.join(ROOT, 'art-src', 'spot83', sh + '.png')).convert('RGB'))
        rgba, K = chroma.matte(rgb)
        names = [i['id'] for i in meta[sh]['items']]
        for k, nm in enumerate(names):
            if nm in FIX: touch(rgba, rgb, k, FIX[nm])
        parts = chroma.split_cells(rgba, len(names), 3)
        done = []
        for nm, im in zip(names, parts):
            if im is None: rep[nm] = '없음'; continue
            bb = im.getchannel('A').point(lambda v: 255 if v > 8 else 0).getbbox(); im = im.crop(bb)
            pad = 3; c = Image.new('RGBA', (im.width + pad * 2, im.height + pad * 2), (0, 0, 0, 0)); c.paste(im, (pad, pad)); im = c
            h = 260
            im2 = im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS)
            im2.save(os.path.join(OUT, nm + '.webp'), 'WEBP', quality=92, method=6)
            done.append((nm, im)); rep[nm] = f'{im2.width}x{im2.height}'
        chroma.qa_sheet(sh, done, os.path.join(OUT, f'qa_{sh}.png'))
    return rep


if __name__ == '__main__':
    print(json.dumps(run(sys.argv[1:]), ensure_ascii=False))
