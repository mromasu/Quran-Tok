"""Builds the app's assets from the website's files. Run from anywhere: python3 tool/assets.py <website folder> <app folder>"""
import json, re, sys, pathlib
web, app = map(pathlib.Path, sys.argv[1:3]); out = app / 'assets'; out.mkdir(exist_ok=True)
dump = lambda n, d: (out / n).write_text(json.dumps(d, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
load = lambda p: json.loads((web / p).read_text(encoding='utf-8'))
dump('text.json', {str(s): load(f't/{s}.json') for s in range(1, 115)})
for l in ('ru', 'kk'):
    d = {}
    for i in range(8): d.update(load(f'l/{l}-{i}.json'))
    dump(l + '.json', d)
for n in ('surahs', 'audio', 'feed'): dump(n + '.json', load(n + '.json'))
(out / 'hafs.ttf').write_bytes((web / 'hafs.ttf').read_bytes())
html = (web / 'index.html').read_text(encoding='utf-8')
def group(i):
    a = html.index(f'<g id="{i}">'); depth = 0
    for m in re.finditer(r'<g\b|</g>', html[a:]):
        depth += 1 if m[0] == '<g' else -1
        if not depth: return html[a:a + m.end()]
q = lambda s: "'" + s + "'"
o = ['// Made by tool/assets.py from the website: the outlines of the hills and palms.', 'typedef Shape = (String kind, String path);']
for name, i in (('mountains', 'mk'), ('oasis', 'md')):
    g = group(i); o.append(f'const {name} = <Shape>[')
    for m in re.finditer(r'<path class="(\w+)" d="([^"]+)"', g): o.append(f'  ({q(m[1])}, {q(m[2])}),')
    o.append('];')
    if i == 'md':
        o.append('const palmsBeforeNear = <(double, double, double)>[')
        for m in re.finditer(r'<use href="#pm" transform="translate\(([\d.]+) ([\d.]+)\) scale\(([\d.]+)\)"', g): o.append(f'  ({m[1]}, {m[2]}, {m[3]}),')
        o.append('];'); print('order:', re.findall(r'class="(\w+)"', g))
o.append('const palm = <String>[' + ', '.join(q(x) for x in re.findall(r' d="([^"]+)"', group('pm'))) + '];')
(app / 'lib/hills.dart').write_text('\n'.join(o) + '\n')
