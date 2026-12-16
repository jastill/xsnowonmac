import AppKit

struct Flake {
    var x: CGFloat, y: CGFloat
    var vx: CGFloat, vy: CGFloat
    var size: CGFloat
    var kind: Int
    var phase: CGFloat, wobble: CGFloat, wobbleSpeed: CGFloat
    var windFactor: CGFloat
}

/// A lump of snow falling off a window that was moved or closed.
struct Clump {
    var x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat, size: CGFloat
    /// Blown away by the wind: floats off the side of the screen instead of landing.
    var blown = false
}

struct Sparkle {
    var x: CGFloat, y: CGFloat, age: CGFloat
}

struct Tree {
    /// Height as a fraction of the screen height, before the tree size setting.
    var x: CGFloat, height: CGFloat, variant: Int
}

struct SantaFlight {
    var active = false
    var x: CGFloat = 0
    var baseY: CGFloat = 0
    var dir: CGFloat = 1
    var speed: CGFloat = 160
    var scale: CGFloat = 1
    var nextStart: Double = 10
}

/// Snow resting on the top edge of another app's window.
final class Ledge {
    let windowID: Int
    let rect: CGRect // view coordinates, at the time the snow started to settle
    var heights: [CGFloat]

    init(windowID: Int, rect: CGRect) {
        self.windowID = windowID
        self.rect = rect
        heights = Array(repeating: 0, count: max(1, Int(rect.width / SnowView.column)))
    }

    func index(atX x: CGFloat) -> Int { Int((x - rect.minX) / SnowView.column) }

    func height(atX x: CGFloat) -> CGFloat {
        let i = index(atX: x)
        return heights.indices.contains(i) ? heights[i] : 0
    }
}

/// One full-screen, transparent, click-through view per display. It runs
/// the snow simulation for that display and draws everything.
final class SnowView: NSView {
    static let column: CGFloat = 2

    /// This screen's frame in global Quartz coordinates (top-left origin).
    let screenCGFrame: CGRect

    private var flakes: [Flake] = []
    private var clumps: [Clump] = []
    private var sparkles: [Sparkle] = []
    private var ground: [CGFloat]
    private var ledges: [Int: Ledge] = [:]
    private var windows: [TrackedWindow] = [] // view coordinates, front to back
    private var trees: [Tree] = []
    private var santa = SantaFlight()
    private var time: Double = 0

    init(frame: NSRect, screenCGFrame: CGRect) {
        self.screenCGFrame = screenCGFrame
        ground = Array(repeating: 0, count: Int(frame.width / SnowView.column) + 2)
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        layer?.drawsAsynchronously = true
        placeTrees()
        let target = Settings.shared.bool(.snowing) ? targetFlakeCount : 0
        for _ in 0..<target {
            flakes.append(makeFlake(y: CGFloat.random(in: -20...max(0, frame.height))))
        }
        santa.nextStart = Double.random(in: 4...15)
    }

