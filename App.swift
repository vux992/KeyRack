// KeyRack: a MIDI sound module for iPhone and iPad.
// Built-in synthesized sounds, SoundFont import, effects, USB and Bluetooth MIDI.

import SwiftUI
import UIKit
import AVFoundation
import CoreMIDI
import CoreAudioKit
import UniformTypeIdentifiers
import os

// MARK: - Sound definitions

enum Kind { case analog, fm, organ, pluck, drums }

struct Tone {
    var kind = Kind.analog
    var gain: Float = 1
    // Loudness envelope, in seconds (sustain is 0...1)
    var attack: Float = 0.005, decay: Float = 0.5, sustain: Float = 0.7, release: Float = 0.2
    // Analog
    var pulse = false
    var detune: Float = 6          // cents
    var sub: Float = 0
    var noise: Float = 0
    var cutoff: Float = 2000       // Hz
    var reso: Float = 0.2          // 0...0.95
    var sweep: Float = 2           // octaves opened by the filter envelope
    var sweepTime: Float = 0.4
    // FM: two carrier/modulator pairs
    var ratio1: Float = 1, depth1: Float = 1
    var ratio2: Float = 1, depth2: Float = 0, mix2: Float = 0
    var depthTime: Float = 0.5, depthHold: Float = 0.2
    // Organ partials: 16', 8', 5 1/3', 4', 2 2/3', 2'
    var h1: Float = 0, h2: Float = 1, h3: Float = 0, h4: Float = 0, h5: Float = 0, h6: Float = 0
    // Pluck
    var bright: Float = 0.6, ring: Float = 0.996
}

struct Preset: Identifiable {
    let id: Int
    let group: String
    let name: String
    let tone: Tone
}

func makePresets() -> [Preset] {
    var list: [Preset] = []
    func add(_ group: String, _ name: String, _ edit: (inout Tone) -> Void) {
        var t = Tone()
        edit(&t)
        list.append(Preset(id: list.count, group: group, name: name, tone: t))
    }
    add("Keys", "Studio Keys") { $0.kind = .fm; $0.decay = 2.2; $0.sustain = 0; $0.release = 0.25; $0.ratio1 = 1; $0.depth1 = 1.7; $0.ratio2 = 3; $0.depth2 = 0.7; $0.mix2 = 0.3; $0.depthTime = 0.5; $0.depthHold = 0.15 }
    add("Keys", "Electric Tine") { $0.kind = .fm; $0.decay = 2.8; $0.sustain = 0; $0.release = 0.3; $0.ratio1 = 1; $0.depth1 = 0.8; $0.ratio2 = 14; $0.depth2 = 0.5; $0.mix2 = 0.45; $0.depthTime = 0.25; $0.depthHold = 0.1 }
    add("Keys", "Reed Piano") { $0.kind = .fm; $0.decay = 1.8; $0.sustain = 0.05; $0.ratio1 = 2; $0.depth1 = 1.3; $0.depthTime = 0.9; $0.depthHold = 0.35 }
    add("Keys", "Clavi Funk") { $0.pulse = true; $0.detune = 0; $0.decay = 0.7; $0.sustain = 0; $0.release = 0.06; $0.cutoff = 900; $0.reso = 0.5; $0.sweep = 2.6; $0.sweepTime = 0.18 }
    add("Organ", "Full Organ") { $0.kind = .organ; $0.gain = 0.6; $0.sustain = 1; $0.release = 0.05; $0.h1 = 0.8; $0.h2 = 1; $0.h3 = 0.6; $0.h4 = 0.7; $0.h5 = 0.4; $0.h6 = 0.5 }
    add("Organ", "Jazz Organ") { $0.kind = .organ; $0.gain = 0.7; $0.sustain = 1; $0.release = 0.04; $0.h1 = 1; $0.h2 = 1; $0.h3 = 0.9 }
    add("Organ", "Soft Flute Organ") { $0.kind = .organ; $0.attack = 0.04; $0.sustain = 1; $0.release = 0.15; $0.h2 = 1; $0.h4 = 0.35 }
    add("Accordion", "Musette") { $0.pulse = true; $0.gain = 0.7; $0.attack = 0.03; $0.sustain = 1; $0.release = 0.08; $0.detune = 16; $0.cutoff = 3200; $0.sweep = 0.3 }
    add("Accordion", "Dry Accordion") { $0.pulse = true; $0.gain = 0.7; $0.attack = 0.02; $0.sustain = 1; $0.release = 0.06; $0.detune = 3; $0.sub = 0.25; $0.cutoff = 2600; $0.sweep = 0.3 }
    add("Strings", "Warm Strings") { $0.attack = 0.25; $0.sustain = 0.9; $0.release = 0.6; $0.detune = 12; $0.cutoff = 1800; $0.sweep = 0.5; $0.sweepTime = 1.5 }
    add("Strings", "Fast Strings") { $0.attack = 0.05; $0.sustain = 0.9; $0.release = 0.3; $0.detune = 10; $0.cutoff = 2800; $0.sweep = 0.6 }
    add("Strings", "Slow Pad") { $0.attack = 0.9; $0.sustain = 1; $0.release = 1.6; $0.detune = 15; $0.sub = 0.3; $0.cutoff = 900; $0.sweep = 1; $0.sweepTime = 3 }
    add("Brass", "Brass Section") { $0.attack = 0.04; $0.sustain = 0.85; $0.release = 0.15; $0.detune = 9; $0.cutoff = 900; $0.sweep = 2; $0.sweepTime = 0.6 }
    add("Brass", "Synth Brass") { $0.attack = 0.015; $0.sustain = 0.8; $0.release = 0.2; $0.detune = 14; $0.cutoff = 1200; $0.reso = 0.35; $0.sweep = 2.4; $0.sweepTime = 0.45 }
    add("Plucked", "Nylon Guitar") { $0.kind = .pluck; $0.gain = 1.4; $0.decay = 5; $0.sustain = 0; $0.release = 0.15; $0.bright = 0.45; $0.ring = 0.995 }
    add("Plucked", "Steel Guitar") { $0.kind = .pluck; $0.gain = 1.2; $0.decay = 7; $0.sustain = 0; $0.release = 0.2; $0.bright = 0.8; $0.ring = 0.998 }
    add("Plucked", "Tamburica") { $0.kind = .pluck; $0.gain = 1.3; $0.decay = 1.6; $0.sustain = 0; $0.release = 0.1; $0.bright = 0.92; $0.ring = 0.99 }
    add("Bass", "Finger Bass") { $0.kind = .pluck; $0.gain = 1.7; $0.decay = 4; $0.sustain = 0; $0.release = 0.08; $0.bright = 0.3; $0.ring = 0.997 }
    add("Bass", "Synth Bass") { $0.detune = 4; $0.sub = 0.6; $0.decay = 0.6; $0.sustain = 0.6; $0.release = 0.08; $0.cutoff = 350; $0.reso = 0.45; $0.sweep = 2.6; $0.sweepTime = 0.25 }
    add("Lead", "Saw Lead") { $0.sustain = 0.9; $0.release = 0.12; $0.detune = 11; $0.cutoff = 4500; $0.sweep = 1 }
    add("Lead", "Hollow Lead") { $0.pulse = true; $0.sustain = 0.9; $0.release = 0.12; $0.detune = 2; $0.cutoff = 3000; $0.sweep = 0.8 }
    add("Bells", "Glass Bell") { $0.kind = .fm; $0.decay = 3.5; $0.sustain = 0; $0.release = 1.2; $0.ratio1 = 3.5; $0.depth1 = 2; $0.ratio2 = 7.1; $0.depth2 = 0.8; $0.mix2 = 0.3; $0.depthTime = 1.4; $0.depthHold = 0.1 }
    add("Bells", "Vibes") { $0.kind = .fm; $0.decay = 2.5; $0.sustain = 0; $0.release = 0.6; $0.ratio1 = 4; $0.depth1 = 0.6; $0.depthTime = 0.3; $0.depthHold = 0.05 }
    add("Drums", "Drum Kit") { $0.kind = .drums }
    return list
}

