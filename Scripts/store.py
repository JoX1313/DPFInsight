"""Generate offline and web copies from one source. No network or publishing."""
from pathlib import Path
import json,sys,html,plistlib,re
from urllib.parse import urlparse
root=Path(__file__).resolve().parents[1]
store=root/'Store'
cfg=json.loads((store/'settings.json').read_text())
policy=json.loads((store/'policy.json').read_text())
check='--check' in sys.argv
problems=[k for k in ['PublisherName','SupportEmail','SupportURL','PrivacyURL','ProviderPL','ProviderEN'] if not cfg.get(k,'').strip()]
for key in ('PrivacyURL','SupportURL'):
 u=urlparse(cfg[key])
 if u.scheme!='https' or not u.hostname or 'example.' in u.hostname:problems.append(key)
if cfg['PrivacyURL']==cfg['SupportURL']: problems.append('distinct URLs')
if not re.fullmatch(r'[\w.+-]+@[\w.-]+\.[a-zA-Z]{2,}',cfg['SupportEmail']): problems.append('SupportEmail')
if cfg['ProviderPL'] and cfg['ProviderEN']:policy.append(['Dostawcy i transfery',cfg['ProviderPL'],'Providers and transfers',cfg['ProviderEN']])
p=root/'App/Info.plist'
info=plistlib.loads(p.read_bytes())
info.update({k:v for k,v in cfg.items() if not k.startswith('Provider')})
info['DPFPolicy']=policy
def emit(p,content):
 if check:
  if not p.exists() or p.read_bytes()!=content: problems.append('regenerate '+p.name)
 else: p.write_bytes(content)
emit(p,plistlib.dumps(info,sort_keys=False))
esc=html.escape
css='body{margin:auto;padding:5vw;max-width:680px;background:#111316;color:#f6f5f2;font:17px/1.6 system-ui}a,b{color:#ffbd53}h2{font-size:1.15em;margin-top:2em}h1{line-height:1.2}nav{display:flex;gap:1em;flex-wrap:wrap}'
base='<!doctype html><html lang="pl"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>DPF Insight</title><style>'+css+'</style><body><nav><b>DPF Insight</b><a href="index.html">Pomoc / Support</a><a href="privacy.html">Prywatność / Privacy</a><a href="#en">English</a></nav>'
if problems:base+='<p>Wersja robocza • Draft</p>'
mail=esc(cfg['SupportEmail'])
contact='<p>'+esc(cfg['PublisherName'])+' '+('<a href="mailto:'+mail+'">'+mail+'</a>' if mail else '')+'</p>'
support=[['Jak zacząć?','Na postoju podłącz adapter do gniazda OBD2, włącz zapłon i wybierz adapter w aplikacji. Bez auta wybierz Uruchom demo.','Getting started','Park, connect the adapter, turn on ignition and select the adapter in the app. Choose Demo without hardware.'],['Jakie urządzenia?','Odczyty DPF dotyczą wybranych diesli VAG. Sprawdzano vLinker MC+. Inne adaptery ELM327 BLE i Wi-Fi mogą działać. Zgodność zależy od sterownika i adaptera.','Compatibility','DPF readings cover selected VAG diesels. vLinker MC+ has been tested. Other ELM327 BLE and Wi-Fi adapters may work. Support varies by vehicle and adapter.'],['Brak wyniku','Sprawdź połączenie, uprawnienia i zapłon. Zamknij inne aplikacje OBD. W Diagnostyce otwórz Parametry, włącz Pokaż niedostępne i dotknij nazwy. Brak odpowiedzi nie potwierdza braku usterek.','No result','Check permissions, connection and ignition. Close other OBD apps. Show unavailable values in Diagnostics → Parameters and tap the name. No response does not imply no faults.'],['Kontakt','Napisz do nas, podając wersję aplikacji, model adaptera i opis problemu. Pomiń VIN.','Contact','Send the app version, adapter model and a description. Omit the VIN.']]
for path,rows,pl,en in [('index.html',support,'Pomoc i wsparcie','Help and support'),('privacy.html',policy,'Polityka prywatności','Privacy policy')]:
 doc=base
 for i,title,lang in [(0,pl,'pl'),(2,en,'en')]:
  doc+=f'<section id="{lang}" lang="{lang}"><h1>{title}</h1>'+contact
  for row in rows:doc+='<h2>'+esc(row[i])+'</h2><p>'+esc(row[i+1])+'</p>'
  doc+='</section>'
 emit(store/'site'/path,(doc+'</body></html>').encode())
if problems:
 print('Store draft:',', '.join(dict.fromkeys(problems)))
 if check:sys.exit(1)
else: print('Store fields and generated copies OK. Verify public URLs manually.')
