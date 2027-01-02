import Foundation
import AppKit
import EventKit

// MARK: - 1. Native Home Assistant Engine (Lights, Smart Plugs, Switches & Scenes)

public final class HomeAssistantEngine {
    public static let shared = HomeAssistantEngine()

    private let lock = NSLock()
    private var lastPoll: TimeInterval = 0
    private var isOnline: Bool = false
    private var cachedEntities: [HomeAssistantEntityItem] = []

    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 4.0
        return URLSession(configuration: cfg)
    }()

    private init() {}

    private func normalizedHAURL(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "" }
        if !s.lowercased().hasPrefix("http://") && !s.lowercased().hasPrefix("https://") {
            s = "http://" + s
        }
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }

    public func pollAndCollectSnapshot(config: AppConfig, force: Bool = false) -> (configured: Bool, online: Bool, entities: [HomeAssistantEntityItem]) {
        let base = normalizedHAURL(config.effectiveHAURL)
        let tok = config.effectiveHAToken
        let configured = config.effectiveHAEnabled && !base.isEmpty && !tok.isEmpty
        guard configured else {
            return (false, false, [])
        }

        let now = Date().timeIntervalSince1970
        lock.lock()
        let shouldPoll = force || (now - lastPoll >= 3.0)
        if shouldPoll { lastPoll = now }
        let snap = (true, isOnline, cachedEntities)
        lock.unlock()

        if shouldPoll, let url = URL(string: "\(base)/api/states") {
            var req = URLRequest(url: url, timeoutInterval: 4.0)
            req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization")
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")

            session.dataTask(with: req) { [weak self] data, resp, err in
                guard let self = self else { return }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                guard err == nil, code == 200,
                      let data = data,
                      let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                    self.lock.lock()
                    self.isOnline = false
                    self.lock.unlock()
                    return
                }

                let supportedDomains: [String] = ["light", "switch", "scene", "script", "fan", "input_boolean", "cover"]
                var parsed: [HomeAssistantEntityItem] = []

                for obj in arr {
                    guard let eid = obj["entity_id"] as? String,
                          let dot = eid.firstIndex(of: ".") else { continue }
                    let domain = String(eid[..<dot]).lowercased()
                    guard supportedDomains.contains(domain) else { continue }

                    let state = ((obj["state"] as? String) ?? "unknown").lowercased()
                    if state == "unavailable" { continue }
                    let attrs = (obj["attributes"] as? [String: Any]) ?? [:]
                    let friendly = (attrs["friendly_name"] as? String) ?? eid
                    let isOn = (state == "on" || state == "open" || state == "playing")

                    var briPct: Int? = nil
                    if let rawBri = (attrs["brightness"] as? NSNumber)?.doubleValue {
                        briPct = max(1, min(100, Int(round((rawBri / 255.0) * 100.0))))
                    }
                    parsed.append(HomeAssistantEntityItem(
                        entityId: eid,
                        name: friendly,
                        domain: domain,
                        state: state,
                        isOn: isOn,
                        brightnessPct: briPct
                    ))
                }

                // Order lights -> switches/plugs -> scenes/scripts, then alphabetically
                let rank: [String: Int] = ["light": 0, "switch": 1, "fan": 2, "cover": 3, "input_boolean": 4, "scene": 5, "script": 6]
                parsed.sort { a, b in
                    let ra = rank[a.domain] ?? 9
                    let rb = rank[b.domain] ?? 9
                    if ra != rb { return ra < rb }
                    return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
                }
                if parsed.count > 28 {
                    parsed = Array(parsed.prefix(28))
                }

                self.lock.lock()
                self.isOnline = true
                self.cachedEntities = parsed
                self.lock.unlock()
            }.resume()
        }

        return snap
    }

    public func entityState(for entityId: String) -> HomeAssistantEntityItem? {
        let clean = entityId.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !clean.isEmpty else { return nil }
        lock.lock()
        let match = cachedEntities.first(where: { $0.entityId.lowercased() == clean })
        lock.unlock()
        return match
    }

    @discardableResult
    public func executeButtonAction(action: PadAction, config: AppConfig) -> String {
        let eid = action.haEntityId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !eid.isEmpty else { return "Home Assistant: Indica un entity_id (ej. light.salon)" }
        let op: String
        switch action.haOperation {
        case .toggle: op = "toggle"
        case .turnOn: op = "turnOn"
        case .turnOff: op = "turnOff"
        case .activateScene: op = "activateScene"
        }
        return executeEntityService(entityId: eid, op: op, brightnessPct: action.haBrightnessPct, config: config)
    }

    @discardableResult
    public func executeEntityService(entityId: String, op: String, brightnessPct: Int? = nil, config: AppConfig) -> String {
        let base = normalizedHAURL(config.effectiveHAURL)
        let tok = config.effectiveHAToken
        guard !base.isEmpty && !tok.isEmpty else {
            return "Configura URL y Token de Home Assistant en Tacto Studio"
        }
        let eid = entityId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !eid.isEmpty else { return "Entidad vacía" }
        let domain = eid.components(separatedBy: ".").first?.lowercased() ?? "homeassistant"

        let serviceDomain: String
        let serviceName: String
        var payload: [String: Any] = ["entity_id": eid]

        if domain == "scene" {
            serviceDomain = "scene"
            serviceName = "turn_on"
        } else if domain == "script" {
            serviceDomain = "script"
            serviceName = "turn_on"
        } else {
            switch op {
            case "turnOn":
                serviceDomain = (domain == "light") ? "light" : "homeassistant"
                serviceName = "turn_on"
                if domain == "light", let b = brightnessPct, b > 0 {
                    payload["brightness_pct"] = max(1, min(100, b))
                }
            case "turnOff":
                serviceDomain = "homeassistant"
                serviceName = "turn_off"
            case "setBrightness":
                serviceDomain = "light"
                serviceName = "turn_on"
                payload["brightness_pct"] = max(1, min(100, brightnessPct ?? 80))
            default: // "toggle"
                serviceDomain = "homeassistant"
                serviceName = "toggle"
            }
        }

        // Optimistic instant local feedback (<15ms!)
        lock.lock()
        if let idx = cachedEntities.firstIndex(where: { $0.entityId.lowercased() == eid.lowercased() }) {
            if op == "turnOn" || op == "setBrightness" {
                cachedEntities[idx].isOn = true
                cachedEntities[idx].state = "on"
                if let b = brightnessPct { cachedEntities[idx].brightnessPct = b }
            } else if op == "turnOff" {
                cachedEntities[idx].isOn = false
                cachedEntities[idx].state = "off"
            } else if domain != "scene" && domain != "script" {
                cachedEntities[idx].isOn.toggle()
                cachedEntities[idx].state = cachedEntities[idx].isOn ? "on" : "off"
            }
        }
        lock.unlock()

        if let url = URL(string: "\(base)/api/services/\(serviceDomain)/\(serviceName)"),
           let body = try? JSONSerialization.data(withJSONObject: payload) {
            var req = URLRequest(url: url, timeoutInterval: 5.0)
            req.httpMethod = "POST"
            req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization")
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = body

            session.dataTask(with: req) { [weak self] _, _, _ in
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.35) {
                    _ = self?.pollAndCollectSnapshot(config: config, force: true)
                }
            }.resume()
        }

        return "Home Assistant → \(eid) (\(serviceName))"
    }

    // MARK: - Explicit Connection Probe for Tab 04 ("Probar conexión")

    public func testConnection(config: AppConfig, completion: @escaping (_ ok: Bool, _ message: String) -> Void) {
        let base = normalizedHAURL(config.effectiveHAURL)
        let tok = config.effectiveHAToken
        guard !base.isEmpty else {
            DispatchQueue.main.async {
                completion(false, "Introduce la URL de Home Assistant (ej. http://homeassistant.local:8123)")
            }
            return
        }
        guard !tok.isEmpty else {
            DispatchQueue.main.async {
                completion(false, "Falta el Token Bearer de larga duración de Home Assistant")
            }
            return
        }
        guard let url = URL(string: "\(base)/api/states") else {
            DispatchQueue.main.async {
                completion(false, "URL de Home Assistant inválida (\(base))")
            }
            return
        }

        var req = URLRequest(url: url, timeoutInterval: 4.5)
        req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        session.dataTask(with: req) { [weak self] data, resp, err in
            if let err = err {
                DispatchQueue.main.async {
                    completion(false, "No responde Home Assistant en \(base) (\(err.localizedDescription))")
                }
                return
            }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 401 || code == 403 {
                DispatchQueue.main.async {
                    completion(false, "Token Bearer rechazado por Home Assistant (HTTP \(code))")
                }
                return
            }
            guard code == 200,
                  let data = data,
                  let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                DispatchQueue.main.async {
                    completion(false, "Respuesta inesperada de Home Assistant en \(base) (HTTP \(code))")
                }
                return
            }

            let supportedDomains: Set<String> = ["light", "switch", "scene", "script", "fan", "input_boolean", "cover"]
            var controllable = 0
            for obj in arr {
                if let eid = obj["entity_id"] as? String,
                   let dot = eid.firstIndex(of: ".") {
                    let dom = String(eid[..<dot]).lowercased()
                    let st = ((obj["state"] as? String) ?? "").lowercased()
                    if supportedDomains.contains(dom) && st != "unavailable" {
                        controllable += 1
                    }
                }
            }
            _ = self?.pollAndCollectSnapshot(config: config, force: true)
            DispatchQueue.main.async {
                completion(true, "Home Assistant OK · \(controllable) entidades controlables (\(arr.count) totales)")
            }
        }.resume()
    }
}