let presets = makePresets()

// MARK: - Synth (runs on the audio thread, so it never allocates or waits)

struct Voice {
    var on = false, released = false, pedalled = false
    var note = 0, age = 0
    var vel: Float = 0, level: Float = 0, stage = 0
    var mod: Float = 1
    var p1: Float = 0, p2: Float = 0, p3: Float = 0, p4: Float = 0
    var f1: Float = 0, f2: Float = 0
    var write = 0, length: Float = 0, last: Float = 0
    var seed: UInt32 = 1
    // Drums
    var dFreq: Float = 0, dSweep: Float = 0, dTone: Float = 0, dNoise: Float = 0, dHigh: Float = 0
    var tone = Tone()
}

@inline(__always) func rand(_ s: inout UInt32) -> Float {
    s = s &* 1664525 &+ 1013904223
    return Float(Int32(bitPattern: s)) / 2147483648
}

@inline(__always) func blep(_ p: Float, _ d: Float) -> Float {
    if p < d { let x = p / d; return x + x - x * x - 1 }
    if p > 1 - d { let x = (p - 1) / d; return x * x + x + x + 1 }
    return 0
}

@inline(__always) func saw(_ p: Float, _ d: Float) -> Float {
    let ramp: Float = 2 * p - 1
    return ramp - blep(p, d)
}

struct SynthParams {
    var drive: Float = 0, chorus: Float = 0, volume: Float = 0.8
}

final class Synth {
    private static let count = 32, ringSize = 4096, maxEvents = 512
    private let sr: Float
    private let voices: UnsafeMutablePointer<Voice>
    private let rings: UnsafeMutablePointer<Float>
    private let echo: UnsafeMutablePointer<Float>
    private let lock: UnsafeMutablePointer<os_unfair_lock>
    private let inbox: UnsafeMutablePointer<UInt32>
    private let work: UnsafeMutablePointer<UInt32>
    // Shared with other threads, guarded by lock
    private var inboxCount = 0
    private var nextTone = Tone()
    private var nextParams = SynthParams()
    // Audio thread only
    private var tone = Tone()
    private var params = SynthParams()
    private var pedal = false
    private var bend: Float = 0, wheel: Float = 0, expression: Float = 1, channelVolume: Float = 1
    private var clock = 0, lfo: Float = 0, chorusPhase: Float = 0, echoWrite = 0

    init(sampleRate: Double) {
        sr = Float(sampleRate)
        voices = .allocate(capacity: Synth.count)
        voices.initialize(repeating: Voice(), count: Synth.count)
        rings = .allocate(capacity: Synth.count * Synth.ringSize)
        rings.initialize(repeating: 0, count: Synth.count * Synth.ringSize)
        echo = .allocate(capacity: Synth.ringSize)
        echo.initialize(repeating: 0, count: Synth.ringSize)
        lock = .allocate(capacity: 1)
        lock.initialize(to: os_unfair_lock())
        inbox = .allocate(capacity: Synth.maxEvents)
        inbox.initialize(repeating: 0, count: Synth.maxEvents)
        work = .allocate(capacity: Synth.maxEvents)
        work.initialize(repeating: 0, count: Synth.maxEvents)
        for i in 0..<Synth.count { voices[i].seed = UInt32(i * 7919 + 1) }
    }

