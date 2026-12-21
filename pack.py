from pathlib import Path
import zipfile
root=Path(__file__).resolve().parent
w=root/'web'
out=root/'build'
out.mkdir(exist_ok=True)
html=(w/'index.html').read_text(encoding='utf-8')
for css in w.glob('*.css'):
    html=html.replace(f'<link rel="stylesheet" href="{css.name}">','<style>'+css.read_text(encoding='utf-8')+'</style>')
with zipfile.ZipFile(out/'RaidMatrix-H5.zip','w',zipfile.ZIP_DEFLATED) as z:
    for src in sorted(w.iterdir()):
        if src.suffix not in ('.js','.css','.html'):continue
        z.write(src,'web/'+src.name)
        if src.suffix=='.js':
            html=html.replace('<script src="'+src.name+'"></script>','<script>'+src.read_text(encoding='utf-8')+'</script>')
assert '<script src=' not in html
(out/'RaidMatrix.html').write_bytes(html.encode('utf-8'))
if (out/'itch'/'cover.png').exists():
    with zipfile.ZipFile(out/'Scoot-Over-Heroes-press-kit.zip','w',zipfile.ZIP_DEFLATED) as z:
        for item in sorted((out/'itch').iterdir()):
            if item.suffix in ('.png','.gif'):z.write(item,item.name)
        z.write(root/'ITCH.md','ITCH.md')
with zipfile.ZipFile(out/'Scoot-Over-Heroes-itch.zip','w',zipfile.ZIP_DEFLATED) as z:
    z.writestr('index.html',html)
with zipfile.ZipFile(out/'RaidMatrix-source.zip','w',zipfile.ZIP_DEFLATED) as z:
    for item in [*w.iterdir(),*(root/'tools').glob('*.*'),*(root/'tests').glob('*.cjs'),root/'README.md',root/'HANDOFF.md',root/'AUDIO.md',root/'ITCH.md',Path(__file__).resolve(),root/'.gitignore']:
        if item.is_file():z.write(item,'RaidMatrixH5/'+item.relative_to(root).as_posix())