    private func scheduleNextSanta() {
        let minutes = Double(Settings.shared.number(.santaMinutes))
        santa.nextStart = time + minutes * 60 * Double.random(in: 0.6...1.4)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private var targetFlakeCount: Int {
        Int(bounds.width * bounds.height / 1_000_000 * Settings.shared.intensity.flakesPerMegapoint)
    }

    private func makeFlake(y: CGFloat) -> Flake {
        let r = CGFloat.random(in: 0...1)
        let base = 2 + r * r * 8 // mostly small flakes, a few big ones
        let size = base * Settings.shared.number(.flakeSize)
        return Flake(
            x: CGFloat.random(in: -20...(bounds.width + 20)),
            y: y,
            vx: 0,
            vy: 25 + base * 7 + CGFloat.random(in: -8...8),
            size: size,
            kind: Art.flakeKind(for: size),
            phase: CGFloat.random(in: 0...(2 * .pi)),
            wobble: CGFloat.random(in: 5...20),
            wobbleSpeed: CGFloat.random(in: 0.8...2.2),
            windFactor: 0.5 + base / 10 * 0.7
        )
    }

    private func placeTrees() {
        let w = bounds.width
        let count = max(2, Int(w / 380))
        let slot = w / CGFloat(count)
        trees = (0..<count).map { i in
            Tree(x: slot * (CGFloat(i) + CGFloat.random(in: 0.2...0.8)),
                 height: CGFloat.random(in: 0.08...0.16),
                 variant: Int.random(in: 0..<3))
        }.sorted { $0.height > $1.height }
    }

    private func groundIndex(_ x: CGFloat) -> Int {
        min(ground.count - 1, max(0, Int(x / SnowView.column)))
    }

    // MARK: - Simulation

    func step(dt: CGFloat, wind: CGFloat) {
        time += Double(dt)
        let settings = Settings.shared
        let w = bounds.width, h = bounds.height
        let target = settings.bool(.snowing) ? targetFlakeCount : 0
        let windowSnow = settings.bool(.windowSnow) && !settings.bool(.desktopMode)
        let groundSnow = settings.bool(.groundSnow)
        let groundMax = groundMaxHeight
        let ledgeMax = settings.number(.windowDepth)
        let fallSpeed = settings.number(.fallSpeed)

        // Let more snow in gradually, rather than all at once.
        if flakes.count < target {
            let add = min(target - flakes.count, max(2, target / 40))
            for _ in 0..<add { flakes.append(makeFlake(y: -CGFloat.random(in: 5...60))) }
        }
        var excess = flakes.count - target

        var keep = 0
        for i in 0..<flakes.count {
            var f = flakes[i]
            let prevY = f.y
            f.phase += f.wobbleSpeed * dt
            f.vx += (wind * f.windFactor - f.vx) * min(1, dt * 1.5)
            f.x += (f.vx + sin(f.phase) * f.wobble) * dt
            f.y += f.vy * fallSpeed * dt
            if f.x < -20 { f.x += w + 40 } else if f.x > w + 20 { f.x -= w + 40 }

            var landed = false
            if windowSnow && landOnWindow(f, prevY: prevY, maxHeight: ledgeMax) {
                landed = true
            } else if groundSnow {
                let gi = groundIndex(f.x)
                if f.y >= h - ground[gi] {
                    landed = true
                    SnowView.deposit(&ground, index: gi, amount: f.size * 0.3, maxHeight: groundMax, taper: false)
                }
            } else if f.y > h + 12 {
                landed = true
            }

            if landed {
                if excess > 0 { excess -= 1; continue }
                f = makeFlake(y: -CGFloat.random(in: 5...40))
            }
            flakes[keep] = f
            keep += 1
        }
        flakes.removeLast(flakes.count - keep)

        // Clumps of snow sliding off windows.
        keep = 0
        for i in 0..<clumps.count {
            var c = clumps[i]
            if c.blown {
                c.vy = min(150, c.vy + 70 * dt)
                c.vx += (wind - c.vx) * min(1, dt * 0.5)
                c.x += c.vx * dt
                c.y += c.vy * dt
                if c.x < -60 || c.x > w + 60 || c.y > h + 20 || c.y < -400 { continue }
                clumps[keep] = c
                keep += 1
                continue
            }
            c.vy = min(400, c.vy + 380 * dt)
            c.vx += (wind * 0.3 - c.vx) * min(1, dt)
            c.x += c.vx * dt
            c.y += c.vy * dt
            if groundSnow {
                let gi = groundIndex(c.x)
                if c.y >= h - ground[gi] {
                    SnowView.deposit(&ground, index: gi, amount: c.size * 0.6, maxHeight: groundMax, taper: false)
                    continue
                }
            } else if c.y > h + 12 {
                continue
            }
            clumps[keep] = c
            keep += 1
        }
        clumps.removeLast(clumps.count - keep)

        stepSanta(dt: dt, enabled: settings.bool(.santa))
    }

    private var groundMaxHeight: CGFloat {
        min(Settings.shared.number(.groundDepth), bounds.height * 0.9)
    }

    /// True when the snow on the ground has (nearly) reached its maximum depth.
    var isSnowedIn: Bool {
        guard !ground.isEmpty else { return false }
        let average = ground.reduce(0, +) / CGFloat(ground.count)
        return average >= groundMaxHeight * 0.85
    }

    private func landOnWindow(_ f: Flake, prevY: CGFloat, maxHeight: CGFloat) -> Bool {
        for (k, win) in windows.enumerated() {
            let r = win.rect
            guard r.minY > 4, f.x >= r.minX, f.x < r.maxX else { continue }
            let existing = ledges[win.id]
            let surface = r.minY - (existing?.height(atX: f.x) ?? 0)
            guard prevY < surface, f.y >= surface else { continue }
            // The top edge here is hidden behind a window in front: keep falling.
            if SnowView.isCovered(CGPoint(x: f.x, y: r.minY + 0.5), frontOf: k, in: windows) { continue }
            let ledge: Ledge
            if let existing = existing {
                ledge = existing
            } else {
                ledge = Ledge(windowID: win.id, rect: r)
                ledges[win.id] = ledge
            }
            SnowView.deposit(&ledge.heights, index: ledge.index(atX: f.x), amount: f.size * 0.35,
                             maxHeight: maxHeight, taper: true)
            return true
        }
        return false
    }

    private static func isCovered(_ p: CGPoint, frontOf k: Int, in list: [TrackedWindow]) -> Bool {
        for j in 0..<k where list[j].rect.contains(p) { return true }
        return false
    }

    /// Adds snow at one column and lets it slide so the pile stays smooth.
    static func deposit(_ h: inout [CGFloat], index i: Int, amount: CGFloat, maxHeight: CGFloat, taper: Bool) {
        let n = h.count
        guard n > 0, i >= 0, i < n else { return }
        func cap(_ j: Int) -> CGFloat {
            guard taper else { return maxHeight }
            let fromEdge = CGFloat(min(j, n - 1 - j) + 1)
            return maxHeight * min(1, fromEdge / 6)
        }
        let spread: [(Int, CGFloat)] = [(0, 0.3), (-1, 0.2), (1, 0.2), (-2, 0.1), (2, 0.1), (-3, 0.05), (3, 0.05)]
        for (d, share) in spread {
            let j = i + d
            if j >= 0 && j < n { h[j] = min(cap(j), h[j] + amount * share) }
        }
        // Let the snow slide until no step between neighbours is steeper than `slope`.
        let slope: CGFloat = 0.8
        let lo = max(0, i - 12), hi = min(n - 1, i + 12)
        for _ in 0..<3 {
            for j in stride(from: lo, to: hi, by: 1) {
                let diff = h[j] - h[j + 1]
                if abs(diff) > slope {
                    let move = (abs(diff) - slope) * 0.5 * (diff > 0 ? 1 : -1)
                    h[j] = min(cap(j), h[j] - move)
                    h[j + 1] = min(cap(j + 1), h[j + 1] + move)
                }
            }
        }
    }

    /// Called a few times a second with the current app windows.
    func updateWindows(_ global: [TrackedWindow]) {
        let area = bounds.insetBy(dx: -50, dy: -50)
        var list: [TrackedWindow] = []
        for win in global {
            let r = win.rect.offsetBy(dx: -screenCGFrame.minX, dy: -screenCGFrame.minY)
            if r.intersects(area) { list.append(TrackedWindow(id: win.id, rect: r)) }
        }
        windows = list

        for (id, ledge) in ledges {
            if let idx = list.firstIndex(where: { $0.id == id }), SnowView.same(list[idx].rect, ledge.rect) {
                // Snow on a part of the edge that another window now covers disappears.
                for c in ledge.heights.indices where ledge.heights[c] > 0 {
                    let p = CGPoint(x: ledge.rect.minX + (CGFloat(c) + 0.5) * SnowView.column, y: ledge.rect.minY + 0.5)
                    if SnowView.isCovered(p, frontOf: idx, in: list) { ledge.heights[c] = 0 }
                }
            } else {
                // The window moved, resized, closed or was minimised: the snow falls off.
                dropLedge(ledge)
                ledges[id] = nil
            }
        }
    }

    private static func same(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 1 && abs(a.minY - b.minY) < 1 && abs(a.width - b.width) < 1
    }

    private func dropLedge(_ ledge: Ledge) {
        for c in stride(from: 0, to: ledge.heights.count, by: 3) where ledge.heights[c] > 1.5 {
            if clumps.count >= 800 { break }
            let hh = ledge.heights[c]
            clumps.append(Clump(x: ledge.rect.minX + CGFloat(c) * SnowView.column,
                                y: ledge.rect.minY - hh / 2,
                                vx: CGFloat.random(in: -15...15),
                                vy: CGFloat.random(in: 0...40),
                                size: min(10, 3 + hh * 0.4)))
        }
    }

    func removeLedges(letFall: Bool) {
        if letFall { ledges.values.forEach(dropLedge) }
        ledges.removeAll()
    }

    func clearGround() {
        for i in ground.indices { ground[i] = 0 }
    }

    /// Lifts every pile into the air and blows it off the side of the screen.
    func blowAway(direction: CGFloat) {
        let h = bounds.height
        let budget = 3000
        func lift(x: CGFloat, top: CGFloat, depth: CGFloat) {
            let pieces = min(4, Int(ceil(depth / 6)))
            for _ in 0..<pieces where clumps.count < budget {
                clumps.append(Clump(x: x + CGFloat.random(in: -2...2),
                                    y: top + CGFloat.random(in: 0...depth),
                                    vx: direction * CGFloat.random(in: 200...650),
                                    vy: -CGFloat.random(in: 40...320),
                                    size: CGFloat.random(in: 3...9),
                                    blown: true))
            }
        }
        for i in stride(from: 0, to: ground.count, by: 2) where ground[i] > 1 {
            lift(x: CGFloat(i) * SnowView.column, top: h - ground[i], depth: ground[i])
        }
        for ledge in ledges.values {
            for c in stride(from: 0, to: ledge.heights.count, by: 3) where ledge.heights[c] > 1 {
                lift(x: ledge.rect.minX + CGFloat(c) * SnowView.column,
                     top: ledge.rect.minY - ledge.heights[c], depth: ledge.heights[c])
            }
        }
        clearGround()
        ledges.removeAll()
        // Falling flakes get swept along too.
        for i in flakes.indices { flakes[i].vx = direction * CGFloat.random(in: 300...600) }
    }

    func clearSnow() {
        clearGround()
        ledges.removeAll()
        clumps.removeAll()
    }

    // MARK: - Santa

    func launchSanta() {
        let w = bounds.width, h = bounds.height
        santa.scale = max(0.7, min(1.3, w / 1500))
        santa.dir = Bool.random() ? 1 : -1
        santa.speed = CGFloat.random(in: 130...210) * santa.scale
        santa.baseY = CGFloat.random(in: (h * 0.12)...(h * 0.42))
        santa.x = santa.dir > 0 ? -235 * santa.scale : w + 235 * santa.scale
        santa.active = true
    }

    private var santaY: CGFloat { santa.baseY + CGFloat(sin(time * 2.2)) * 10 * santa.scale }

    private func stepSanta(dt: CGFloat, enabled: Bool) {
        if santa.active {
            santa.x += santa.dir * santa.speed * dt
            // A trail of sparkles behind the sleigh.
            if Int.random(in: 0..<3) != 0 {
                sparkles.append(Sparkle(x: santa.x - santa.dir * 2 * santa.scale + CGFloat.random(in: -4...4),
                                        y: santaY - 10 * santa.scale + CGFloat.random(in: -8...8),
                                        age: 0))
            }
            let w = bounds.width
            if !enabled || (santa.dir > 0 && santa.x > w + 20) || (santa.dir < 0 && santa.x < -20) {
                santa.active = false
                scheduleNextSanta()
            }
        } else if enabled && time >= santa.nextStart {
            launchSanta()
        }

        var keep = 0
        for i in 0..<sparkles.count {
            var s = sparkles[i]
            s.age += dt
            s.y += 12 * dt
            if s.age < 1.6 {
                sparkles[keep] = s
                keep += 1
            }
        }
        sparkles.removeLast(sparkles.count - keep)
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(dirtyRect)
        let settings = Settings.shared
        let h = bounds.height

        if settings.bool(.trees) {
            let treeScale = h * settings.number(.treeSize)
            for t in trees {
                Art.drawTree(ctx, x: t.x, baseY: h + 2, height: t.height * treeScale, variant: t.variant, time: time)
            }
        }

        for s in sparkles {
            let a = max(0, 1 - s.age / 1.6)
            let r: CGFloat = 1.5 + 1.5 * a
            Art.stroke(ctx, [CGPoint(x: s.x - r, y: s.y), CGPoint(x: s.x + r, y: s.y)], 1, Art.rgb(1, 0.92, 0.6, a))
            Art.stroke(ctx, [CGPoint(x: s.x, y: s.y - r), CGPoint(x: s.x, y: s.y + r)], 1, Art.rgb(1, 0.92, 0.6, a))
        }
        if santa.active {
            Art.drawSanta(ctx, at: CGPoint(x: santa.x, y: santaY), dir: santa.dir, scale: santa.scale, time: time)
        }

        let images = Art.flakeImages
        for f in flakes {
            ctx.draw(images[f.kind], in: CGRect(x: f.x - f.size, y: f.y - f.size, width: f.size * 2, height: f.size * 2))
        }
        for c in clumps {
            ctx.draw(images[Art.flakeKind(for: c.size)],
                     in: CGRect(x: c.x - c.size, y: c.y - c.size, width: c.size * 2, height: c.size * 2))
        }

        if settings.bool(.groundSnow) {
            drawPile(ctx, heights: ground, originX: 0, baseY: h + 1)
        }
        for ledge in ledges.values {
            drawPile(ctx, heights: ledge.heights, originX: ledge.rect.minX, baseY: ledge.rect.minY + 1)
        }
    }

    /// Draws a pile of snow. Only the stretches that actually hold snow are
    /// drawn: bare columns get no outline, so a window edge with a little
    /// snow on it, or one partly hidden behind another window, never shows
    /// a thin line running across the screen.
    private func drawPile(_ ctx: CGContext, heights: [CGFloat], originX: CGFloat, baseY: CGFloat) {
        let minDepth: CGFloat = 1
        let visibleDepth: CGFloat = 2
        guard let highest = heights.max(), highest >= visibleDepth else { return }
        let col = SnowView.column
        let n = heights.count

        ctx.setFillColor(Art.rgb(0.97, 0.98, 1))
        // A soft blue-grey edge so the snow reads against white backgrounds.
        ctx.setStrokeColor(Art.rgb(0.75, 0.82, 0.93, 0.6))
        ctx.setLineWidth(1)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)

        var i = 0
        while i < n {
            guard heights[i] > minDepth else { i += 1; continue }
            var j = i
            while j + 1 < n && heights[j + 1] > minDepth { j += 1 }
            // A film of snow a pixel or so deep just reads as a thin line
            // across the screen: wait until the run has built up a little.
            guard heights[i...j].max()! >= visibleDepth else { i = j + 1; continue }
            // Start and end the run at the surface, so the pile tapers into it.
            let left = originX + CGFloat(i) * col
            let right = originX + CGFloat(j + 1) * col
            let top = CGMutablePath()
            top.move(to: CGPoint(x: left, y: baseY - 1))
            for k in i...j {
                top.addLine(to: CGPoint(x: originX + CGFloat(k) * col + col / 2, y: baseY - heights[k]))
            }
            top.addLine(to: CGPoint(x: right, y: baseY - 1))

            let fill = CGMutablePath()
            fill.addPath(top)
            fill.addLine(to: CGPoint(x: right, y: baseY))
            fill.addLine(to: CGPoint(x: left, y: baseY))
            fill.closeSubpath()
            ctx.addPath(fill)
            ctx.fillPath()
            ctx.addPath(top)
            ctx.strokePath()
            i = j + 1
        }
    }
}