    // The synth lives as long as the app, so its buffers are never freed.

    func send(_ status: UInt8, _ a: UInt8, _ b: UInt8) {
        os_unfair_lock_lock(lock)
        if inboxCount < Synth.maxEvents {
            inbox[inboxCount] = UInt32(status) << 16 | UInt32(a) << 8 | UInt32(b)
            inboxCount += 1
        }
        os_unfair_lock_unlock(lock)
    }
    func set(tone t: Tone) { os_unfair_lock_lock(lock); nextTone = t; os_unfair_lock_unlock(lock) }
    func set(params p: SynthParams) { os_unfair_lock_lock(lock); nextParams = p; os_unfair_lock_unlock(lock) }

    private func handle(_ e: UInt32) {
        let status = Int(e >> 16 & 0xFF), a = Int(e >> 8 & 0x7F), b = Int(e & 0x7F)
        let isDrumChannel = status & 0x0F == 9
        switch status & 0xF0 {
        case 0x90 where b > 0: start(a, Float(b) / 127, drums: isDrumChannel)
        case 0x80, 0x90:
            for i in 0..<Synth.count where voices[i].on && voices[i].note == a && !voices[i].released && voices[i].tone.kind != .drums {
                if pedal { voices[i].pedalled = true } else { voices[i].released = true }
            }
        case 0xB0:
            switch a {
            case 1: wheel = Float(b) / 127
            case 7: channelVolume = Float(b) / 127
            case 11: expression = Float(b) / 127
            case 64:
                pedal = b >= 64
                if !pedal { for i in 0..<Synth.count where voices[i].pedalled { voices[i].released = true } }
            case 120: for i in 0..<Synth.count { voices[i].on = false }
            case 121: wheel = 0; bend = 0; expression = 1; pedal = false
            case 123:
                pedal = false
                for i in 0..<Synth.count { voices[i].released = true }
            default: break
            }
        case 0xE0: bend = (Float(b << 7 | a) - 8192) / 8192 * 2
        default: break
        }
    }

    private func start(_ note: Int, _ vel: Float, drums: Bool) {
        var pick = 0, best = Int.max
        for i in 0..<Synth.count {
            if !voices[i].on { pick = i; best = -1; break }
            let rank = voices[i].released ? voices[i].age : voices[i].age + 1_000_000_000
            if rank < best { best = rank; pick = i }
        }
        clock += 1
        var v = Voice()
        v.seed = voices[pick].seed &+ UInt32(clock)
        v.on = true; v.note = note; v.age = clock
        v.vel = 0.15 + 0.85 * vel * vel
        v.tone = tone
        if drums { v.tone = Tone(); v.tone.kind = .drums }
        if v.tone.kind == .pluck {
            let f = 440 * powf(2, Float(note - 69) / 12)
            let bright = v.tone.bright
            v.length = min(max(sr / f - (1 - bright) / bright, 4), Float(Synth.ringSize - 8))
            let ring = rings + pick * Synth.ringSize
            for k in 0..<Synth.ringSize { ring[k] = 0 }
            let n = Int(v.length) + 2
            for k in 0..<n { ring[k] = rand(&v.seed) * 0.6 }
            v.write = n
        }
        if v.tone.kind == .drums { drum(&v, note) }
        voices[pick] = v
    }

    private func drum(_ v: inout Voice, _ note: Int) {
        v.tone.sustain = 0; v.tone.attack = 0.001; v.tone.gain = 1.3
        switch note {
        case 35, 36: v.dFreq = 48; v.dSweep = 130; v.dTone = 1.5; v.tone.decay = 0.35
        case 37: v.dFreq = 800; v.dTone = 0.6; v.dNoise = 0.3; v.tone.decay = 0.05
        case 38, 40: v.dFreq = 185; v.dSweep = 60; v.dTone = 0.5; v.dNoise = 0.8; v.dHigh = 0.3; v.tone.decay = 0.2
        case 39: v.dNoise = 1; v.dHigh = 0.5; v.tone.decay = 0.16
        case 42, 44: v.dNoise = 0.6; v.dHigh = 0.95; v.tone.decay = 0.06
        case 46: v.dNoise = 0.6; v.dHigh = 0.95; v.tone.decay = 0.4
        case 41, 43, 45, 47, 48, 50: v.dFreq = 70 + Float(note - 41) * 13; v.dSweep = 70; v.dTone = 1.2; v.tone.decay = 0.35
        case 49, 52, 55, 57: v.dNoise = 0.7; v.dHigh = 0.85; v.tone.decay = 1.5
        case 51, 53, 59: v.dFreq = 2400; v.dTone = 0.1; v.dNoise = 0.35; v.dHigh = 0.95; v.tone.decay = 0.8
        case 54, 69, 70, 82: v.dNoise = 0.4; v.dHigh = 0.97; v.tone.decay = 0.08
        default: v.dFreq = 200 + Float(note % 24) * 22; v.dSweep = 30; v.dTone = 0.9; v.tone.decay = 0.14
        }
    }

