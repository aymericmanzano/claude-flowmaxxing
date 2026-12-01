import Foundation
import AppKit

/// Détecte les sessions Claude Code ouvertes et celles qui génèrent une réponse.
/// Source : ~/.claude/sessions/<pid>.json, que Claude Code tient à jour pour chaque session
/// (CLI ou app de bureau) avec un statut « busy » ou « idle ».
final class ClaudeMonitor: ObservableObject {
    @Published private(set) var visible = false
    @Published private(set) var generating = false
    @Published private(set) var busyNames: [String] = []
    @Published private(set) var openCount = 0
    /// Dernière session passée d'« occupée » à « au repos » : une réponse vient de finir.
    @Published private(set) var lastFinished: FinishEvent?

    struct FinishEvent: Equatable {
        let id = UUID()
        let name: String
        /// Identifiant de la session dans l'app de bureau (« local_… »), absent pour le terminal.
        let hostSessionId: String?
    }

    private var lastStatus: [Int32: String] = [:]
    private var primed = false

    private let sessionsDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/sessions")
    private let queue = DispatchQueue(label: "claudeflowmaxxing.claude", qos: .utility)
    private var timer: Timer?

    init() {
        if Demo.on {
            visible = true; generating = true; openCount = 3; busyNames = ["Refactor auth flow"]
            return
        }
        tick()
        // Toutes les 1,5 seconde, avec une marge laissée au système pour regrouper les réveils.
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
        timer?.tolerance = 0.5
    }

    /// Contenu déjà lu de chaque fichier de session, relu seulement quand sa date change.
    private var cache: [String: (mod: Date, pid: Int32, status: String, name: String?, host: String?)] = [:]
    private var desktopOpen = false
    private var ticks = 0

    private func tick() {
        queue.async { [weak self] in
            guard let self else { return }
            var open = 0
            var busy: [String] = []
            var statuses: [Int32: String] = [:]
            var finished: [FinishEvent] = []
            let files = (try? FileManager.default.contentsOfDirectory(
                at: self.sessionsDir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            var seen = Set<String>()
            for f in files where f.pathExtension == "json" {
                let mod = (try? f.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                seen.insert(f.path)
                if self.cache[f.path]?.mod != mod {
                    guard let data = try? Data(contentsOf: f),
                          let d = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let pid = (d["pid"] as? NSNumber)?.int32Value else { self.cache[f.path] = nil; continue }
                    self.cache[f.path] = (mod, pid, (d["status"] as? String) ?? "",
                                          d["name"] as? String, d["hostSessionId"] as? String)
                }
                guard let e = self.cache[f.path], kill(e.pid, 0) == 0 else { continue }
                open += 1
                let pid = e.pid, status = e.status
                statuses[pid] = status
                if self.primed, self.lastStatus[pid] == "busy", status != "busy" {
                    finished.append(FinishEvent(name: e.name ?? "Claude", hostSessionId: e.host))
                }
                if status == "busy" {
                    busy.append(e.name ?? "Session sans nom")
                }
            }
            self.cache = self.cache.filter { seen.contains($0.key) }
            busy.sort()
            self.lastStatus = statuses
            self.primed = true
            // L'app de bureau ouverte suffit : au démarrage du Mac, aucune session n'existe
            // encore, mais les quotas doivent déjà s'afficher.
            // Vérifiée toutes les 10 passes seulement (environ 15 secondes).
            if self.ticks % 10 == 0 {
                self.desktopOpen = !NSRunningApplication
                    .runningApplications(withBundleIdentifier: "com.anthropic.claudefordesktop").isEmpty
            }
            self.ticks += 1
            let vis = open > 0 || self.desktopOpen
            let gen = !busy.isEmpty
            DispatchQueue.main.async {
                if self.visible != vis { self.visible = vis }
                if self.generating != gen { self.generating = gen }
                if self.busyNames != busy { self.busyNames = busy }
                if self.openCount != open { self.openCount = open }
                if let event = finished.last { self.lastFinished = event }
            }
        }
    }
}
