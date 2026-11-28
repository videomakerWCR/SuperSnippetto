import AppKit
import Combine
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
    override init() {
        super.init()
        if personalInstall { status = "Installazione personale con firma locale" }
        controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)
        controller.updater.publisher(for: \.canCheckForUpdates).sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &observations)
        controller.updater.publisher(for: \.lastUpdateCheckDate).sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &observations)
    }
    var canCheck: Bool { started && controller.updater.canCheckForUpdates }
    var lastCheck: Date? { controller.updater.lastUpdateCheckDate }
    var automaticChecks: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set { objectWillChange.send(); controller.updater.automaticallyChecksForUpdates = newValue }
    }
    var automaticDownloads: Bool {
        get { controller.updater.automaticallyDownloadsUpdates }
        set { objectWillChange.send(); controller.updater.automaticallyDownloadsUpdates = newValue }
    }
    func start() {
        guard !personalInstall, !started else { return }
        controller.updater.sendsSystemProfile = false
        do { try controller.updater.start(); started = true }
        catch { status = "Aggiornamenti non disponibili: \(error.localizedDescription)" }
    }
    func check() { guard canCheck else { return }; status = "Verifica aggiornamenti…"; controller.checkForUpdates(nil) }
    func install() { guard let installer, beforeInstall?() != false else { return }; installer() }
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
