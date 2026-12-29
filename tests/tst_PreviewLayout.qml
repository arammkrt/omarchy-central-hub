import QtQuick
import QtTest
import "../layout" as Layout

TestCase {
    name: "PreviewLayout"

    Layout.PreviewLayout {
        id: layout
        rows: []
        geometry: ({})
        fixed: false
        screenAspect: 16 / 9
        width: 1400
        height: 800
        gap: 24
        caption: 46
    }

    SignalSpy { id: changes; target: layout; signalName: "spotsChanged" }

    function init() {
        layout.rows = []
        layout.geometry = {}
        layout.fixed = false
        layout.screenAspect = 16 / 9
        layout.width = 1400
        layout.height = 800
        layout.gap = 24
        layout.caption = 46
    }

    function populate(aspects) {
        const sizes = {}
        const rows = aspects.map((aspect, i) => {
            const address = "w" + i
            sizes[address] = {width: aspect * 1000, height: 1000}
            return {address: address}
        })
        layout.geometry = sizes
        layout.rows = rows
        changes.clear()
    }

    // Placements from 1.0.4, including both row sizing strategies.
    function test_equalHeightsAndFullerRowFirst() {
        populate([1, 1, 1, 1, 1])
        compare(layout.spots, {
            w0: {x: 163, y: 0, width: 342, height: 342, row: 0},
            w1: {x: 529, y: 0, width: 342, height: 342, row: 0},
            w2: {x: 895, y: 0, width: 342, height: 342, row: 0},
            w3: {x: 346, y: 412, width: 342, height: 342, row: 1},
            w4: {x: 712, y: 412, width: 342, height: 342, row: 1}
        })
    }

    function test_equalWidthsAndClampedShapes() {
        populate([1.6, 1.8, 0.8, 0.2, 1.4, 5, 1])
        const spots = layout.spots
        compare(layout.rows.map(row => spots[row.address].row), [0, 0, 0, 0, 1, 1, 1])
        fuzzyCompare(spots.w0.height, 276.666667, 0.00001)
        fuzzyCompare(spots.w4.height, 229.152542, 0.00001)
        fuzzyCompare(spots.w3.x + spots.w3.width, 1400, 0.00001)
        fuzzyCompare(spots.w6.x + spots.w6.width, 1400, 0.00001)
        fuzzyCompare(spots.w3.width / spots.w3.height, 0.6, 0.00001)
        fuzzyCompare(spots.w5.width / spots.w5.height, 3.5, 0.00001)
    }

    function test_metadataDoesNotRelayout() {
        populate([1, 2])
        layout.rows = [{address: "w0", name: "Building 10%"}, {address: "w1", ws: 2}]
        layout.geometry = {
            w0: {width: 1000, height: 1000, x: 42, y: 100, recency: 4},
            w1: {width: 800, height: 400, recency: 0}
        }
        compare(changes.count, 0)
        layout.geometry = {w0: {width: 1200, height: 1000}, w1: layout.geometry.w1}
        compare(changes.count, 1)
        fuzzyCompare(layout.spots.w0.width / layout.spots.w0.height, 1.2, 0.00001)
    }

    function test_membershipAndOrder() {
        populate([1, 1])
        layout.rows = layout.rows.slice().reverse()
        verify(layout.spots.w1.x < layout.spots.w0.x)
        layout.rows = [{address: "w0"}, {address: "w2"}]
        verify(!layout.spots.w1 && !!layout.spots.w2)
        layout.rows = []
        compare(layout.spots, {})
    }

    function test_missingGeometryAndAvailableSpace() {
        layout.rows = [{address: "w0"}]
        fuzzyCompare(layout.spots.w0.width / layout.spots.w0.height, 16 / 9, 0.00001)
        layout.screenAspect = 1
        compare(layout.spots.w0.width, 754)
        layout.height = layout.caption
        compare(layout.spots, {})
        layout.height++
        compare(layout.spots.w0.height, 1)
        layout.height = 800
        layout.width = 500
        compare(layout.spots.w0.width, 500)
    }

    function test_fixedGrid() {
        populate([1, 2, 1, 1.5, 1])
        layout.fixed = true
        changes.clear()
        layout.geometry = {}
        compare(changes.count, 0)
        fuzzyCompare(layout.spots.w0.height, 253.5, 0.00001)
        compare(layout.spots.w3.row, 1)
        layout.screenAspect = 1
        compare(layout.spots.w0.height, 342)
        compare(layout.spots.w0.x, 0)
        layout.fixed = false
        compare(layout.spots.w0.x, 163)
    }
}
