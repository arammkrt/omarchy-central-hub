#!/usr/bin/env bash
# Optional slower comparison with the published 1.0.4 solver. Run in a full checkout.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

cp layout/PreviewLayout.qml "$work/"
# Bring only the old placement functions into the test. No desktop session needed.
{
    cat <<'QML'
import QtQuick

Item {
    property var geometry: ({})
    property var layoutScreen: ({width: 1920, height: 1080})
    PreviewLayout {
        id: current
        rows: []
        geometry: ({})
        fixed: false
        screenAspect: 1920 / 1080
        width: 1400
        height: 800
        gap: 24
        caption: 46
    }
QML
    git show 3af8e0baaa73b0c3a67cc4c9102741faaa0332df:Overview.qml |
        sed -n '/^    function spreadWindows(/,/^    }$/p; /^    function layoutSlots(/,/^    }$/p'
    cat <<'QML'
    function check(widths, w, h, gap, caption) {
        const sizes = {}
        const rows = widths.map((width, i) => {
            const address = "id" + i
            sizes[address] = {width: width, height: 1000}
            return {address: address}
        })
        geometry = sizes
        current.rows = []
        current.width = w
        current.height = h
        current.gap = gap
        current.caption = caption
        current.geometry = sizes
        current.rows = rows
        for (const fixed of [false, true]) {
            current.fixed = fixed
            const expected = (fixed ? layoutSlots : spreadWindows)(rows, w, h, gap, caption)
            if (JSON.stringify(expected) !== JSON.stringify(current.spots))
                throw new Error(JSON.stringify({fixed, widths, w, h, gap, caption, expected, actual: current.spots}))
        }
    }

    function run() {
        const mixed = [1800, 1100, 960, 1420, 1920, 670, 1200, 800]
        for (const n of [8, 16, 24, 32, 48, 64, 80, 100]) {
            const widths = []
            for (let i = 0; i < n; i++) widths.push(mixed[(i * 5 + 1) % mixed.length])
            check(widths, 1400, 800, 24, 46)
        }
        let seed = 43245
        function random() {
            seed = seed * 16807 % 2147483647
            return seed / 2147483647
        }
        for (let i = 0; i < 500; i++) {
            const widths = []
            const count = Math.floor(random() * 34)
            for (let j = 0; j < count; j++)
                widths.push(i % 3 === 0 ? 1920 : Math.floor(200 + random() * 4000))
            check(widths, Math.round(random() * 2300), Math.round(random() * 1600),
                  i % 2 ? 24 : 30, i % 2 ? 46 : 57)
        }
    }

    Component.onCompleted: Qt.callLater(function() {
        try {
            run()
            console.log("All 508 layouts matched 1.0.4 in both sizing modes.")
            Qt.quit()
        } catch (error) {
            console.error(error)
            Qt.exit(1)
        }
    })
}
QML
} > "$work/Compare.qml"

QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 "${QML:-/usr/lib/qt6/bin/qml}" "$work/Compare.qml"
