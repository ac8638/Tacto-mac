import Foundation
import CoreMIDI

// MARK: - Native Zero-Driver Virtual CoreMIDI Controller ("Tacto Virtual MIDI")
// Appears automatically inside Logic Pro, Ableton Live, GarageBand, MainStage, Reaper, Resolume & DJ apps.

public final class MacMIDIEngine {
    public static let shared = MacMIDIEngine()

    private var midiClient: MIDIClientRef = 0
    private var virtualSource: MIDIEndpointRef = 0
    private let midiLock = NSLock()
    private var ccValues: [Int: UInt8] = [:] // key = (channel << 8) | cc

    public private(set) var isReady: Bool = false

    private init() {
        setupVirtualMIDI()
    }

    private func setupVirtualMIDI() {
        var client: MIDIClientRef = 0
        let cStatus = MIDIClientCreate("Tacto MIDI Client" as CFString, nil, nil, &client)
        guard cStatus == noErr else {
            isReady = false
            return
        }
        self.midiClient = client

        var src: MIDIEndpointRef = 0
        let sStatus = MIDISourceCreate(client, "Tacto Virtual MIDI" as CFString, &src)
        if sStatus == noErr {
            self.virtualSource = src
            self.isReady = true
        } else {
            self.isReady = false
        }
    }

    private func sendRawBytes(_ bytes: [UInt8]) {
        guard isReady, virtualSource != 0, !bytes.isEmpty, bytes.count <= 3 else { return }
        var packetList = MIDIPacketList()
        let timeStamp: MIDITimeStamp = 0 // 0 = deliver immediately
        withUnsafeMutablePointer(to: &packetList) { listPtr in
            let pkt = MIDIPacketListInit(listPtr)
            _ = bytes.withUnsafeBufferPointer { bufPtr in
                MIDIPacketListAdd(listPtr, MemoryLayout<MIDIPacketList>.size, pkt, timeStamp, bytes.count, bufPtr.baseAddress!)
            }
            MIDIReceived(virtualSource, listPtr)
        }
    }

    public func sendControlChange(channel: Int, cc: Int, value: Int) {
        let ch = UInt8(max(1, min(16, channel)) - 1)
        let num = UInt8(max(0, min(127, cc)))
        let val = UInt8(max(0, min(127, value)))
        midiLock.lock()
        ccValues[(Int(ch) << 8) | Int(num)] = val
        midiLock.unlock()
        sendRawBytes([0xB0 | ch, num, val])
    }

    public func stepDialCC(channel: Int = 1, cc: Int = 1, delta: Int) -> Int {
        let ch = UInt8(max(1, min(16, channel)) - 1)
        let num = UInt8(max(0, min(127, cc)))
        let key = (Int(ch) << 8) | Int(num)
        midiLock.lock()
        let cur = Int(ccValues[key] ?? 64)
        let next = max(0, min(127, cur + delta))
        ccValues[key] = UInt8(next)
        midiLock.unlock()
        sendRawBytes([0xB0 | ch, num, UInt8(next)])
        return next
    }

    public func sendNoteTrigger(channel: Int, note: Int, velocity: Int = 110, durationMs: Int = 120) {
        let ch = UInt8(max(1, min(16, channel)) - 1)
        let n = UInt8(max(0, min(127, note)))
        let vel = UInt8(max(1, min(127, velocity)))
        sendRawBytes([0x90 | ch, n, vel])
        let delaySec = Double(max(25, min(2000, durationMs))) / 1000.0
        DispatchQueue.global(qos: .userInteractive).asyncAfter(deadline: .now() + delaySec) { [weak self] in
            self?.sendRawBytes([0x80 | ch, n, 0])
        }
    }

    public func sendNoteOn(channel: Int, note: Int, velocity: Int = 110) {
        let ch = UInt8(max(1, min(16, channel)) - 1)
        let n = UInt8(max(0, min(127, note)))
        let vel = UInt8(max(1, min(127, velocity)))
        sendRawBytes([0x90 | ch, n, vel])
    }

    public func sendNoteOff(channel: Int, note: Int) {
        let ch = UInt8(max(1, min(16, channel)) - 1)
        let n = UInt8(max(0, min(127, note)))
        sendRawBytes([0x80 | ch, n, 0])
    }

    public func executeAction(_ action: PadAction) -> String {
        let ch = action.midiChannel
        let num = action.midiNumber
        let val = action.midiValue
        if action.midiKind == "note" {
            sendNoteTrigger(channel: ch, note: num, velocity: max(1, val))
            return "MIDI Nota \(num) (Ch \(ch), Vel \(val))"
        } else {
            sendControlChange(channel: ch, cc: num, value: val)
            return "MIDI CC \(num) = \(val) (Ch \(ch))"
        }
    }
}
