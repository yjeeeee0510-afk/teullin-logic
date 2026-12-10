"""8.3 틀린그림 추가 그림 넣기 (A-062·D-031).

먼저: python3 tools/matting/spot83.py   (물건 60개 누끼 → tools/matting/out83/)
- 물건 → img/sprites/<이름>.webp
- 배경 BG30~35 (art-src/spot83) → img/scenes/<이름>2.jpg (800×600, 틀린그림·퍼즐 장면)
- sw.js CORE에 새 파일 추가
"""
import os, glob, json, shutil, re, sys
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_new import cover

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
P = lambda *a: os.path.join(ROOT, *a)
OUT = P('tools', 'matting', 'out83')
BGS = {30: 'flowerhill2', 31: 'beach2', 32: 'snowmount2', 33: 'nightsky2', 34: 'skyisland2', 35: 'heaven2'}


def main():
    req = json.load(open(P('art-src', 'request-spot-8.3.json'), encoding='utf-8'))
    names = [i['id'] for s in req['sheets'] for i in s['items']]
    files = []
    for n in names:
        shutil.copy(os.path.join(OUT, n + '.webp'), P('img', 'sprites', n + '.webp'))
        files.append(f'img/sprites/{n}.webp')
    for k, nm in BGS.items():
        cover(Image.open(P('art-src', 'spot83', f'BG{k}.png')).convert('RGB'), 800, 600, 0.5).save(P('img', 'scenes', nm + '.jpg'), quality=90)
        files.append(f'img/scenes/{nm}.jpg')
    sw = open(P('sw.js'), encoding='utf-8').read()
    add = [f for f in files if f"'{f}'" not in sw]
    if add:
        sw = sw.replace('const CORE=[\n', 'const CORE=[\n' + ''.join(f"  '{f}',\n" for f in add), 1)
        open(P('sw.js'), 'w', encoding='utf-8').write(sw)
    print(len(names), 'sprites,', len(BGS), 'scenes,', len(add), 'added to sw.js')


if __name__ == '__main__':
    main()
