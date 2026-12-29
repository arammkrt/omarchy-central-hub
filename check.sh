#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

omarchy plugin validate .

qmlformat=${QMLFORMAT:-/usr/lib/qt6/bin/qmlformat}
shopt -s globstar
for file in **/*.qml; do
    "$qmlformat" "$file" >/dev/null
done

QT_QPA_PLATFORM=offscreen "${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}" -input tests

luac -p super-key.lua

python3 -m json.tool manifest.json >/dev/null
for file in i18n/*.json; do
    python3 -m json.tool "$file" >/dev/null
done

printf 'Omarchy Central Hub checks passed.\n'
