import Foundation
import CryptoKit

@main
enum UpdateTests {
    static func main() throws {
        var checks = 0
        func check(_ value: @autoclosure () -> Bool) { precondition(value()); checks += 1 }
        check(UpdateSource.permitsArchive(URL(string: "https://github.com/videomakerwcr/SuperSnippetto/releases/download/v0.4.0/SuperSnippetto-0.4.0-macOS-arm64.zip")!))
        check(UpdateSource.permitsArchive(URL(string: "https://github.com/videomakerWCR/SuperSnippetto/releases/download/v0.5.0/app.zip")!))
        for value in [
            "http://github.com/videomakerwcr/SuperSnippetto/releases/download/v1/app.zip",
            "https://evil.invalid/videomakerwcr/SuperSnippetto/releases/download/v1/app.zip",
            "https://github.com.evil.invalid/videomakerwcr/SuperSnippetto/releases/download/v1/app.zip",
            "https://github.com/another/SuperSnippetto/releases/download/v1/app.zip",
            "https://github.com/videomakerwcr/another/releases/download/v1/app.zip",
            "https://github.com/videomakerwcr/SuperSnippetto/archive/v1/app.zip",
            "https://github.com/videomakerwcr/SuperSnippetto/releases/download/v1/subfolder/app.zip",
            "https://github.com/videomakerwcr/SuperSnippetto/releases/download/v1/app.pkg",
            "https://user:password@github.com/videomakerwcr/SuperSnippetto/releases/download/v1/app.zip",
            "https://github.com:444/videomakerwcr/SuperSnippetto/releases/download/v1/app.zip",
            "https://github.com/videomakerwcr/SuperSnippetto/releases/download/v1/app.zip?token=x",
            "https://github.com/videomakerwcr/SuperSnippetto/releases/download/v1/app.zip#fragment"
        ] { check(!UpdateSource.permitsArchive(URL(string: value)!)) }
        let info = try PropertyListSerialization.propertyList(from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])), format: nil) as! [String: Any]
        check(info["SUFeedURL"] as? String == UpdateSource.feed.absoluteString)
        check(info["SURequireSignedFeed"] as? Bool == true && info["SUVerifyUpdateBeforeExtraction"] as? Bool == true)
        check(info["SUEnableAutomaticChecks"] as? Bool == true && info["SUAutomaticallyUpdate"] as? Bool == true)
        check(info["LSUIElement"] as? Bool == true)
        let key = try Curve25519.Signing.PublicKey(rawRepresentation: Data(base64Encoded: info["SUPublicEDKey"] as! String)!)
        check(key.rawRepresentation.count == 32)
        check(!key.isValidSignature(Data(repeating: 0, count: 64), for: Data("unsigned update".utf8)))
        print("Updates: \(checks) source, signed-update configuration and agent-mode checks passed")
    }
}