    func render(_ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ n: Int) {
        var events = 0
        if os_unfair_lock_trylock(lock) {
            events = inboxCount
            for i in 0..<events { work[i] = inbox[i] }
            inboxCount = 0
            tone = nextTone
            params = nextParams
            os_unfair_lock_unlock(lock)
        }
        for i in 0..<events { handle(work[i]) }
        for i in 0..<n { left[i] = 0 }

        var done = 0
        while done < n {
            let m = min(32, n - done)
            lfo += 5.5 * Float(m) / sr
            if lfo > 1 { lfo -= 1 }
            let pitch = bend + wheel * 0.5 * sinf(lfo * 2 * .pi)
            for i in 0..<Synth.count where voices[i].on { run(i, left + done, m, pitch) }
            done += m
        }

        let out = params.volume * expression * channelVolume * 0.28
        let push = 1 + params.drive * 14, trim = 1 / (1 + params.drive * 3)
        let wet = params.chorus * 0.7, mask = Synth.ringSize - 1
        for i in 0..<n {
            var x = left[i] * out
            if params.drive > 0.001 { x = tanhf(x * push) * trim }
            echo[echoWrite] = x
            chorusPhase += 0.7 / sr
            if chorusPhase > 1 { chorusPhase -= 1 }
            let s = sinf(chorusPhase * 2 * .pi)
            left[i] = x + wet * tap(0.012 + 0.004 * s, mask)
            right[i] = x + wet * tap(0.012 - 0.004 * s, mask)
            echoWrite = (echoWrite + 1) & mask
        }
    }

    @inline(__always) private func tap(_ seconds: Float, _ mask: Int) -> Float {
        let d = seconds * sr, whole = Int(d), part = d - Float(whole)
        let a = echo[(echoWrite - whole) & mask], b = echo[(echoWrite - whole - 1) & mask]
        return a + (b - a) * part
    }

    private func run(_ index: Int, _ out: UnsafeMutablePointer<Float>, _ n: Int, _ pitch: Float) {
        var v = voices[index]
        let t = v.tone
        let f = 440 * powf(2, (Float(v.note - 69) + pitch) / 12)
        let step = min(f / sr, 0.45)
        let up = 1 / max(t.attack * sr, 1)
        let down = expf(-3 / max(t.decay * sr, 1))
        let off = expf(-4 / max(t.release * sr, 1))
        let modTime = t.kind == .fm ? t.depthTime : (t.kind == .drums ? 0.05 : t.sweepTime)
        let modDown = expf(-3 / max(modTime * sr, 1))
        let gain = v.vel * t.gain
        let tau = 2 * Float.pi

        // Filter settings, refreshed every block
        let touch: Float = 0.4 + 0.6 * v.vel
        let opened: Float = t.sweep * v.mod * touch
        let tracked: Float = Float(v.note - 60) / 24
        let wanted: Float = t.cutoff * powf(2, opened + tracked)
        let fc: Float = min(max(wanted, 30), sr * 0.45)
        let g = tanf(.pi * fc / sr), k = 2 - 2 * t.reso
        let a1 = 1 / (1 + g * (g + k)), a2 = g * a1, a3 = g * a2
        let s1 = step * powf(2, t.detune / 1200), s2 = step * powf(2, -t.detune / 1200)
        let ring = rings + index * Synth.ringSize, mask = Synth.ringSize - 1

        for i in 0..<n {
            if v.released { v.level *= off }
            else if v.stage == 0 { v.level += up; if v.level >= 1 { v.level = 1; v.stage = 1 } }
            else { v.level = t.sustain + (v.level - t.sustain) * down }
            v.mod *= modDown

            var x: Float = 0
            switch t.kind {
            case .analog:
                v.p1 += s1; if v.p1 >= 1 { v.p1 -= 1 }
                v.p2 += s2; if v.p2 >= 1 { v.p2 -= 1 }
                x = saw(v.p1, s1) + saw(v.p2, s2)
                if t.pulse {
                    var q = v.p1 + 0.5; if q >= 1 { q -= 1 }
                    var r = v.p2 + 0.5; if r >= 1 { r -= 1 }
                    x -= saw(q, s1) + saw(r, s2)
                }
                if t.sub > 0 {
                    v.p3 += step * 0.5; if v.p3 >= 1 { v.p3 -= 1 }
                    x += t.sub * 2 * sinf(v.p3 * tau)
                }
                if t.noise > 0 { x += t.noise * rand(&v.seed) }
                let e = x - v.f2
                let b = a1 * v.f1 + a2 * e, l = v.f2 + a2 * v.f1 + a3 * e
                v.f1 = 2 * b - v.f1; v.f2 = 2 * l - v.f2
                x = l * 0.5
            case .fm:
                v.p1 += step; if v.p1 >= 1 { v.p1 -= 1 }
                v.p2 += step * t.ratio1; if v.p2 >= 1 { v.p2 -= floorf(v.p2) }
                let depth = (t.depthHold + (1 - t.depthHold) * v.mod) * (0.3 + 0.9 * v.vel)
                x = sinf(v.p1 * tau + t.depth1 * depth * sinf(v.p2 * tau))
                if t.mix2 > 0 {
                    v.p3 += step * t.ratio2; if v.p3 >= 1 { v.p3 -= floorf(v.p3) }
                    x += t.mix2 * sinf(v.p1 * tau + t.depth2 * depth * sinf(v.p3 * tau))
                }
            case .organ:
                v.p1 += step * 0.5; if v.p1 >= 1 { v.p1 -= 1 }
                let w = v.p1 * tau
                x = t.h1 * sinf(w) + t.h2 * sinf(2 * w)
                if t.h3 > 0 { x += t.h3 * sinf(3 * w) }
                if t.h4 > 0 { x += t.h4 * sinf(4 * w) }
                if t.h5 > 0 { x += t.h5 * sinf(6 * w) }
                if t.h6 > 0 { x += t.h6 * sinf(8 * w) }
                x *= 0.6
            case .pluck:
                let len = min(max(v.length * powf(2, -pitch / 12), 4), Float(mask - 4))
                let whole = Int(len), part = len - Float(whole)
                let a = ring[(v.write - whole) & mask], b = ring[(v.write - whole - 1) & mask]
                v.last += t.bright * (a + (b - a) * part - v.last)
                x = v.last
                ring[v.write & mask] = x * t.ring
                v.write = (v.write + 1) & mask
            case .drums:
                v.p1 += (v.dFreq + v.dSweep * v.mod) / sr; if v.p1 >= 1 { v.p1 -= 1 }
                let r = rand(&v.seed)
                v.f1 += 0.25 * (r - v.f1)
                x = v.dTone * sinf(v.p1 * tau) + v.dNoise * (r - v.dHigh * v.f1)
            }
            out[i] += x * v.level * gain
        }
        if v.level < 0.0002 && (v.released || (v.stage == 1 && t.sustain < 0.0001)) { v.on = false }
        voices[index] = v
    }
}

