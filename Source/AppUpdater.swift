import AppKit
import Combine
import CryptoKit
import Sparkle

/// Sparkle validates signed feeds and EdDSA archives, stages downloads and installs atomically.
final class AppUpdater: NSObject, ObservableObject, SPUUpdaterDelegate {
    let personalInstall = Bundle.main.object(forInfoDictionaryKey: "SuperSnippettoPersonalInstall") as? Bool == true
    @Published private(set) var status = "Aggiornamenti automatici pronti"
    @Published private(set) var readyToInstall = false
    var beforeInstall: (() -> Bool)?
    private var installer: (() -> Void)?
    private var controller: SPUStandardUpdaterController!
    private var observations = Set<AnyCancellable>()
    private var started = false
    private var personalCheckInProgress = false
    private var personalLastCheck: Date?
    private var preparedPersonal: (directory: URL, digest: String, build: Int)?
    private var personalTimer: Timer?
    private var relaunchPersonal = false
    private var personalResult: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Caches/it.local.SuperSnippetto/PersonalUpdateResult.txt")
    }
    override init() {
        super.init()
        if personalInstall { status = "Installazione personale con firma locale" }
        controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)
        controller.updater.publisher(for: \.canCheckForUpdates).sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &observations)
        controller.updater.publisher(for: \.lastUpdateCheckDate).sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &observations)
    }
    var canCheck: Bool { started && (personalInstall ? !personalCheckInProgress && !readyToInstall : controller.updater.canCheckForUpdates) }
    var lastCheck: Date? { personalInstall ? personalLastCheck : controller.updater.lastUpdateCheckDate }
    var automaticChecks: Bool {
        get { personalInstall ? UserDefaults.standard.object(forKey: "PersonalAutomaticChecks") as? Bool ?? true : controller.updater.automaticallyChecksForUpdates }
        set {
            objectWillChange.send()
            if personalInstall {
                UserDefaults.standard.set(newValue, forKey: "PersonalAutomaticChecks")
                if newValue { schedulePersonalChecks() }
                else { personalTimer?.invalidate(); personalTimer = nil }
            } else { controller.updater.automaticallyChecksForUpdates = newValue }
        }
    }
    var automaticDownloads: Bool {
        get { personalInstall ? UserDefaults.standard.object(forKey: "PersonalAutomaticDownloads") as? Bool ?? true : controller.updater.automaticallyDownloadsUpdates }
        set {
            objectWillChange.send()
            if personalInstall { UserDefaults.standard.set(newValue, forKey: "PersonalAutomaticDownloads") }
            else { controller.updater.automaticallyDownloadsUpdates = newValue }
        }
    }
    func start() {
        guard !started else { return }
        if personalInstall {
            started = true
            if let notice = try? String(contentsOf: personalResult, encoding: .utf8) {
                status = notice.trimmingCharacters(in: .whitespacesAndNewlines)
                try? FileManager.default.removeItem(at: personalResult)
            }
            schedulePersonalChecks()
            return
        }
        controller.updater.sendsSystemProfile = false
        do { try controller.updater.start(); started = true }
        catch { status = "Aggiornamenti non disponibili: \(error.localizedDescription)" }
    }
    func check() {
        guard canCheck else { return }
        if personalInstall { checkPersonal(download: true) }
        else { status = "Verifica aggiornamenti…"; controller.checkForUpdates(nil) }
    }
    func install() {
        if personalInstall {
            guard readyToInstall else { return }
            relaunchPersonal = true
            NSApp.terminate(nil)
        } else if let installer, beforeInstall?() != false { installer() }
    }

    func cancelTermination() { relaunchPersonal = false }

    func preparePersonalUpdateOnQuit() -> Bool {
        defer { relaunchPersonal = false }
        guard let preparedPersonal else { return true }
        let files = FileManager.default
        guard relaunchPersonal || (automaticChecks && automaticDownloads) else {
            try? files.removeItem(at: preparedPersonal.directory)
            return true
        }
        do {
            try files.createDirectory(at: personalResult.deletingLastPathComponent(), withIntermediateDirectories: true,
                                      attributes: [.posixPermissions: 0o700])
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/zsh")
            process.arguments = [preparedPersonal.directory.appendingPathComponent("install-update.sh").path,
                                 String(ProcessInfo.processInfo.processIdentifier), preparedPersonal.digest, String(preparedPersonal.build),
                                 relaunchPersonal ? "yes" : "no", personalResult.path]
            process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": files.homeDirectoryForCurrentUser.path]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run()
            self.preparedPersonal = nil
            return true
        } catch {
            status = "Non riesco ad avviare l’aggiornamento: \(error.localizedDescription)"
            if !relaunchPersonal { try? files.removeItem(at: preparedPersonal.directory) }
            return !relaunchPersonal
        }
    }

    private func schedulePersonalChecks() {
        personalTimer?.invalidate()
        guard started, automaticChecks else { return }
        personalTimer = Timer.scheduledTimer(withTimeInterval: 21_600, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.checkPersonal(download: self.automaticDownloads)
        }
        // Leave space for startup and any result from the previous installation.
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
            guard let self, self.automaticChecks, self.personalLastCheck == nil else { return }
            self.checkPersonal(download: self.automaticDownloads)
        }
    }

    private func checkPersonal(download: Bool) {
        guard canCheck else { return }
        guard Bundle.main.bundleURL.resolvingSymlinksInPath().path == "/Applications/SuperSnippetto.app",
              let encodedKey = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
              let keyData = Data(base64Encoded: encodedKey), let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData),
              let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
              let build = Int(version) else { status = PersonalUpdatePackage.Invalid.installation.localizedDescription; return }
        personalCheckInProgress = true
        status = "Verifica aggiornamenti…"
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.personalCheckInProgress = false; self.objectWillChange.send() }
            do {
                let request = URLRequest(url: UpdateSource.feed, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 45)
                let (feed, response) = try await URLSession.shared.data(for: request)
                try Self.validate(response)
                let package = try PersonalUpdatePackage.latest(in: feed, key: key, newerThan: build,
                                                                supports: ProcessInfo.processInfo.isOperatingSystemAtLeast)
                self.personalLastCheck = Date()
                guard let package else { self.status = "SuperSnippetto è aggiornato"; return }
                guard download else { self.status = "Disponibile SuperSnippetto \(package.version)"; return }
                self.status = "Download di SuperSnippetto \(package.version)…"
                let (downloaded, downloadResponse) = try await URLSession.shared.download(for: URLRequest(url: package.url, timeoutInterval: 60))
                try Self.validate(downloadResponse)
                let files = FileManager.default
                defer { try? files.removeItem(at: downloaded) }
                let bytes = try files.attributesOfItem(atPath: downloaded.path)[.size] as? NSNumber
                guard bytes?.intValue == package.length else { throw PersonalUpdatePackage.Invalid.archive }
                let archive = try Data(contentsOf: downloaded, options: .mappedIfSafe)
                let digest = try package.verifiedDigest(of: archive, key: key)
                let directory = files.temporaryDirectory.appendingPathComponent("SuperSnippettoUpdate-\(UUID().uuidString)")
                try files.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
                do {
                    try files.moveItem(at: downloaded, to: directory.appendingPathComponent("update.zip"))
                    for script in ["install-personal", "install-update"] {
                        guard let source = Bundle.main.url(forResource: script, withExtension: "sh") else { throw PersonalUpdatePackage.Invalid.installation }
                        try files.copyItem(at: source, to: directory.appendingPathComponent("\(script).sh"))
                    }
                } catch {
                    try? files.removeItem(at: directory)
                    throw error
                }
                self.preparedPersonal = (directory, digest, package.build)
                self.readyToInstall = true
                self.status = self.automaticChecks && self.automaticDownloads
                    ? "Aggiornamento \(package.version) pronto. Verrà installato all’uscita."
                    : "Aggiornamento \(package.version) pronto. Scegli Installa e riavvia."
            } catch {
                self.status = "Aggiornamento non disponibile: \(error.localizedDescription)"
            }
        }
    }

    private static func validate(_ response: URLResponse) throws {
        guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode),
              response.url?.scheme == "https" else { throw PersonalUpdatePackage.Invalid.response }
    }
    func feedURLString(for updater: SPUUpdater) -> String? { UpdateSource.feed.absoluteString }
    func updater(_ updater: SPUUpdater, shouldProceedWithUpdate item: SUAppcastItem, updateCheck: SPUUpdateCheck) throws {
        guard let url = item.fileURL, UpdateSource.permitsArchive(url) else {
            throw NSError(domain: "SuperSnippetto.Updates", code: 1, userInfo: [NSLocalizedDescriptionKey: "Il pacchetto non proviene dalla repository ufficiale di SuperSnippetto."])
        }
    }
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) { status = "Disponibile SuperSnippetto \(item.displayVersionString)" }
    func updaterDidNotFindUpdate(_ updater: SPUUpdater) { status = "SuperSnippetto è aggiornato" }
    func updater(_ updater: SPUUpdater, willDownloadUpdate item: SUAppcastItem, with request: NSMutableURLRequest) { status = "Download in background di SuperSnippetto \(item.displayVersionString)…" }
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock: @escaping () -> Void) -> Bool {
        installer = immediateInstallationBlock; readyToInstall = true
        status = "Aggiornamento pronto: verrà installato quando esci dall’app"
        return true
    }
    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) { if !readyToInstall { status = error.localizedDescription } }
}
