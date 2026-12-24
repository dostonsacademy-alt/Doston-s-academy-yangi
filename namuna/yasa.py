"""Namuna papkasini yasaydi: saytning haqiqiy fayllari + soxta ma'lumot. python3 namuna/yasa.py <chiqish>"""
import sys,os,shutil,re
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); O=sys.argv[1]; shutil.rmtree(O,ignore_errors=True)
for d in('js','css','img/bayram'): os.makedirs(f'{O}/{d}')
for f in('api','ui','bayram','app','sahifa1','sahifa2','mini'): shutil.copy(f'{R}/js/{f}.js',f'{O}/js/')
m=open(f'{O}/js/mini.js').read(); open(f'{O}/js/mini.js','w').write(m.replace('../img/','img/'))
for f in('app','mini','bayram'): shutil.copy(f'{R}/css/{f}.css',f'{O}/css/')
for f in('logo.png','belgi.png'): shutil.copy(f'{R}/img/{f}',f'{O}/img/')
for f in os.listdir(f'{R}/img/bayram'): shutil.copy(f'{R}/img/bayram/{f}',f'{O}/img/bayram/')
for f in('soxta.js','panel.js','namuna.css')+(('sinov.html',) if len(sys.argv)>2 else ()): shutil.copy(f'{R}/namuna/{f}',O)
F='<link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700;800&display=swap" rel="stylesheet">'
bosh=lambda t,css:f'<!doctype html>\n<html lang="uz"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>{t}</title>\n<meta name="claude:search" content="Doston Academy boshqaruv saytidagi bayram bezaklarining namunasi. Pastdagi paneldan bayram, payt va kim ko‘rayotgani tanlanadi. Ma’lumotlar o‘ylab topilgan.">\n{F}'+''.join(f'<link rel="stylesheet" href="{c}">' for c in css)+'</head><body>\n'
S=lambda *a:''.join(f'<script src="{x}"></script>\n' for x in a)
open(f'{O}/index.html','w').write(bosh("Bayram bezaklari (namuna)",['css/app.css','css/bayram.css','namuna.css'])+S('soxta.js','js/api.js','js/ui.js','js/bayram.js','js/app.js','js/sahifa1.js','js/sahifa2.js','panel.js')+'</body></html>\n')
OTA='''<script>window.DA_MINI=true</script>\n'''
P='''<script>(function(){const h=location.hash.slice(1).split("-"),D={yangiyil:[[2026,12,24],[2027,1,1]],vatan:[[2027,1,11],[2027,1,14]],ayollar:[[2027,3,3],[2027,3,8]],navroz:[[2027,3,16],[2027,3,21]],xotira:[[2027,5,4],[2027,5,9]],mustaqil:[[2027,8,27],[2027,9,1]],ustoz:[[2027,9,26],[2027,10,1]],konst:[[2027,12,3],[2027,12,8]],oddiy:[[2027,2,10],[2027,2,10]]}[h[0]]||[[2026,12,24]];const d=D[h[1]==="kuni"?1:0]||D[0];NAMUNA.ot(d[0],d[1],d[2],9,20);try{history.replaceState(null,"",location.pathname+location.search)}catch(e){}})()</script>\n'''
open(f'{O}/ota.html','w').write(bosh("Ota-ona bo'limi (namuna)",['css/app.css','css/mini.css','css/bayram.css'])+OTA+S('soxta.js')+P+S('js/api.js','js/ui.js','js/bayram.js','js/app.js','js/sahifa1.js','js/sahifa2.js','js/mini.js')+'</body></html>\n')
print(sum(os.path.getsize(os.path.join(a,f)) for a,_,c in os.walk(O) for f in c)//1024,'KB')