// MARK: - Settings and audio engine

struct Settings: Codable {
    var preset = 0
    var drive: Float = 0, chorus: Float = 0.2, volume: Float = 0.8
    var low: Float = 0, mid: Float = 0, high: Float = 0
    var delayMix: Float = 0, delayTime: Float = 0.35, delayFeedback: Float = 35
    var reverbMix: Float = 18, reverbType = 1
    var channel = 0            // 0 means every channel
    var transpose = 0
    var fontFile = ""          // empty means the built-in sounds
    var fontProgram = 0
}

let reverbs: [(String, AVAudioUnitReverbPreset)] = [
    ("Room", .mediumRoom), ("Hall", .mediumHall), ("Large hall", .largeHall), ("Plate", .plate), ("Cathedral", .cathedral)
]

final class Rack: ObservableObject {
    @Published var s: Settings { didSet { apply(old: oldValue); save() } }
    @Published var fonts: [String] = []
    @Published var devices: [String] = []
    @Published var problem: String?
    @Published var lit = false

    private let engine = AVAudioEngine()
    private let sampler = AVAudioUnitSampler()
    private let mix = AVAudioMixerNode()
    private let eq = AVAudioUnitEQ(numberOfBands: 3)
    private let delay = AVAudioUnitDelay()
    private let reverb = AVAudioUnitReverb()
    private let limiter = AVAudioUnitEffect(audioComponentDescription: AudioComponentDescription(
        componentType: kAudioUnitType_Effect, componentSubType: kAudioUnitSubType_PeakLimiter,
        componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0))
    private let synth: Synth
    private var client = MIDIClientRef()
    private var port = MIDIPortRef()
    private var sources: [MIDIEndpointRef] = []
    // Read on the MIDI thread
    private var useFont = false
    private var channel = 0
    private var transpose = 0
    private var dimmer: DispatchWorkItem?

