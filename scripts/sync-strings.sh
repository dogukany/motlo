#!/bin/zsh
#
# Koddaki metinleri String Catalog'lara eşitler ve eksik çeviri varsa hata verir.
#
# Xcode arayüzünde build alınınca kataloglar kendiliğinden eşitlenir; komut
# satırı build'leri eşitlemez. Bu betik ikisini aynı sonuca getirir: derleyicinin
# ürettiği .stringsdata dosyalarını `xcstringstool sync` ile kataloğa işler.
#
# Desteklenen diller projenin knownRegions listesinden okunur (en ve Base hariç).
#
set -euo pipefail
cd "$(dirname "$0")/.."

derived="build/strings"
xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$derived" -quiet build

sync_catalog() {
    local catalog=$1 target=$2
    local files=(${(f)"$(find "$derived/Build/Intermediates.noindex" -path "*/$target.build/*" -name '*.stringsdata')"})
    xcrun xcstringstool sync "$catalog" --stringsdata $files
}
sync_catalog motlo/Localizable.xcstrings motlo
sync_catalog MotloKit/Sources/MotloDomain/Localizable.xcstrings MotloDomain

languages=(${(f)"$(sed -n '/knownRegions = (/,/);/p' motlo.xcodeproj/project.pbxproj \
    | grep -vE 'knownRegions|\);' | tr -d '\t ,' | grep -vxE 'en|Base')"})

python3 - "${languages[@]}" <<'PY'
import json, sys

languages = sys.argv[1:]
catalogs = ["motlo/Localizable.xcstrings", "MotloKit/Sources/MotloDomain/Localizable.xcstrings"]
missing, stale = [], []
for path in catalogs:
    for key, entry in json.load(open(path))["strings"].items():
        if entry.get("shouldTranslate") is False:
            continue
        if entry.get("extractionState") == "stale":
            stale.append(f"{path}: {key!r}")
            continue
        for lang in languages:
            unit = entry.get("localizations", {}).get(lang, {}).get("stringUnit", {})
            if unit.get("state") != "translated" or not unit.get("value"):
                missing.append(f"{path}: {key!r} [{lang}]")

for line in stale:
    print(f"warning: no longer used in code: {line}")
if missing:
    print("error: missing translations:")
    print("\n".join(f"  {line}" for line in missing))
    sys.exit(1)
print(f"strings: in sync, translated into {', '.join(languages) or 'no extra languages'}")
PY
