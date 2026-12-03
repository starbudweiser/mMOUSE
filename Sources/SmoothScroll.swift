// mMOUSE — défilement fluide : les crans sont rejoués en petits pas, cadencés à 120 images par seconde.
import CoreGraphics
import Foundation

final class SmoothScroll: @unchecked Sendable {
    static let shared = SmoothScroll()
    private let queue = DispatchQueue(label: "mmouse.smooth", qos: .userInteractive)
    private var vertical = Smoother(), horizontal = Smoother()
    private var timer: DispatchSourceTimer?
    private var carryV = 0.0, carryH = 0.0, previous = 0.0
    private var flags = CGEventFlags()
    private var phased = true, started = false
    private static let phaseField = CGEventField(rawValue: 99)!   // kCGScrollWheelEventScrollPhase

    private static var now: Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }

    func add(v: Double, h: Double, settings: ScrollSettings, flags f: CGEventFlags) {
        queue.async { [self] in
            let t = Self.now
            vertical.add(v, at: t, settings.vertical.smooth)
            horizontal.add(h, at: t, settings.horizontal.mode == .smooth ? settings.horizontal.smooth : settings.vertical.smooth)
            flags = f
            phased = !(v != 0 ? settings.vertical.noBounce : settings.horizontal.noBounce)
            guard timer == nil else { return }
            previous = t - 1.0 / 120
            let source = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
            source.schedule(deadline: .now(), repeating: .nanoseconds(8_333_333), leeway: .nanoseconds(500_000))
            source.setEventHandler { [self] in frame() }
            timer = source
            source.resume()
        }
    }

    func stop() { queue.async { [self] in vertical.stop(); horizontal.stop(); finish() } }

    private func frame() {
        let t = Self.now, dt = min(0.05, t - previous)
        previous = t
        carryV += vertical.step(dt); carryH += horizontal.step(dt)
        let v = carryV.rounded(.towardZero), h = carryH.rounded(.towardZero)
        carryV -= v; carryH -= h
        if v != 0 || h != 0 {
            post(Int32(v), Int32(h), phase: started ? 2 : 1)
            started = true
        }
        if vertical.idle && horizontal.idle { finish() }
    }
    private func finish() {
        if started { post(0, 0, phase: 4) }
        started = false; carryV = 0; carryH = 0
        timer?.cancel(); timer = nil
    }
    private func post(_ v: Int32, _ h: Int32, phase: Int64) {
        guard phased || v != 0 || h != 0,
              let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: v, wheel2: h, wheel3: 0) else { return }
        e.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        if phased { e.setIntegerValueField(Self.phaseField, value: phase) }
        e.flags = flags
        Actions.post(e)
    }
}
