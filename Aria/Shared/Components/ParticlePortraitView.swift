import SwiftUI

struct ParticlePortraitView: View {
    let status: AriaStatus
    private let particles = ParticleSeed.makeParticles(count: 280)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            Canvas { canvas, size in
                let bounds = CGRect(origin: .zero, size: size)
                let time = context.date.timeIntervalSinceReferenceDate

                let halo = Path(ellipseIn: bounds.insetBy(dx: 28, dy: 32))
                canvas.fill(halo, with: .radialGradient(
                    Gradient(colors: [Color.white.opacity(0.38), Color.white.opacity(0.02)]),
                    center: CGPoint(x: bounds.midX, y: bounds.midY - 16),
                    startRadius: 18,
                    endRadius: bounds.width * 0.45
                ))

                for particle in particles {
                    let point = particle.position(in: bounds, time: time, status: status)
                    let diameter = particle.radius * 2
                    let rect = CGRect(x: point.x - particle.radius, y: point.y - particle.radius, width: diameter, height: diameter)
                    canvas.fill(
                        Path(ellipseIn: rect),
                        with: .color(AriaTheme.ink.opacity(particle.opacity(for: status)))
                    )
                }
            }
        }
    }
}

private struct Particle {
    let anchor: CGPoint
    let radius: CGFloat
    let baseOpacity: Double
    let phase: Double
    let amplitude: CGFloat
    let speed: Double

    func position(in bounds: CGRect, time: TimeInterval, status: AriaStatus) -> CGPoint {
        let basePoint = CGPoint(
            x: bounds.minX + anchor.x * bounds.width,
            y: bounds.minY + anchor.y * bounds.height
        )

        let driftMultiplier: CGFloat
        switch status {
        case .idle:
            driftMultiplier = 0.72
        case .listening:
            driftMultiplier = 1.0
        case .speaking:
            driftMultiplier = 1.6
        case .thinking:
            driftMultiplier = 2.15
        case .wrappingUp:
            driftMultiplier = 1.18
        }

        let driftX = sin(time * speed + phase) * amplitude * driftMultiplier
        let driftY = cos(time * (speed * 0.82) + phase) * amplitude * 0.72 * driftMultiplier

        if status == .thinking {
            let pulse = CGFloat((sin(time * 2.4 + phase) + 1.0) / 2.0)
            let vector = CGVector(dx: anchor.x - 0.5, dy: anchor.y - 0.44)
            return CGPoint(
                x: basePoint.x + driftX + vector.dx * 18 * pulse,
                y: basePoint.y + driftY + vector.dy * 18 * pulse
            )
        }

        return CGPoint(x: basePoint.x + driftX, y: basePoint.y + driftY)
    }

    func opacity(for status: AriaStatus) -> Double {
        switch status {
        case .idle:
            return baseOpacity * 0.92
        case .listening:
            return baseOpacity
        case .speaking:
            return min(0.42, baseOpacity + 0.05)
        case .thinking:
            return min(0.48, baseOpacity + 0.08)
        case .wrappingUp:
            return min(0.38, baseOpacity + 0.03)
        }
    }
}

private enum ParticleSeed {
    static func makeParticles(count: Int) -> [Particle] {
        var generator = SeededGenerator(seed: 42)
        var particles: [Particle] = []

        while particles.count < count {
            let x = CGFloat.random(in: 0.16...0.84, using: &generator)
            let y = CGFloat.random(in: 0.08...0.92, using: &generator)

            guard matchesSilhouette(x: x, y: y) else {
                continue
            }

            let particle = Particle(
                anchor: CGPoint(x: x, y: y),
                radius: CGFloat.random(in: 0.4...1.8, using: &generator),
                baseOpacity: Double.random(in: 0.08...0.35, using: &generator),
                phase: Double.random(in: 0...(Double.pi * 2.0), using: &generator),
                amplitude: CGFloat.random(in: 0.6...2.6, using: &generator),
                speed: Double.random(in: 0.35...0.95, using: &generator)
            )

            particles.append(particle)
        }

        return particles
    }

    static func matchesSilhouette(x: CGFloat, y: CGFloat) -> Bool {
        let head = pow((x - 0.5) / 0.19, 2) + pow((y - 0.33) / 0.23, 2) <= 1.0
        let shoulders = pow((x - 0.5) / 0.31, 2) + pow((y - 0.73) / 0.17, 2) <= 1.0
        let neck = x > 0.42 && x < 0.58 && y > 0.51 && y < 0.69
        let jawCut = !(y > 0.54 && (x < 0.24 || x > 0.76))
        let eyeBand = y > 0.26 && y < 0.37 && x > 0.33 && x < 0.67
        let hairHalo = pow((x - 0.5) / 0.24, 2) + pow((y - 0.25) / 0.28, 2) <= 1.0 && y < 0.42

        return ((head || shoulders || neck || hairHalo) && jawCut) || eyeBand
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed
    }

    mutating func next() -> UInt64 {
        state = 2862933555777941757 &* state &+ 3037000493
        return state
    }
}
