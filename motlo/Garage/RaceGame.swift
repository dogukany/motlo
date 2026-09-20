//
//  RaceGame.swift
//  motlo
//
//  The easter egg behind a long press on the add button. Steer with a finger,
//  miss the other cars, and the score is the distance you covered — counted in
//  the same unit as every other distance in motlo, which is the whole joke.
//  Nothing here touches the database.
//

import Combine
import MotloDomain
import SwiftUI

struct RaceGame: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("raceBest") private var best = 0
    @Distance private var unit

    /// Where the car sits across the road, 0 to 1.
    @State private var lane = 0.5
    @State private var rivals: [Rival] = []
    /// How far you have got. The number has no real-world scale — it is fed to
    /// the app's own distance formatter purely so the score reads as a mileage.
    @State private var covered = 0.0
    @State private var stripes = 0.0
    @State private var untilNext = 0.9
    @State private var crashed = false

    private let tick = Timer.publish(every: 1 / 60, on: .main, in: .common).autoconnect()

    private struct Rival: Identifiable {
        let id = UUID()
        let lane: Double
        var y: Double
    }

    /// The centre of each lane, between the two dashed dividers.
    private static let lanes = [1.0 / 6, 0.5, 5.0 / 6]

    /// Points per second the road moves, climbing the longer you last.
    private var speed: Double { 300 + min(covered / 6, 320) }
    private var score: Int { Int(covered) }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                road(size)
                ForEach(rivals) { rival in
                    car(.white.opacity(0.92))
                        .position(x: rival.lane * size.width, y: rival.y)
                }
                car(.brand)
                    .position(x: lane * size.width, y: size.height - 150)
                    .animation(.interactiveSpring(duration: 0.18), value: lane)
                // Above the traffic: a car must not drive over the close button.
                scoreboard.zIndex(1)
                if crashed { crashPanel.zIndex(2) }
            }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { lane = min(max($0.location.x / size.width, 1.0 / 6), 5.0 / 6) }
            )
            .onReceive(tick) { _ in step(in: size) }
        }
        .background(Color.asphalt)
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .sensoryFeedback(.error, trigger: crashed) { _, now in now }
    }

    // MARK: - The road

    /// Two dashed lane dividers, drawn one dash per 120 points and slid down by
    /// however far the car has gone: the road moves, the car does not.
    private func road(_ size: CGSize) -> some View {
        let shift = stripes.truncatingRemainder(dividingBy: 120)
        return ForEach(Array(stride(from: -120.0, through: size.height + 120, by: 120)), id: \.self) { y in
            ForEach([1.0, 2.0], id: \.self) { divider in
                Capsule()
                    .fill(.white.opacity(0.24))
                    .frame(width: 5, height: 48)
                    .position(x: size.width * divider / 3, y: y + shift)
            }
        }
    }

    private func car(_ colour: Color) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(colour)
            .frame(width: 46, height: 78)
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(.black.opacity(0.22))
                    .frame(height: 20)
                    .padding(.horizontal, 7)
                    .padding(.top, 12)
            }
    }

    // MARK: - Chrome

    private var scoreboard: some View {
        VStack {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(unit.format(score))
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                    Text("Best \(unit.format(best))")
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

    private var crashPanel: some View {
        VStack(spacing: 6) {
            Text(unit.format(score))
                .font(.system(size: 44, weight: .bold))
                .monospacedDigit()
            Text(score >= best ? "A new best." : "Best \(unit.format(best))")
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

    private func step(in size: CGSize) {
        guard !crashed else { return }
        let delta = 1.0 / 60
        let travelled = speed * delta
        covered += travelled
        stripes += travelled

        for index in rivals.indices { rivals[index].y += travelled }
        rivals.removeAll { $0.y > size.height + 120 }

        untilNext -= delta
        if untilNext <= 0 {
            rivals.append(Rival(lane: Self.lanes.randomElement() ?? 0.5, y: -100))
            untilNext = Double.random(in: 0.55...0.95) * (340 / speed) + 0.25
        }

        let carY = size.height - 150
        let hit = rivals.contains { rival in
            abs(rival.lane * size.width - lane * size.width) < 44 && abs(rival.y - carY) < 74
        }
        if hit { crash() }
    }

    private func crash() {
        best = max(best, score)
        withAnimation(.snappy) { crashed = true }
    }

    private func start() {
        rivals = []
        covered = 0
        untilNext = 0.9
        lane = 0.5
        withAnimation(.snappy) { crashed = false }
    }
}

private extension Color {
    /// Night asphalt, the same in both appearances: the road is not themed.
    static let asphalt = Color(red: 0.08, green: 0.09, blue: 0.11)
}