    init() {
        if let d = UserDefaults.standard.data(forKey: "settings"), let v = try? JSONDecoder().decode(Settings.self, from: d) { s = v } else { s = Settings() }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setPreferredSampleRate(48000)
        try? session.setPreferredIOBufferDuration(0.005)
        try? session.setActive(true)
        let rate = session.sampleRate > 0 ? session.sampleRate : 48000
        let synth = Synth(sampleRate: rate)
        self.synth = synth
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!
        let source = AVAudioSourceNode(format: format) { _, _, frames, data in
            let b = UnsafeMutableAudioBufferListPointer(data)
            if b.count > 1, let l = b[0].mData?.assumingMemoryBound(to: Float.self), let r = b[1].mData?.assumingMemoryBound(to: Float.self) {
                synth.render(l, r, Int(frames))
            }
            return noErr
        }
        let nodes: [AVAudioNode] = [source, sampler, mix, eq, delay, reverb, limiter]
        nodes.forEach { engine.attach($0) }
        engine.connect(source, to: mix, format: format)
        engine.connect(sampler, to: mix, format: format)
        engine.connect(mix, to: eq, format: format)
        engine.connect(eq, to: delay, format: format)
        engine.connect(delay, to: reverb, format: format)
        engine.connect(reverb, to: limiter, format: format)
        engine.connect(limiter, to: engine.mainMixerNode, format: format)
        let bands: [(AVAudioUnitEQFilterType, Float)] = [(.lowShelf, 120), (.parametric, 1000), (.highShelf, 6000)]
        for (i, b) in bands.enumerated() {
            eq.bands[i].filterType = b.0
            eq.bands[i].frequency = b.1
            eq.bands[i].bandwidth = 1.2
            eq.bands[i].bypass = false
        }
        if s.preset >= presets.count { s.preset = 0 }
        findFonts()
        reverb.loadFactoryPreset(reverbs[min(s.reverbType, reverbs.count - 1)].1)
        if !s.fontFile.isEmpty { loadFont() }
        apply(old: nil)
        startEngine()
        startMIDI()
        let center = NotificationCenter.default
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in self?.startEngine() }
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if type == AVAudioSession.InterruptionType.ended.rawValue { self?.startEngine() }
        }
    }

    func startEngine() {
        guard !engine.isRunning else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
        } catch { problem = "Audio couldn't start: \(error.localizedDescription)" }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(s) { UserDefaults.standard.set(d, forKey: "settings") }
    }

    private func apply(old: Settings?) {
        if old?.preset != s.preset { synth.set(tone: presets[s.preset].tone) }
        synth.set(params: SynthParams(drive: s.drive, chorus: s.chorus, volume: s.volume))
        sampler.volume = s.volume
        eq.bands[0].gain = s.low
        eq.bands[1].gain = s.mid
        eq.bands[2].gain = s.high
        delay.delayTime = TimeInterval(s.delayTime)
        delay.feedback = s.delayFeedback
        delay.wetDryMix = s.delayMix
        if let o = old, o.reverbType != s.reverbType { reverb.loadFactoryPreset(reverbs[s.reverbType].1) }
        reverb.wetDryMix = s.reverbMix
        if let o = old, o.transpose != s.transpose || o.channel != s.channel || o.fontFile != s.fontFile { panic() }
        channel = s.channel
        transpose = s.transpose
        if let o = old, o.fontFile != s.fontFile || o.fontProgram != s.fontProgram { loadFont() }
    }

    func panic() {
        for c in 0..<16 {
            play(0xB0 | UInt8(c), 64, 0)
            play(0xB0 | UInt8(c), 120, 0)
        }
    }

    // MARK: SoundFonts

    private var folder: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }

    func findFonts() {
        let all = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        fonts = all.filter { ["sf2", "dls"].contains(($0 as NSString).pathExtension.lowercased()) }.sorted()
    }

    func importFont(_ url: URL) {
        let open = url.startAccessingSecurityScopedResource()
        defer { if open { url.stopAccessingSecurityScopedResource() } }
        guard ["sf2", "dls"].contains(url.pathExtension.lowercased()) else { problem = "Choose a SoundFont file ending in .sf2 or .dls."; return }
        let target = folder.appendingPathComponent(url.lastPathComponent)
        do {
            if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
            try FileManager.default.copyItem(at: url, to: target)
            findFonts()
            s.fontProgram = 0
            s.fontFile = url.lastPathComponent
        } catch { problem = "That file couldn't be imported: \(error.localizedDescription)" }
    }

    private func loadFont() {
        guard !s.fontFile.isEmpty else { useFont = false; return }
        do {
            try sampler.loadSoundBankInstrument(at: folder.appendingPathComponent(s.fontFile), program: UInt8(s.fontProgram),
                                                bankMSB: UInt8(kAUSampler_DefaultMelodicBankMSB), bankLSB: UInt8(kAUSampler_DefaultBankLSB))
            useFont = true
        } catch {
            useFont = false
            problem = "Program \(s.fontProgram + 1) isn't in \(s.fontFile), so the built-in sound is playing."
        }
    }

    // MARK: MIDI

    /// Sends one message to whichever sound source is active. Channel 10 always plays the drum kit.
    func play(_ status: UInt8, _ a: UInt8, _ b: UInt8) {
        if useFont && status & 0x0F != 9 { sampler.sendMIDIEvent(status & 0xF0, data1: a, data2: b) }
        else { synth.send(status, a, b) }
    }

    private func receive(_ status: UInt8, _ a: UInt8, _ b: UInt8) {
        let ch = Int(status & 0x0F) + 1, type = status & 0xF0
        guard channel == 0 || channel == ch else { return }
        if type == 0xC0 {
            // Program changes from another keyboard's backing parts would be confusing, so they need a chosen channel.
            guard channel != 0 else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if self.s.fontFile.isEmpty { self.s.preset = Int(a) % presets.count } else { self.s.fontProgram = Int(a) }
            }
            return
        }
        var note = a
        if (type == 0x80 || type == 0x90) && ch != 10 { note = UInt8(min(max(Int(a) + transpose, 0), 127)) }
        play(status, note, b)
        if type == 0x90 && b > 0 { DispatchQueue.main.async { [weak self] in self?.flash() } }
    }

    private func flash() {
        if !lit { lit = true }
        dimmer?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.lit = false }
        dimmer = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: w)
    }

    private func startMIDI() {
        MIDIClientCreateWithBlock("KeyRack" as CFString, &client) { [weak self] note in
            if note.pointee.messageID == .msgSetupChanged { DispatchQueue.main.async { self?.connectAll() } }
        }
        let result = MIDIInputPortCreateWithProtocol(client, "In" as CFString, ._1_0, &port) { [weak self] list, _ in
            // Layout: protocol (4 bytes), packet count (4), then packets of time (8), word count (4), words.
            let base = UnsafeRawPointer(list)
            let packets = base.loadUnaligned(fromByteOffset: 4, as: UInt32.self)
            var at = 8
            for _ in 0..<packets {
                let words = Int(base.loadUnaligned(fromByteOffset: at + 8, as: UInt32.self))
                var w = 0
                while w < words {
                    let word = base.loadUnaligned(fromByteOffset: at + 12 + w * 4, as: UInt32.self)
                    let kind = word >> 28
                    if kind == 2 { self?.receive(UInt8(word >> 16 & 0xFF), UInt8(word >> 8 & 0x7F), UInt8(word & 0x7F)) }
                    w += kind < 3 ? 1 : (kind < 5 ? 2 : (kind == 5 ? 4 : 1))
                }
                at += 12 + words * 4
            }
        }
        if result != noErr { problem = "MIDI couldn't start (error \(result))." }
        connectAll()
    }

    func connectAll() {
        for e in sources { MIDIPortDisconnectSource(port, e) }
        sources = []
        var names: [String] = []
        for i in 0..<MIDIGetNumberOfSources() {
            let e = MIDIGetSource(i)
            guard e != 0, MIDIPortConnectSource(port, e, nil) == noErr else { continue }
            sources.append(e)
            var name: Unmanaged<CFString>?
            MIDIObjectGetStringProperty(e, kMIDIPropertyDisplayName, &name)
            names.append((name?.takeRetainedValue() as String?) ?? "MIDI device")
        }
        devices = names
    }
}

