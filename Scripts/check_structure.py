from tree_sitter import Language,Parser
import tree_sitter_swift as sw, pathlib, re
from openstep_parser import OpenStepDecoder
from xml.etree import ElementTree
p=Parser(Language(sw.language()))
files=list(pathlib.Path('.').glob('*/*.swift'))
for f in files:
 t=p.parse(f.read_bytes())
 def walk(n):
  if n.is_error or n.is_missing:print(f,n.start_point,n.end_point,n.text[:70])
  for c in n.children:
   if c.has_error:walk(c)
 walk(t.root_node)
 assert not t.root_node.has_error
proj=pathlib.Path('DPFInsight.xcodeproj')
with (proj/'project.pbxproj').open() as f:d=OpenStepDecoder.ParseFromFile(f)
ob=d['objects']
pr=ob[d['rootObject']]
tid,wid=pr['targets']
widget=ob[wid]
assert widget['name']=='DPFIsland'
assert {ob[ob[j]['fileRef']]['path'] for j in ob[widget['buildPhases'][0]]['files']}=={'Island/Island.swift','Island/DPFAttributes.swift'}
assert ob[ob[tid]['dependencies'][0]]['target']==wid
embed=ob[ob[tid]['buildPhases'][3]]
assert int(embed['dstSubfolderSpec'])==13 and ob[embed['files'][0]]['fileRef']==widget['productReference']
target=ob[tid]
for node in (pr,target):
 assert [ob[i]['name'] for i in ob[node['buildConfigurationList']]['buildConfigurations']]==['Debug','Release','TestIPA']
src=ob[target['buildPhases'][0]]['files']
assert {ob[ob[entry]['fileRef']]['path'] for entry in src}==(set(map(str,files))-{"Island/Island.swift"})|{'Transport/ELM.c','Transport/Signals.c'}
scheme=ElementTree.parse(next(proj.rglob('*.xcscheme')))
assert {el.attrib['BlueprintIdentifier'] for el in scheme.iter('BuildableReference')}=={tid}
def cases(s):return set(re.findall(r'case \.(\w+):',s))
m=cases(pathlib.Path('Core/Diagnostics.swift').read_text().split('var digits')[0])
assert len(m)==44 and cases(pathlib.Path('Core/MonitorModel.swift').read_text())==m
print('Swift syntax:',len(files),'files; project sources, scheme, build configurations verified;',len(m),'demo metrics')
import plistlib,json
langs=pr['knownRegions'][:-1]
assert len(langs)==10
res=ob[target['buildPhases'][2]]['files']
assert len(res)==4
for b in res:
 r=ob[ob[b]['fileRef']]
 if r.get("lastKnownFileType")=="folder.assetcatalog":
  assert (pathlib.Path(r["path"])/"AppIcon.appiconset/Icon.png").is_file();continue
 if 'children' not in r:
  plistlib.loads(pathlib.Path(r['path']).read_bytes());continue
 assert [ob[c]['name'] for c in r['children']]==langs
 keys=None
 for child in r['children']:
  lines=pathlib.Path(ob[child]['path']).read_text().splitlines()
  items={json.loads(k):json.loads(v) for k,v in [line[:-1].split(' = ') for line in lines]}
  assert len(items)==(218 if r['name']=='Localizable.strings' else 2) and all(items.values())
  if not keys:keys=set(items)
  assert set(items)==keys
print('Localization tables, privacy manifest, PBX resources verified')
import yaml,sys,tempfile,shutil,zipfile
from pathlib import Path
w=yaml.load(Path('.github/workflows/iphone.yml').read_text(),Loader=yaml.BaseLoader)
assert list(w['on'])==['workflow_dispatch'] and w['permissions']=={'contents':'read'}
job=w['jobs']['iphone']
assert job['runs-on']=='macos-26' and int(job['timeout-minutes'])<=12
assert job['steps'][2]['with']['archive']=='false'
cs=[ob[i]['buildSettings'] for i in ob[target['buildConfigurationList']]['buildConfigurations']]
assert cs[2]['CODE_SIGNING_ALLOWED']=='NO' and cs[2]['SUPPORTED_PLATFORMS']=='iphoneos'
assert cs[1]['PRODUCT_BUNDLE_IDENTIFIER']!=cs[2]['PRODUCT_BUNDLE_IDENTIFIER']
assert all('CODE_SIGNING_ALLOWED' not in cfg for cfg in cs[:2])
sys.path.insert(0,'Scripts')
from package_ipa import package
with tempfile.TemporaryDirectory() as td:
 app=Path(td)/'DPFInsight.app'
 shutil.copytree('Resources',app)
 binary=app/'DPFInsight'
 binary.write_bytes(b'Non-executable test fixture')
 binary.chmod(0o755)
 output=Path(td)/'layout.zip'
 info={'CFBundleExecutable':'DPFInsight','CFBundlePackageType':'APPL','CFBundleIdentifier':cs[2]['PRODUCT_BUNDLE_IDENTIFIER'],'DTPlatformName':'iphoneos','CFBundleSupportedPlatforms':['iPhoneOS']}
 for k in ['NSLocalNetworkUsageDescription','NSBluetoothAlwaysUsageDescription']:info[k]=cs[2]['INFOPLIST_KEY_'+k]
 info.update(plistlib.loads(Path('App/Info.plist').read_bytes()))
 info['CFBundleVersion']='14'
 widgetPath=app/'PlugIns/DPFIsland.appex'
 widgetPath.mkdir(parents=True)
 widgetInfo=plistlib.loads(Path('Island/Info.plist').read_bytes())
 widgetInfo.update(CFBundleVersion='14',CFBundleIdentifier='pl.dpfinsight.preview.island')
 (widgetPath/'Info.plist').write_bytes(plistlib.dumps(widgetInfo))
 shutil.copy(binary,widgetPath/'DPFIsland')
 (app/'Info.plist').write_bytes(plistlib.dumps(info))
 package(app,output)
 with zipfile.ZipFile(output) as z:assert all(k.startswith('Payload/DPFInsight.app/') for k in z.namelist())
 for key,val in [('DTPlatformName','iphonesimulator'),('CFBundleIdentifier','pl.dpfinsight.mobile'),('NSLocalNetworkUsageDescription','')]:
  (app/'Info.plist').write_bytes(plistlib.dumps(dict(info,**{key:val})))
  try:package(app,output)
  except ValueError:pass
  else:raise AssertionError(key)
print('TestIPA, workflow, synthetic layout and rejection tests passed')
root=Path("App/DPFInsightApp.swift").read_text()
assert root.count(".tabItem")==4
assert "DiagnosticsHome(selected:$metric, panel:$panel)" in root
assert "ParametersView(selected:$selected)" in Path("Views/LivePanel.swift").read_text()
assert "case .garage:" not in root
for node in (target,widget):
 for i in ob[node['buildConfigurationList']]['buildConfigurations']:
  cfg=ob[i]['buildSettings']
  assert str(cfg['MARKETING_VERSION'])=='0.10.0' and str(cfg['CURRENT_PROJECT_VERSION'])=='14'
print('Version 0.10.0 (14), extension and four tabs OK')
