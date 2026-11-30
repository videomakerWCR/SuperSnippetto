import AppKit
import SwiftUI

@main
struct PersonalInstaller: App {
    var body: some Scene {
        Window("Installa SuperSnippetto", id: "installer") {
            InstallerView()
        }
        .windowResizability(.contentSize)
    }
}

private struct InstallerView: View {
    @State private var installing = false
    @State private var installed = false
    @State private var status = ""
    private let destination = URL(fileURLWithPath: "/Applications/SuperSnippetto.app")
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("SuperSnippetto \(version)", systemImage: "text.badge.plus")
                .font(.title2.bold())
            Text("Installa o aggiorna SuperSnippetto in Applicazioni. Durante l’installazione l’app viene firmata con il certificato personale di questo Mac.")
            if installing {
                ProgressView("Installazione in corso…")
                Text("Se il Portachiavi chiede di autorizzare codesign, conferma nella finestra di macOS.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            if !status.isEmpty {
                ScrollView { Text(status).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                    .frame(maxHeight: 125)
            }
            HStack {
                Spacer()
                if installed {
                    Button("Apri SuperSnippetto") { NSWorkspace.shared.open(destination) }
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Installa o aggiorna", action: install)
                        .keyboardShortcut(.defaultAction).disabled(installing)
                }
            }
        }
        .padding(24).frame(width: 460)
    }

    private func install() {
        guard NSRunningApplication.runningApplications(withBundleIdentifier: "it.local.SuperSnippetto").isEmpty else {
            status = "Scegli Esci dal menu di SuperSnippetto nella barra di macOS. Poi torna qui e riprova."
            return
        }
        guard let script = Bundle.main.url(forResource: "install-personal", withExtension: "sh"),
              let payload = Bundle.main.url(forResource: "SuperSnippetto", withExtension: "zip") else {
            status = "Pacchetto di installazione incompleto. Scarica nuovamente lo ZIP della release."
            return
        }
        installing = true
        status = ""
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/zsh")
            process.arguments = [script.path, "--archive", payload.path]
            process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": FileManager.default.homeDirectoryForCurrentUser.path]
            let output = Pipe()
            process.standardOutput = output
            process.standardError = output
            let result: (Bool, String)
            do {
                try process.run()
                let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                process.waitUntilExit()
                let succeeded = process.terminationStatus == 0
                result = (succeeded, succeeded ? text.components(separatedBy: .newlines).last ?? text : text)
            } catch {
                result = (false, error.localizedDescription)
            }
            DispatchQueue.main.async {
                installing = false
                installed = result.0
                status = result.1.isEmpty ? "Installazione interrotta. Riprova." : result.1
            }
        }
    }
}