// MARK: - Touch keyboard

final class KeysView: UIView {
    var play: ((UInt8, UInt8, UInt8) -> Void)?
    var first = 48 { didSet { if first != oldValue { releaseAll(); setNeedsDisplay() } } }
    private var held: [UITouch: Int] = [:]
    private let whites = [0, 2, 4, 5, 7, 9, 11]
    private var whiteCount: Int { bounds.width > 600 ? 15 : 10 }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        contentMode = .redraw
        backgroundColor = .black
        isAccessibilityElement = true
        accessibilityLabel = "Piano keys"
        accessibilityTraits = .allowsDirectInteraction
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    private func white(_ i: Int) -> Int { first + i / 7 * 12 + whites[i % 7] }
    private func hasBlack(_ i: Int) -> Bool { [0, 1, 3, 4, 5].contains(i % 7) }
    private func blackRect(_ i: Int) -> CGRect {
        let w = bounds.width / CGFloat(whiteCount)
        return CGRect(x: w * CGFloat(i + 1) - w * 0.31, y: 0, width: w * 0.62, height: bounds.height * 0.6)
    }

    override func draw(_ rect: CGRect) {
        let w = bounds.width / CGFloat(whiteCount), down = Set(held.values)
        let accent = UIColor(red: 0.98, green: 0.42, blue: 0.24, alpha: 1)
        for i in 0..<whiteCount {
            let r = CGRect(x: w * CGFloat(i) + 1, y: 0, width: w - 2, height: bounds.height)
            (down.contains(white(i)) ? accent : UIColor(white: 0.96, alpha: 1)).setFill()
            UIBezierPath(roundedRect: r, byRoundingCorners: [.bottomLeft, .bottomRight], cornerRadii: CGSize(width: 6, height: 6)).fill()
            if i % 7 == 0 {
                let label = "C\(white(i) / 12 - 1)" as NSString
                label.draw(at: CGPoint(x: r.minX + 6, y: r.maxY - 22), withAttributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.darkGray])
            }
        }
        for i in 0..<whiteCount where hasBlack(i) {
            (down.contains(white(i) + 1) ? accent : UIColor(white: 0.1, alpha: 1)).setFill()
            UIBezierPath(roundedRect: blackRect(i), byRoundingCorners: [.bottomLeft, .bottomRight], cornerRadii: CGSize(width: 4, height: 4)).fill()
        }
    }

    private func note(at p: CGPoint) -> Int? {
        guard bounds.contains(p) else { return nil }
        for i in 0..<whiteCount where hasBlack(i) && blackRect(i).contains(p) { return white(i) + 1 }
        return white(min(Int(p.x / (bounds.width / CGFloat(whiteCount))), whiteCount - 1))
    }
    private func press(_ t: UITouch) {
        let p = t.location(in: self), n = note(at: p)
        if held[t] == n { return }
        lift(t)
        if let n = n, (0...127).contains(n) {
            held[t] = n
            play?(0x90, UInt8(n), UInt8(min(max(45 + 80 * p.y / bounds.height, 1), 127)))
        }
        setNeedsDisplay()
    }
    private func lift(_ t: UITouch) {
        if let n = held.removeValue(forKey: t), !held.values.contains(n) { play?(0x80, UInt8(n), 0) }
        setNeedsDisplay()
    }
    private func releaseAll() { Array(held.keys).forEach(lift) }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { touches.forEach(press) }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { touches.forEach(press) }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { touches.forEach(lift) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { touches.forEach(lift) }
}

struct Keys: UIViewRepresentable {
    let rack: Rack
    let first: Int
    func makeUIView(context: Context) -> KeysView {
        let v = KeysView()
        v.first = first
        v.play = { [weak rack] a, b, c in rack?.play(a, b, c) }
        return v
    }
    func updateUIView(_ v: KeysView, context: Context) { v.first = first }
}

struct BluetoothPicker: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UINavigationController {
        UINavigationController(rootViewController: CABTMIDICentralViewController())
    }
    func updateUIViewController(_ c: UINavigationController, context: Context) {}
}

// MARK: - Screens

@main
struct KeyRackApp: App {
    @StateObject private var rack = Rack()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Main(rack: rack)
                .preferredColorScheme(.dark)
                .tint(Color(red: 0.98, green: 0.42, blue: 0.24))
                .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        }
        .onChange(of: phase) { p in
            if p == .active { rack.startEngine(); rack.connectAll() }
        }
    }
}

struct Main: View {
    @ObservedObject var rack: Rack
    @State private var tab = 0
    @State private var octave = 4

