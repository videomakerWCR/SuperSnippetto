import Foundation

enum UpdateSource {
    static let repository = URL(string: "https://github.com/videomakerwcr/SuperSnippetto")!
    static let feed = URL(string: "https://raw.githubusercontent.com/videomakerwcr/SuperSnippetto/main/Updates/appcast.xml")!
    static func permitsArchive(_ url: URL) -> Bool {
        let parts = url.pathComponents
        return url.scheme == "https" && url.host?.lowercased() == "github.com" &&
            url.user == nil && url.password == nil && url.port == nil && url.query == nil && url.fragment == nil &&
            parts.count == 7 && parts[1].lowercased() == "videomakerwcr" && parts[2] == "SuperSnippetto" &&
            parts[3] == "releases" && parts[4] == "download" && !parts[5].isEmpty &&
            !parts.contains("..") && url.pathExtension == "zip"
    }
}
