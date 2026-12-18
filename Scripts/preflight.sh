#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 Scripts/store.py --check
python3 - <<'PY'
import json,urllib.request,pathlib
cfg=json.loads(pathlib.Path("Store/settings.json").read_text())
for key,file in [('SupportURL','index.html'),('PrivacyURL','privacy.html')]:
    with urllib.request.urlopen(cfg[key],timeout=15) as page:
        expected=(pathlib.Path("Store/site")/file).read_bytes()
        if page.status!=200 or not page.url.startswith('https://') or page.read(len(expected)+1)!=expected:
            raise SystemExit('Check hosted HTML for '+key+' against Store/site/'+file)
        print(key,'OK')
PY
bash Scripts/build.sh
xcodebuild -project DPFInsight.xcodeproj -scheme DPFInsight -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
echo "Unsigned Release check complete. Sign and validate an Archive separately."
