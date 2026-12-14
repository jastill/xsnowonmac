import AppKit

/// All artwork is drawn in code (original vector art), in a flipped
/// coordinate system where y grows downwards.
enum Art {
    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
        CGColor(red: r, green: g, blue: b, alpha: a)
    }

    static func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    static func fillEllipse(_ ctx: CGContext, _ c: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ color: CGColor) {
        ctx.setFillColor(color)
        ctx.fillEllipse(in: CGRect(x: c.x - rx, y: c.y - ry, width: rx * 2, height: ry * 2))
    }

    static func stroke(_ ctx: CGContext, _ pts: [CGPoint], _ width: CGFloat, _ color: CGColor) {
        ctx.setStrokeColor(color)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.beginPath()
        ctx.addLines(between: pts)
        ctx.strokePath()
    }

    static func fillPolygon(_ ctx: CGContext, _ pts: [CGPoint], _ color: CGColor) {
        ctx.setFillColor(color)
        ctx.beginPath()
        ctx.addLines(between: pts)
        ctx.closePath()
        ctx.fillPath()
    }

    static func starPath(center c: CGPoint, outer: CGFloat, inner: CGFloat, points: Int = 5) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<(points * 2) {
            let r = i % 2 == 0 ? outer : inner
            let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / CGFloat(points)
            let p = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }

    // MARK: - Snowflakes

    /// Pre-rendered flake sprites, from small soft dots to six-armed crystals.
    static let flakeSizes: [CGFloat] = [2, 3, 4, 5, 6.5, 8, 10]
    static let flakeImages: [CGImage] = flakeSizes.map { makeFlake(size: $0) }

    static func flakeKind(for size: CGFloat) -> Int {
        var best = 0
        for (i, s) in flakeSizes.enumerated() where abs(s - size) < abs(flakeSizes[best] - size) {
            best = i
        }
        return best
    }

    /// The sprite covers a square of side `size * 2` points.
    private static func makeFlake(size: CGFloat) -> CGImage {
        let scale: CGFloat = 2
        let px = max(4, Int(ceil(size * 2 * scale)))
        let space = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let c = CGFloat(px) / 2
        let center = CGPoint(x: c, y: c)
        let alpha = min(1, 0.6 + size / 16)

        // Soft glow with a faint blue rim, so flakes also show on white windows.
        let colors = [
            rgb(1, 1, 1, alpha),
            rgb(1, 1, 1, alpha * (size >= 6 ? 0.35 : 0.9)),
            rgb(0.72, 0.8, 0.95, alpha * 0.35),
            rgb(0.72, 0.8, 0.95, 0),
        ] as CFArray
        let locations: [CGFloat] = size >= 6 ? [0, 0.2, 0.5, 1] : [0, 0.45, 0.7, 1]
        let gradient = CGGradient(colorsSpace: space, colors: colors, locations: locations)!
        ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                               endCenter: center, endRadius: c, options: [])

        if size >= 6 {
            // Six-armed crystal.
            ctx.setStrokeColor(rgb(1, 1, 1, alpha))
            ctx.setLineWidth(max(1, size * scale * 0.11))
            ctx.setLineCap(.round)
            let r = c * 0.88
            for i in 0..<6 {
                let a = CGFloat(i) * .pi / 3 + .pi / 6
                let dx = cos(a), dy = sin(a)
                ctx.move(to: center)
                ctx.addLine(to: CGPoint(x: c + dx * r, y: c + dy * r))
                // little branches
                let b = CGPoint(x: c + dx * r * 0.55, y: c + dy * r * 0.55)
                for side in [-1.0, 1.0] as [CGFloat] {
                    let ba = a + side * .pi / 4
                    ctx.move(to: b)
                    ctx.addLine(to: CGPoint(x: b.x + cos(ba) * r * 0.3, y: b.y + sin(ba) * r * 0.3))
                }
            }
            ctx.strokePath()
        }
        return ctx.makeImage()!
    }

    // MARK: - Trees

    static func drawTree(_ ctx: CGContext, x cx: CGFloat, baseY: CGFloat, height th: CGFloat,
                         variant: Int, time: Double) {
        let greens: [(CGFloat, CGFloat, CGFloat)] = [(0.07, 0.36, 0.20), (0.05, 0.30, 0.17), (0.10, 0.42, 0.24)]
        let g = greens[variant % greens.count]
        let green = rgb(g.0, g.1, g.2)
        let snow = rgb(0.97, 0.98, 1)

        // Trunk
        let tw = th * 0.11, trunkH = th * 0.16
        ctx.setFillColor(rgb(0.36, 0.22, 0.12))
        ctx.fill(CGRect(x: cx - tw / 2, y: baseY - trunkH, width: tw, height: trunkH))

        let tiers = 4
        let tierH = th * 0.34
        var apexY: CGFloat = baseY
        for i in 0..<tiers {
            let t = CGFloat(i) / CGFloat(tiers)
            let by = baseY - trunkH * 0.8 - t * th * 0.62
            let hw = th * 0.36 * (1 - t * 0.62)
            let apex = P(cx, by - tierH)
            apexY = apex.y

            fillPolygon(ctx, [P(cx - hw, by), P(cx + hw, by), apex], green)
            // Shade the right half a little.
            fillPolygon(ctx, [P(cx, by), P(cx + hw, by), apex], rgb(0, 0, 0, 0.15))

            // Snow lying along the bottom edge of the tier, with scallops hanging down.
            let snowPath = CGMutablePath()
            let bumps = max(3, Int(hw * 2 / 9))
            let bw = hw * 2 / CGFloat(bumps)
            snowPath.move(to: P(cx - hw, by))
            for b in 0..<bumps {
                let x0 = cx - hw + bw * CGFloat(b)
                snowPath.addQuadCurve(to: P(x0 + bw, by), control: P(x0 + bw / 2, by + max(2, th * 0.025)))
            }
            let f: CGFloat = 0.22
            let topY = by - tierH * f
            let topHW = hw * (1 - f)
            snowPath.addLine(to: P(cx + topHW, topY))
            let waves = max(2, bumps - 1)
            let ww = topHW * 2 / CGFloat(waves)
            for b in 0..<waves {
                let x0 = cx + topHW - ww * CGFloat(b)
                let dip: CGFloat = b % 2 == 0 ? tierH * 0.12 : -tierH * 0.04
                snowPath.addQuadCurve(to: P(x0 - ww, topY), control: P(x0 - ww / 2, topY + dip))
            }
            snowPath.closeSubpath()
            ctx.setFillColor(snow)
            ctx.addPath(snowPath)
            ctx.fillPath()

            // Twinkling lights.
            let lights: [CGColor] = [rgb(1, 0.25, 0.25), rgb(1, 0.85, 0.3), rgb(0.35, 0.6, 1), rgb(1, 0.5, 0.9)]
            for k in 0..<2 {
                let seed = (i * 7 + k * 13 + variant * 5) % 10
                let u = CGFloat(seed) / 10 - 0.5
                let ly = by - tierH * (0.32 + 0.12 * CGFloat(k))
                let room = hw * (1 - (by - ly) / tierH)
                let lx = cx + u * room * 1.4
                let glow = 0.55 + 0.45 * sin(time * 3 + Double(seed) + Double(i))
                let color = lights[(seed + i) % lights.count].copy(alpha: CGFloat(glow))!
                fillEllipse(ctx, P(lx, ly), max(1.5, th * 0.018), max(1.5, th * 0.018), color)
            }
        }

        // Star on top.
        let r = max(5, th * 0.06)
        ctx.setFillColor(rgb(1, 0.85, 0.25))
        ctx.addPath(starPath(center: P(cx, apexY - r * 0.4), outer: r, inner: r * 0.45))
        ctx.fillPath()
    }

    // MARK: - Santa

    /// Draws Santa with his sleigh and four reindeer. `p` is the back bottom
    /// corner of the sleigh; the team points towards `dir` (+1 right, -1 left).
    /// The whole group is about 230 x 75 points at scale 1.
    static func drawSanta(_ ctx: CGContext, at p: CGPoint, dir: CGFloat, scale: CGFloat, time: Double) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: p.x, y: p.y)
        ctx.scaleBy(x: dir * scale, y: scale)

        let red = rgb(0.82, 0.1, 0.12)
        let darkRed = rgb(0.68, 0.06, 0.09)
        let gold = rgb(0.88, 0.7, 0.24)
        let white = rgb(1, 1, 1)
        let black = rgb(0.1, 0.08, 0.08)
        let gallop = Int(time * 7) % 2 == 0

        // Harness
        stroke(ctx, [P(60, -18), P(78, -30), P(198, -30)], 1.5, rgb(0.45, 0.25, 0.1))

        // Reindeer
        for (i, rx) in ([84, 120, 156, 192] as [CGFloat]).enumerated() {
            drawReindeer(ctx, x: rx, gallop: (i % 2 == 0) == gallop)
        }

        // Sack of presents
        fillEllipse(ctx, P(12, -30), 11, 13, rgb(0.55, 0.38, 0.2))
        stroke(ctx, [P(8, -42), P(16, -42)], 2, rgb(0.35, 0.22, 0.1))
        ctx.setFillColor(rgb(0.2, 0.6, 0.35))
        ctx.fill(CGRect(x: 6, y: -50, width: 7, height: 7))
        ctx.setFillColor(rgb(0.3, 0.45, 0.9))
        ctx.fill(CGRect(x: 13, y: -48, width: 6, height: 6))

        // Santa
        fillEllipse(ctx, P(34, -34), 12, 13, red)
        ctx.setFillColor(black)
        ctx.fill(CGRect(x: 23, y: -34, width: 22, height: 4))
        ctx.setStrokeColor(gold)
        ctx.setLineWidth(1)
        ctx.stroke(CGRect(x: 32, y: -34.5, width: 5, height: 5))
        stroke(ctx, [P(40, -40), P(50, -32), P(58, -28)], 6, red)
        fillEllipse(ctx, P(58, -28), 3, 3, black)
        fillEllipse(ctx, P(37, -53), 7, 7, rgb(0.98, 0.8, 0.68))
        fillEllipse(ctx, P(39, -47), 7, 6, white)
        fillEllipse(ctx, P(43, -51), 3.2, 2, white)
        fillEllipse(ctx, P(41, -55.5), 1, 1, black)
        fillPolygon(ctx, [P(30, -57), P(45, -57), P(38, -66), P(24, -71)], red)
        ctx.setFillColor(white)
        ctx.addPath(CGPath(roundedRect: CGRect(x: 29, y: -59, width: 17, height: 5),
                           cornerWidth: 2.5, cornerHeight: 2.5, transform: nil))
        ctx.fillPath()
        fillEllipse(ctx, P(23, -71), 3, 3, white)

        // Sleigh body
        let body = CGMutablePath()
        body.move(to: P(0, -30))
        body.addLine(to: P(0, -6))
        body.addQuadCurve(to: P(8, 0), control: P(0, 0))
        body.addLine(to: P(54, 0))
        body.addQuadCurve(to: P(66, -20), control: P(68, 0))
        body.addQuadCurve(to: P(58, -22), control: P(64, -27))
        body.addLine(to: P(54, -14))
        body.addLine(to: P(7, -14))
        body.addLine(to: P(6, -30))
        body.closeSubpath()
        ctx.setFillColor(darkRed)
        ctx.addPath(body)
        ctx.fillPath()
        ctx.setStrokeColor(gold)
        ctx.setLineWidth(1.5)
        ctx.addPath(body)
        ctx.strokePath()
        ctx.addEllipse(in: CGRect(x: 27, y: -10, width: 6, height: 6))
        ctx.strokePath()

        // Runners
        let runner = CGMutablePath()
        runner.move(to: P(-3, 6))
        runner.addLine(to: P(56, 6))
        runner.addQuadCurve(to: P(70, -6), control: P(71, 6))
        ctx.setLineWidth(2.5)
        ctx.addPath(runner)
        ctx.strokePath()
        stroke(ctx, [P(12, 0), P(12, 6)], 2, gold)
        stroke(ctx, [P(46, 0), P(46, 6)], 2, gold)
    }

    private static func drawReindeer(_ ctx: CGContext, x: CGFloat, gallop: Bool) {
        let brown = rgb(0.55, 0.36, 0.2)
        let dark = rgb(0.33, 0.2, 0.1)
        let antler = rgb(0.86, 0.77, 0.56)

        // Legs
        if gallop {
            stroke(ctx, [P(x + 9, -27), P(x + 17, -18)], 2.2, dark)
            stroke(ctx, [P(x + 6, -27), P(x + 13, -17)], 2.2, dark)
            stroke(ctx, [P(x - 9, -27), P(x - 18, -19)], 2.2, dark)
            stroke(ctx, [P(x - 6, -27), P(x - 14, -18)], 2.2, dark)
        } else {
            stroke(ctx, [P(x + 9, -27), P(x + 9, -20), P(x + 13, -16)], 2.2, dark)
            stroke(ctx, [P(x + 6, -27), P(x + 5, -19), P(x + 9, -15)], 2.2, dark)
            stroke(ctx, [P(x - 9, -27), P(x - 7, -16)], 2.2, dark)
            stroke(ctx, [P(x - 6, -27), P(x - 3, -17)], 2.2, dark)
        }
        // Body, belly, tail
        fillEllipse(ctx, P(x, -30), 14, 6.5, brown)
        fillEllipse(ctx, P(x, -27), 9, 3, rgb(0.76, 0.6, 0.42))
        fillEllipse(ctx, P(x - 14, -33), 2.5, 2.5, rgb(1, 1, 1))
        // Neck, head, snout
        stroke(ctx, [P(x + 9, -33), P(x + 16, -43)], 5, brown)
        fillEllipse(ctx, P(x + 19, -45), 6, 4, brown)
        fillEllipse(ctx, P(x + 24, -44), 3, 2.5, rgb(0.62, 0.42, 0.25))
        fillEllipse(ctx, P(x + 27, -44.5), 1.3, 1.3, rgb(0.15, 0.1, 0.08))
        fillEllipse(ctx, P(x + 19.5, -46.5), 0.9, 0.9, rgb(0.05, 0.05, 0.05))
        fillPolygon(ctx, [P(x + 15, -48), P(x + 11, -50), P(x + 15, -46)], brown)
        // Antlers
        stroke(ctx, [P(x + 17, -48), P(x + 15, -55), P(x + 12, -60)], 1.6, antler)
        stroke(ctx, [P(x + 15, -55), P(x + 19, -59)], 1.4, antler)
        stroke(ctx, [P(x + 13, -58), P(x + 9, -61)], 1.4, antler)
        stroke(ctx, [P(x + 19, -48), P(x + 20, -55), P(x + 18, -61)], 1.6, antler)
        stroke(ctx, [P(x + 20, -55), P(x + 24, -58)], 1.4, antler)
        // Collar and bell
        stroke(ctx, [P(x + 9, -35), P(x + 12, -31)], 2, rgb(0.8, 0.1, 0.1))
        fillEllipse(ctx, P(x + 12.5, -30), 1.6, 1.6, rgb(0.95, 0.8, 0.3))
    }
}
