//
//  RaceGame.swift
//  motlo
//
//  The easter egg behind a long press on the plate. Steer with a finger, miss
//  the other cars, and the score is the distance you covered — counted in the
//  same unit as every other distance in motlo, which is the whole joke. The
//  look is borrowed from racing anime: a countdown, speed lines down the sides
//  and a white flash on impact.
//
//  The road, the streaks and the cars are all drawn into one `Canvas`. As
//  ordinary views it was sixty layers rebuilt every frame and it stuttered. For
//  the same reason the score is formatted ten times a second rather than sixty:
//  `Measurement.formatted` is far too slow to call on every tick. Nothing here
//  touches the database.
//

import Combine
import MotloDomain
import SwiftUI

struct RaceGame: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("raceBest") private var best = 0
    @Distance private var unit

    /// Where the finger wants the car, 0 to 1, and where the car actually is —
    /// it eases towards the target rather than snapping to it.
    @State private var target = 0.5
    @State private var carX = 0.5
    @State private var rivals: [Rival] = []
    /// How far you have got. The number has no real-world scale — it is fed to
    /// the app's own distance formatter purely so the score reads as a mileage.
    @State private var covered = 0.0
    @State private var untilNext = 0.9
    @State private var crashed = false
    /// 3, 2, 1, then 0 for GO; below that the race is on.
    @State private var lights = 3
    /// Bumped by every restart so the countdown runs again.
    @State private var round = 0
    @State private var flash = 0.0
    @State private var scoreLabel = ""
    @State private var bestLabel = ""
    /// Deliberately not view state: counting ticks must not redraw anything.
    private let sinceLabel = Counter()

    private let tick = Timer.publish(every: 1 / 60, on: .main, in: .common).autoconnect()

    private struct Rival: Identifiable {
        let id = UUID()
        let lane: Double
        var y: Double
    }

    /// A streak of light down the side of the screen. They are laid out once and
    /// then just loop, which is all anime speed lines ever do.
    private struct Streak {
        let x: Double
        let length: Double
        let pace: Double
        let offset: Double
        let alpha: Double
    }

    /// Spread evenly down each side — left to chance once and they clumped.
    private static let streaks: [Streak] = (0..<30).map { index in
        let step = Double(index / 2) / 14
        // Clear of the outer lanes, so they never read as traffic.
        return Streak(x: index.isMultiple(of: 2) ? 0.01 + step * 0.075 : 0.915 + step * 0.075,
                      length: .random(in: 110...260),
                      pace: .random(in: 1.8...3.0),
                      offset: .random(in: 0...1400),
                      alpha: .random(in: 0.18...0.42))
    }

    /// The centre of each lane, between the two dashed dividers.
    private static let lanes = [1.0 / 6, 0.5, 5.0 / 6]
    private static let carSize = CGSize(width: 46, height: 78)

    /// Points per second the road moves, climbing the longer you last.
    private var speed: Double { 300 + min(covered / 6, 320) }
    private var score: Int { Int(covered) }
    private var racing: Bool { lights < 0 && !crashed }
    /// Speed lines start faint and take over as the car winds up.
    private var rush: Double { 0.35 + min(1, (speed - 300) / 320) * 0.65 }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                Canvas(opaque: true, rendersAsynchronously: false) { context, canvas in
                    draw(&context, canvas)
                }
                // Above the traffic: a car must not drive over the close button.
                scoreboard.zIndex(1)
                if crashed { crashPanel.zIndex(2) }
                if lights >= 0 { countdown.zIndex(3) }
            }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { target = min(max($0.location.x / size.width, 1.0 / 6), 5.0 / 6) }
            )
            .onReceive(tick) { _ in step(in: size) }
        }
        .background(Color.asphalt)
        .overlay { Color.white.opacity(flash).ignoresSafeArea().allowsHitTesting(false) }
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .sensoryFeedback(.error, trigger: crashed) { _, now in now }
        .sensoryFeedback(.impact(weight: .light), trigger: lights) { _, now in now >= 0 }
        .task(id: round) { await startLights() }
        .onAppear(perform: refreshLabels)
    }

    // MARK: - Drawing

    private func draw(_ context: inout GraphicsContext, _ size: CGSize) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.asphalt))
        drawRoad(&context, size)
        drawStreaks(&context, size)
        for rival in rivals {
            drawCar(&context, at: CGPoint(x: rival.lane * size.width, y: rival.y),
                    colour: .white.opacity(0.92))
        }
        drawPlayer(&context, size)
    }

    /// Two dashed lane dividers, one dash per 120 points, slid down by however
    /// far the car has gone: the road moves, the car does not.
    private func drawRoad(_ context: inout GraphicsContext, _ size: CGSize) {
        let shift = covered.truncatingRemainder(dividingBy: 120)
        let paint = GraphicsContext.Shading.color(.white.opacity(0.24))
        for divider in [1.0, 2.0] {
            let x = size.width * divider / 3
            for top in stride(from: -120.0, through: size.height + 120, by: 120) {
                let dash = CGRect(x: x - 2.5, y: top + shift, width: 5, height: 48)
                context.fill(Path(roundedRect: dash, cornerRadius: 2.5), with: paint)
            }
        }
    }

    /// The anime part: light tearing past the edges of the frame, bright at the
    /// nose and gone at the tail so each one reads as a trail, not a bar.
    private func drawStreaks(_ context: inout GraphicsContext, _ size: CGSize) {
        let loop = size.height + 400
        let intensity = rush
        for streak in Self.streaks {
            let y = (streak.offset + covered * streak.pace).truncatingRemainder(dividingBy: loop) - 200
            let rect = CGRect(x: streak.x * size.width - 1, y: y, width: 2, height: streak.length)
            context.fill(
                Path(roundedRect: rect, cornerRadius: 1),
                with: .linearGradient(Gradient(colors: [.white.opacity(streak.alpha * intensity), .clear]),
                                      startPoint: CGPoint(x: rect.midX, y: rect.minY),
                                      endPoint: CGPoint(x: rect.midX, y: rect.maxY))
            )
        }
    }

    private func drawCar(_ context: inout GraphicsContext, at centre: CGPoint, colour: Color) {
        let body = CGRect(x: centre.x - Self.carSize.width / 2,
                          y: centre.y - Self.carSize.height / 2,
                          width: Self.carSize.width, height: Self.carSize.height)
        context.fill(Path(roundedRect: body, cornerRadius: 12, style: .continuous), with: .color(colour))
        let glass = CGRect(x: body.minX + 7, y: body.minY + 12, width: body.width - 14, height: 20)
        context.fill(Path(roundedRect: glass, cornerRadius: 5, style: .continuous),
                     with: .color(.black.opacity(0.22)))
    }

    /// Yours, with the exhaust burning behind it once the lights go out. Drawn
    /// as a gradient, not a blur: a blur is an offscreen pass on every frame.
    private func drawPlayer(_ context: inout GraphicsContext, _ size: CGSize) {
        let centre = CGPoint(x: carX * size.width, y: size.height - 150)
        if racing {
            let flame = CGRect(x: centre.x - 15, y: centre.y + Self.carSize.height / 2 - 6,
                               width: 30, height: 120)
            context.fill(
                Path(roundedRect: flame, cornerRadius: 15),
                with: .linearGradient(Gradient(colors: [.brand.opacity(0.5), .clear]),
                                      startPoint: CGPoint(x: flame.midX, y: flame.minY),
                                      endPoint: CGPoint(x: flame.midX, y: flame.maxY))
            )
        }
        drawCar(&context, at: centre, colour: .brand)
    }

    // MARK: - Chrome

    private var scoreboard: some View {
        VStack {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(scoreLabel)
                        .font(.title2.weight(.heavy).italic())
                        .monospacedDigit()
                    Text("Best \(bestLabel)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .background(.white.opacity(0.18), in: .circle)
            }
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, 64)
    }

    /// Three lights and a GO, in the heavy italic every racing anime uses.
    private var countdown: some View {
        Text(verbatim: lights > 0 ? "\(lights)" : "GO!")
            .font(.system(size: lights > 0 ? 130 : 96, weight: .black, design: .rounded))
            .italic()
            .foregroundStyle(.white)
            .shadow(color: .brand.opacity(0.9), radius: 26)
            .id(lights)
            .transition(.scale(scale: 1.8).combined(with: .opacity))
            .allowsHitTesting(false)
    }

    private var crashPanel: some View {
        VStack(spacing: 6) {
            Text(scoreLabel)
                .font(.system(size: 44, weight: .black, design: .rounded).italic())
                .monospacedDigit()
            Text(score >= best ? "A new best." : "Best \(bestLabel)")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
            Button("Again", action: start)
                .buttonStyle(.borderedProminent)
                .padding(.top, 18)
        }
        .foregroundStyle(.white)
        .padding(36)
        .background(.black.opacity(0.55), in: .rect(cornerRadius: 28, style: .continuous))
        .transition(.opacity.combined(with: .scale(scale: 0.92)))
    }

    // MARK: - The loop

    private func startLights() async {
        lights = 3
        while lights >= 0 {
            try? await Task.sleep(for: .milliseconds(620))
            withAnimation(.snappy(duration: 0.2)) { lights -= 1 }
        }
    }

    private func step(in size: CGSize) {
        guard racing else { return }
        let delta = 1.0 / 60
        let travelled = speed * delta
        covered += travelled
        carX += (target - carX) * 0.22

        for index in rivals.indices { rivals[index].y += travelled }
        rivals.removeAll { $0.y > size.height + 120 }

        untilNext -= delta
        if untilNext <= 0 {
            rivals.append(Rival(lane: Self.lanes.randomElement() ?? 0.5, y: -100))
            untilNext = Double.random(in: 0.55...0.95) * (340 / speed) + 0.25
        }

        sinceLabel.value += 1
        if sinceLabel.value >= 6 {
            sinceLabel.value = 0
            scoreLabel = unit.format(score)
        }

        let carY = size.height - 150
        let hit = rivals.contains { rival in
            abs(rival.lane - carX) * size.width < 44 && abs(rival.y - carY) < 74
        }
        if hit { crash() }
    }

    private func crash() {
        best = max(best, score)
        refreshLabels()
        flash = 0.85
        withAnimation(.easeOut(duration: 0.45)) { flash = 0 }
        withAnimation(.snappy) { crashed = true }
    }

    private func start() {
        rivals = []
        covered = 0
        untilNext = 0.9
        target = 0.5
        carX = 0.5
        refreshLabels()
        withAnimation(.snappy) { crashed = false }
        round += 1
    }

    private func refreshLabels() {
        scoreLabel = unit.format(score)
        bestLabel = unit.format(best)
    }
}

/// A tick count held outside view state, so bumping it redraws nothing.
private final class Counter {
    var value = 0
}

private extension Color {
    /// Night asphalt, the same in both appearances: the road is not themed.
    static let asphalt = Color(red: 0.08, green: 0.09, blue: 0.11)
}
