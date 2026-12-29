import QtQml

QtObject {
    required property var rows
    required property var geometry
    required property bool fixed
    required property real screenAspect
    required property real width
    required property real height
    required property real gap
    required property real caption

    // A title change replaces the rows, and a focus change replaces geometry.
    // Only publish a new layout input when a slot can actually change.
    readonly property var projection: {
        const addresses = []
        const shapes = []
        for (const row of rows) {
            addresses.push(row.address)
            if (fixed) continue
            const size = geometry[row.address]
            const aspect = size ? size.width / Math.max(1, size.height) : screenAspect
            // Give narrow windows enough space for a readable title.
            shapes.push(Math.max(0.6, Math.min(3.5, aspect)))
        }
        return {addresses: addresses, shapes: shapes, fixed: fixed, aspect: fixed ? screenAspect : 0}
    }
    property var input: null
    onProjectionChanged: {
        if (input && input.fixed === projection.fixed && input.aspect === projection.aspect &&
            input.addresses.length === projection.addresses.length &&
            input.addresses.every((address, i) => address === projection.addresses[i] &&
                input.shapes[i] === projection.shapes[i])) return
        input = projection
    }

    readonly property var spots: !input || !input.addresses.length ? ({})
        : input.fixed ? layoutSlots(input.addresses, input.aspect, width, height, gap, caption)
                      : spreadWindows(input.addresses, input.shapes, width, height, gap, caption)

    // Rows like a photo wall: windows in a row share one height, and either
    // every row is equally wide or, when that would leave the windows much
    // smaller, every row is equally tall and centered. The order never changes.
    function spreadWindows(addresses, shapes, width, height, gap, caption) {
        const count = addresses.length
        const sums = [0]
        for (const shape of shapes) sums.push(sums[sums.length - 1] + shape)
        let best = null
        // For a fixed prefix and number of rows, the sum of row shapes
        // is constant. Subtracting an ideal shape before squaring adds the
        // same offset to every split. Use squared sums to share the best
        // prefix splits across all candidate row counts.
        let cuts = [{cost: 0}]
        for (let lines = 1; lines <= count; lines++) {
            const room = height - lines * caption - (lines - 1) * gap
            if (room <= 0) break
            const next = []
            for (let end = lines; end <= count; end++) {
                let cost = Infinity
                let start = -1
                for (let i = lines - 1; i < end; i++) {
                    if (!cuts[i]) continue
                    const shape = sums[end] - sums[i]
                    const candidate = cuts[i].cost + shape * shape
                    // On a tie, the fuller row goes on top.
                    if (candidate < cost + 0.0001) {
                        cost = candidate
                        start = i
                    }
                }
                next[end] = {cost: cost, start: start, before: cuts[start]}
            }
            cuts = next
            const split = []
            for (let cut = cuts[count], end = count; cut && cut.before; end = cut.start, cut = cut.before)
                split.unshift({start: cut.start, gaps: (end - cut.start - 1) * gap, end: end,
                               shape: sums[end] - sums[cut.start]})
            const block = Math.min(width, (room + split.reduce((sum, row) => sum + row.gaps / row.shape, 0)) /
                split.reduce((sum, row) => sum + 1 / row.shape, 0))
            const level = Math.min(room / lines, ...split.map(row => (width - row.gaps) / row.shape))
            for (const heights of [split.map(row => (block - row.gaps) / row.shape), split.map(() => level)]) {
                const low = Math.min(...heights)
                if (!(low > 0)) continue
                // Typical preview size, less for uneven heights or ragged edges.
                // A short last row reads as natural, a short one above it as a hole.
                const widths = split.map((row, index) => row.shape * heights[index] + row.gaps)
                let size = 0
                split.forEach((row, index) => {
                    for (let item = row.start; item < row.end; item++)
                        size += Math.log(heights[index] * Math.sqrt(shapes[item])) / count
                })
                const widest = Math.max(...widths)
                const edges = Math.min(widest, ...widths.slice(0, -1)) / widest * (1 + widths[lines - 1] / widest) / 2
                const score = Math.exp(size) * Math.sqrt(low / Math.max(...heights)) * edges
                if (!best || score > best.score) best = {score: score, split: split, heights: heights, widths: widths}
            }
        }
        const placed = {}
        if (!best) return placed
        const lines = best.split.length
        let top = (height - best.heights.reduce((sum, value) => sum + value, 0) - lines * caption - (lines - 1) * gap) / 2
        best.split.forEach((row, index) => {
            const tall = best.heights[index]
            let left = (width - best.widths[index]) / 2
            for (let item = row.start; item < row.end; item++) {
                const wide = shapes[item] * tall
                placed[addresses[item]] = {x: left, y: top, width: wide, height: tall, row: index}
                left += wide + gap
            }
            top += tall + caption + gap
        })
        return placed
    }
    // Equal slots in rows and columns, using the column count that shows a
    // full-screen window largest. Only the number of windows changes the slots.
    function layoutSlots(addresses, aspect, width, height, gap, caption) {
        let best = null
        for (let columns = 1; columns <= addresses.length; columns++) {
            const lines = Math.ceil(addresses.length / columns)
            const slotWidth = (width - (columns - 1) * gap) / columns
            const slotHeight = Math.min(slotWidth / aspect, (height - (lines - 1) * gap) / lines - caption)
            const shown = Math.min(slotWidth, slotHeight * aspect)
            if (shown > 0 && (!best || shown > best.shown))
                best = {shown: shown, columns: columns, lines: lines, width: slotWidth, height: slotHeight}
        }
        const placed = {}
        if (!best) return placed
        const top = (height - best.lines * (best.height + caption) - (best.lines - 1) * gap) / 2
        addresses.forEach((address, index) => {
            const line = Math.floor(index / best.columns)
            placed[address] = {
                x: index % best.columns * (best.width + gap), y: top + line * (best.height + caption + gap),
                width: best.width, height: best.height, row: line
            }
        })
        return placed
    }
}