// MARK: - 2. Native macOS Calendar & Reminders Engine (EventKit · Zero Unsolicited Prompts)

public final class MacAgendaEngine {
    public static let shared = MacAgendaEngine()

    private let store = EKEventStore()
    private let lock = NSLock()
    private var lastEventsFetch: TimeInterval = 0
    private var lastRemindersFetch: TimeInterval = 0
    private var remindersFetchInFlight: Bool = false

    private var cachedEvents: [CalendarAgendaItem] = []
    private var cachedReminders: [MacReminderItem] = []

    private init() {}

    public func calendarAuthStatusString() -> String {
        let st = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14.0, *) {
            if st == .fullAccess || st.rawValue == 3 { return "authorized" }
        } else if st == .authorized {
            return "authorized"
        }
        if st == .denied || st == .restricted { return "denied" }
        return "notDetermined"
    }

    public func remindersAuthStatusString() -> String {
        let st = EKEventStore.authorizationStatus(for: .reminder)
        if #available(macOS 14.0, *) {
            if st == .fullAccess || st.rawValue == 3 { return "authorized" }
        } else if st == .authorized {
            return "authorized"
        }
        if st == .denied || st == .restricted { return "denied" }
        return "notDetermined"
    }

    public func requestCalendarPermissionExplicitly() {
        let cur = calendarAuthStatusString()
        if cur == "denied" {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                DispatchQueue.main.async { NSWorkspace.shared.open(url) }
            }
            return
        }
        if #available(macOS 14.0, *) {
            store.requestFullAccessToEvents { [weak self] ok, _ in
                if ok {
                    self?.lock.lock(); self?.lastEventsFetch = 0; self?.lock.unlock()
                }
            }
        } else {
            store.requestAccess(to: .event) { [weak self] ok, _ in
                if ok {
                    self?.lock.lock(); self?.lastEventsFetch = 0; self?.lock.unlock()
                }
            }
        }
    }

    public func requestRemindersPermissionExplicitly() {
        let cur = remindersAuthStatusString()
        if cur == "denied" {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders") {
                DispatchQueue.main.async { NSWorkspace.shared.open(url) }
            }
            return
        }
        if #available(macOS 14.0, *) {
            store.requestFullAccessToReminders { [weak self] ok, _ in
                if ok {
                    self?.lock.lock(); self?.lastRemindersFetch = 0; self?.lock.unlock()
                }
            }
        } else {
            store.requestAccess(to: .reminder) { [weak self] ok, _ in
                if ok {
                    self?.lock.lock(); self?.lastRemindersFetch = 0; self?.lock.unlock()
                }
            }
        }
    }

    public func collectSnapshot(hasCalendarWidget: Bool, hasRemindersWidget: Bool) -> (
        calAuth: String, events: [CalendarAgendaItem],
        remAuth: String, reminders: [MacReminderItem]
    ) {
        let calAuth = calendarAuthStatusString()
        let remAuth = remindersAuthStatusString()
        let now = Date().timeIntervalSince1970

        if calAuth == "authorized" && (hasCalendarWidget || now - lastEventsFetch >= 45.0) {
            lock.lock()
            let needCal = (now - lastEventsFetch >= 20.0)
            if needCal { lastEventsFetch = now }
            lock.unlock()
            if needCal {
                refreshUpcomingEvents()
            }
        }

        if remAuth == "authorized" && hasRemindersWidget {
            lock.lock()
            let needRem = !remindersFetchInFlight && (now - lastRemindersFetch >= 15.0)
            if needRem {
                lastRemindersFetch = now
                remindersFetchInFlight = true
            }
            lock.unlock()
            if needRem {
                refreshIncompleteReminders()
            }
        }

        lock.lock()
        let evs = cachedEvents
        let rems = cachedReminders
        lock.unlock()
        return (calAuth, evs, remAuth, rems)
    }

    private func refreshUpcomingEvents() {
        let nowDate = Date()
        let start = nowDate.addingTimeInterval(-900)
        let end = Calendar.current.date(byAdding: .day, value: 7, to: nowDate) ?? nowDate.addingTimeInterval(7 * 86400)
        let pred = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let rawEvents = store.events(matching: pred)
            .filter { $0.endDate > nowDate }
            .sorted { $0.startDate < $1.startDate }

        let timeFmt = DateFormatter()
        timeFmt.dateFormat = "HH:mm"
        let dayFmt = DateFormatter()
        dayFmt.locale = Locale(identifier: "es_ES")
        dayFmt.dateFormat = "EEE d"

        let cal = Calendar.current
        var built: [CalendarAgendaItem] = []

        for ev in rawEvents.prefix(8) {
            let isNow = (ev.startDate <= nowDate && ev.endDate > nowDate)
            let timeLbl: String
            if ev.isAllDay {
                timeLbl = cal.isDateInToday(ev.startDate) ? "Hoy · Todo el día" : "\(dayFmt.string(from: ev.startDate)) · Todo el día"
            } else if cal.isDateInToday(ev.startDate) {
                timeLbl = "\(timeFmt.string(from: ev.startDate)) – \(timeFmt.string(from: ev.endDate))"
            } else if cal.isDateInTomorrow(ev.startDate) {
                timeLbl = "Mañana \(timeFmt.string(from: ev.startDate))"
            } else {
                timeLbl = "\(dayFmt.string(from: ev.startDate)) · \(timeFmt.string(from: ev.startDate))"
            }

            let relLbl: String
            if isNow {
                relLbl = "AHORA"
            } else {
                let mins = Int(round(ev.startDate.timeIntervalSince(nowDate) / 60.0))
                if mins <= 0 { relLbl = "AHORA" }
                else if mins < 60 { relLbl = "en \(mins)m" }
                else if mins < 1440 { relLbl = "en \(mins / 60)h" }
                else { relLbl = "+\(mins / 1440)d" }
            }

            let hex = Self.hexString(from: ev.calendar?.cgColor) ?? "#2EE6D6"
            let joinURL = Self.extractVideoMeetingURL(event: ev)

            built.append(CalendarAgendaItem(
                id: ev.eventIdentifier ?? UUID().uuidString,
                title: (ev.title ?? "Evento").isEmpty ? "Evento" : (ev.title ?? "Evento"),
                timeLabel: timeLbl,
                relativeLabel: relLbl,
                colorHex: hex,
                isNow: isNow,
                meetingURL: joinURL
            ))
        }

        lock.lock()
        cachedEvents = built
        lock.unlock()
    }

    private func refreshIncompleteReminders() {
        let pred = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        store.fetchReminders(matching: pred) { [weak self] list in
            guard let self = self else { return }
            let items = (list ?? [])
            let nowDate = Date()
            let cal = Calendar.current
            let fmt = DateFormatter()
            fmt.locale = Locale(identifier: "es_ES")
            fmt.dateFormat = "d MMM HH:mm"

            let sorted = items.sorted { a, b in
                let da = a.dueDateComponents.flatMap { cal.date(from: $0) } ?? Date.distantFuture
                let db = b.dueDateComponents.flatMap { cal.date(from: $0) } ?? Date.distantFuture
                if da != db { return da < db }
                let pa = a.priority == 0 ? 99 : a.priority
                let pb = b.priority == 0 ? 99 : b.priority
                return pa < pb
            }

            var built: [MacReminderItem] = []
            for rem in sorted.prefix(12) {
                var dueStr = ""
                var overdue = false
                if let comps = rem.dueDateComponents, let d = cal.date(from: comps) {
                    overdue = d < nowDate
                    if cal.isDateInToday(d) {
                        let tf = DateFormatter(); tf.dateFormat = "HH:mm"
                        dueStr = comps.hour != nil ? "Hoy \(tf.string(from: d))" : "Hoy"
                    } else if cal.isDateInTomorrow(d) {
                        dueStr = "Mañana"
                    } else {
                        dueStr = fmt.string(from: d)
                    }
                }
                built.append(MacReminderItem(
                    id: rem.calendarItemIdentifier,
                    title: rem.title ?? "Recordatorio",
                    dueLabel: dueStr,
                    listName: rem.calendar?.title ?? "Recordatorios",
                    isOverdue: overdue,
                    priority: rem.priority
                ))
            }

            self.lock.lock()
            self.cachedReminders = built
            self.remindersFetchInFlight = false
            self.lock.unlock()
        }
    }

    public func completeReminder(id: String) -> String {
        guard remindersAuthStatusString() == "authorized" else {
            return "Requiere permiso de Recordatorios"
        }
        guard let item = store.calendarItem(withIdentifier: id) as? EKReminder else {
            return "Recordatorio no encontrado"
        }
        item.isCompleted = true
        item.completionDate = Date()
        do {
            try store.save(item, commit: true)
            lock.lock()
            cachedReminders.removeAll { $0.id == id }
            lastRemindersFetch = 0
            lock.unlock()
            let title = item.title ?? "Recordatorio"
            MacSystemEngine.shared.emitToast("✓ Completado: \(title)")
            return "Completado: \(title)"
        } catch {
            return "Error al guardar: \(error.localizedDescription)"
        }
    }

    public func addQuickReminder(title: String) -> String {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return "Título vacío" }
        guard remindersAuthStatusString() == "authorized" else {
            requestRemindersPermissionExplicitly()
            return "Solicitando permiso de Recordatorios..."
        }
        guard let targetCal = store.defaultCalendarForNewReminders() ?? store.calendars(for: .reminder).first else {
            return "No se encontró lista de Recordatorios"
        }
        let rem = EKReminder(eventStore: store)
        rem.title = clean
        rem.calendar = targetCal
        do {
            try store.save(rem, commit: true)
            lock.lock(); lastRemindersFetch = 0; lock.unlock()
            refreshIncompleteReminders()
            MacSystemEngine.shared.emitToast("📌 Recordatorio añadido: \(clean)")
            return "Recordatorio creado: \(clean)"
        } catch {
            return "Error creando recordatorio: \(error.localizedDescription)"
        }
    }

    private static func extractVideoMeetingURL(event: EKEvent) -> String {
        if let u = event.url?.absoluteString, !u.isEmpty {
            return u
        }
        let blob = [event.location ?? "", event.notes ?? ""].joined(separator: " ")
        guard !blob.isEmpty,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return ""
        }
        let range = NSRange(blob.startIndex..<blob.endIndex, in: blob)
        let matches = detector.matches(in: blob, options: [], range: range)
        for m in matches {
            if let urlStr = m.url?.absoluteString {
                let l = urlStr.lowercased()
                if l.contains("zoom.us") || l.contains("meet.google.com") || l.contains("teams.microsoft.com") || l.contains("teams.live.com") || l.contains("webex.com") {
                    return urlStr
                }
            }
        }
        return ""
    }

    private static func hexString(from cgColor: CGColor?) -> String? {
        guard let cg = cgColor, let ns = NSColor(cgColor: cg)?.usingColorSpace(.sRGB) else {
            return nil
        }
        let r = Int(round(ns.redComponent * 255))
        let g = Int(round(ns.greenComponent * 255))
        let b = Int(round(ns.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