    var title: String { rack.s.fontFile.isEmpty ? presets[rack.s.preset].name : "\(rack.s.fontFile), program \(rack.s.fontProgram + 1)" }
    var status: String { rack.devices.isEmpty ? "No MIDI keyboard connected" : rack.devices.joined(separator: ", ") }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.title2.bold()).lineLimit(1)
                    Text(status).font(.subheadline).foregroundColor(.secondary).lineLimit(1)
                }
                Spacer()
                Circle().fill(rack.lit ? Color.accentColor : Color.gray.opacity(0.4)).frame(width: 14, height: 14)
                    .accessibilityLabel("MIDI activity")
                Button("Panic") { rack.panic() }.buttonStyle(.bordered)
            }
            .padding(.horizontal).padding(.vertical, 8)
            Picker("Section", selection: $tab) {
                Text("Sounds").tag(0)
                Text("Effects").tag(1)
                Text("MIDI").tag(2)
            }
            .pickerStyle(.segmented).padding(.horizontal)
            Group {
                if tab == 0 { Sounds(rack: rack) } else if tab == 1 { Effects(rack: rack) } else { Midi(rack: rack) }
            }
            .frame(maxHeight: .infinity)
            HStack {
                Stepper("Octave \(octave)", value: $octave, in: 1...7)
            }
            .padding(.horizontal).padding(.vertical, 4)
            Keys(rack: rack, first: (octave + 1) * 12).frame(height: 150)
        }
        .alert("KeyRack", isPresented: Binding(get: { rack.problem != nil }, set: { if !$0 { rack.problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(rack.problem ?? "") }
    }
}

struct Sounds: View {
    @ObservedObject var rack: Rack
    @State private var importing = false
    private var groups: [String] {
        var seen: [String] = []
        for p in presets where !seen.contains(p.group) { seen.append(p.group) }
        return seen
    }
    var body: some View {
        List {
            Section {
                ForEach(rack.fonts, id: \.self) { f in
                    row(f, rack.s.fontFile == f) { rack.s.fontFile = f }
                }
                if !rack.s.fontFile.isEmpty {
                    Stepper("Program \(rack.s.fontProgram + 1)", value: $rack.s.fontProgram, in: 0...127)
                }
                Button("Import SoundFont") { importing = true }
            } header: { Text("SoundFonts") } footer: { Text("Add .sf2 files for sampled pianos, strings and other real instruments.") }
            ForEach(groups, id: \.self) { g in
                Section(g) {
                    ForEach(presets.filter { $0.group == g }) { p in
                        row(p.name, rack.s.fontFile.isEmpty && rack.s.preset == p.id) {
                            rack.s.preset = p.id
                            rack.s.fontFile = ""
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { r in
            if case .success(let url) = r { rack.importFont(url) }
        }
    }
    private func row(_ name: String, _ on: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            HStack {
                Text(name).foregroundColor(.primary)
                Spacer()
                if on { Image(systemName: "checkmark").foregroundColor(.accentColor) }
            }
        }
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct Knob: View {
    let name: String
    @Binding var value: Float
    let range: ClosedRange<Float>
    let text: (Float) -> String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack { Text(name); Spacer(); Text(text(value)).foregroundColor(.secondary).monospacedDigit() }
            Slider(value: $value, in: range).accessibilityLabel(name)
        }
    }
}

struct Effects: View {
    @ObservedObject var rack: Rack
    private let unit: (Float) -> String = { "\(Int(($0 * 100).rounded()))%" }
    private let percent: (Float) -> String = { "\(Int($0.rounded()))%" }
    private let db: (Float) -> String = { String(format: "%+.0f dB", $0) }
    var body: some View {
        Form {
            Section("Level") { Knob(name: "Volume", value: $rack.s.volume, range: 0...1, text: unit) }
            Section {
                Knob(name: "Drive", value: $rack.s.drive, range: 0...1, text: unit)
                Knob(name: "Chorus", value: $rack.s.chorus, range: 0...1, text: unit)
            } header: { Text("Color") } footer: { Text("Drive and chorus work on the built-in sounds only.") }
            Section("Equalizer") {
                Knob(name: "Low", value: $rack.s.low, range: -12...12, text: db)
                Knob(name: "Mid", value: $rack.s.mid, range: -12...12, text: db)
                Knob(name: "High", value: $rack.s.high, range: -12...12, text: db)
            }
            Section("Delay") {
                Knob(name: "Mix", value: $rack.s.delayMix, range: 0...60, text: percent)
                Knob(name: "Time", value: $rack.s.delayTime, range: 0.05...1.2) { "\(Int($0 * 1000)) ms" }
                Knob(name: "Repeats", value: $rack.s.delayFeedback, range: 0...85, text: percent)
            }
            Section("Reverb") {
                Picker("Space", selection: $rack.s.reverbType) {
                    ForEach(0..<reverbs.count, id: \.self) { Text(reverbs[$0].0).tag($0) }
                }
                Knob(name: "Mix", value: $rack.s.reverbMix, range: 0...70, text: percent)
            }
        }
    }
}

struct Midi: View {
    @ObservedObject var rack: Rack
    @State private var bluetooth = false
    var body: some View {
        Form {
            Section {
                if rack.devices.isEmpty { Text("Nothing connected yet").foregroundColor(.secondary) }
                ForEach(Array(rack.devices.enumerated()), id: \.offset) { Text($0.element) }
                Button("Find Bluetooth keyboards") { bluetooth = true }
                Button("Refresh") { rack.connectAll() }
            } header: { Text("Connected") } footer: { Text("USB keyboards appear here by themselves when you plug them in.") }
            Section {
                Picker("Channel", selection: $rack.s.channel) {
                    Text("All").tag(0)
                    ForEach(1..<17, id: \.self) { Text("\($0)").tag($0) }
                }
                Stepper("Transpose \(rack.s.transpose)", value: $rack.s.transpose, in: -24...24)
            } header: { Text("Input") } footer: { Text("If your keyboard also sends its backing tracks, choose only the channel you play on. Channel 10 plays drums.") }
        }
        .sheet(isPresented: $bluetooth, onDismiss: { rack.connectAll() }) { BluetoothPicker() }
    }
}
