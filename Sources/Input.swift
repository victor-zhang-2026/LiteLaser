import AppKit

struct ModifierChord {
    private var armed = true

    mutating func synchronize(with flags: CGEventFlags) {
        armed = flags.intersection([.maskAlternate, .maskShift]).isEmpty
    }

    mutating func consume(_ flags: CGEventFlags) -> Bool {
        let pair: CGEventFlags = [.maskAlternate, .maskShift]
        if flags.intersection(pair).isEmpty { armed = true }
        guard armed, flags.contains(pair) else { return false }
        armed = false
        return true
    }
}

// The run loop and both tap owners live on the main thread.
final class ListenTap {
    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private let receive: (CGEvent) -> Void
    private let resynchronize: () -> Void

    init?(types: [CGEventType], resynchronize: @escaping () -> Void,
          receive: @escaping (CGEvent) -> Void) {
        self.receive = receive
        self.resynchronize = resynchronize
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap,
                place: .tailAppendEventTap, options: .listenOnly, eventsOfInterest: mask,
                callback: { _, type, event, pointer in
                    if let pointer {
                        let tap = Unmanaged<ListenTap>.fromOpaque(pointer).takeUnretainedValue()
                        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                            if let port = tap.port {
                                CGEvent.tapEnable(tap: port, enable: true)
                                tap.resynchronize()
                            }
                        } else {
                            tap.receive(event)
                        }
                    }
                    return Unmanaged.passUnretained(event)
                }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return nil }
        self.port = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    deinit {
        if let port { CGEvent.tapEnable(tap: port, enable: false) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let port { CFMachPortInvalidate(port) }
    }
}
