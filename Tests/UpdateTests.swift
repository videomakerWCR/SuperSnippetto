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
        let productionFeed = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))
        let following = try PersonalUpdatePackage.latest(in: productionFeed, key: key, newerThan: 0, supports: { _ in true })
        check(following != nil && UpdateSource.permitsArchive(following!.url))

        let signer = Curve25519.Signing.PrivateKey()
        let payload = Data("synthetic update".utf8)
        let signature = try signer.signature(for: payload).base64EncodedString()
        let root = "https://github.com/videomakerWCR/SuperSnippetto/releases/download"
        func item(_ version: String, _ build: Int, url: String, minimum: String = "13.0") -> String {
            """
            <item><s:version>\(build)</s:version><s:shortVersionString>\(version)</s:shortVersionString>
            <s:minimumSystemVersion>\(minimum)</s:minimumSystemVersion><s:hardwareRequirements>arm64</s:hardwareRequirements>
            <enclosure url="\(url)" length="\(payload.count)" s:edSignature="\(signature)"/></item>
            """
        }
        let body = Data("""
        <rss xmlns:s="http://www.andymatuschak.org/xml-namespaces/sparkle"><channel>
        \(item("0.4.4", 13, url: "\(root)/v0.4.4/SuperSnippetto-0.4.4-macOS-arm64.zip"))
        \(item("0.4.5", 14, url: "\(root)/v0.4.5/SuperSnippetto-0.4.5-installer-macOS-arm64.zip"))
        \(item("0.4.6", 15, url: "\(root)/v0.4.6/SuperSnippetto-0.4.6-macOS-arm64.zip", minimum: "99"))
        \(item("0.4.7", 16, url: "https://invalid.example/v0.4.7/SuperSnippetto-0.4.7-macOS-arm64.zip"))
        </channel></rss>
        """.utf8)
        let footer = Data("<!-- sparkle-signatures:\nedSignature: \(try signer.signature(for: body).base64EncodedString())\nlength: \(body.count)\n-->".utf8)
        let feed = body + footer
        let candidate = try PersonalUpdatePackage.latest(in: feed, key: signer.publicKey, newerThan: 12, supports: { $0.majorVersion <= 26 })
        check(candidate?.build == 13 && candidate?.version == "0.4.4")
        let sameVersion = try PersonalUpdatePackage.latest(in: feed, key: signer.publicKey, newerThan: 13, supports: { $0.majorVersion <= 26 })
        check(sameVersion == nil)
        let digest = try candidate?.verifiedDigest(of: payload, key: signer.publicKey)
        check(digest?.count == 64)
        check((try? candidate?.verifiedDigest(of: Data(repeating: 0, count: payload.count), key: signer.publicKey)) == nil)
        check((try? candidate?.verifiedDigest(of: payload + Data([0]), key: signer.publicKey)) == nil)
        var tampered = feed
        tampered[4] = 0
        do {
            _ = try PersonalUpdatePackage.latest(in: tampered, key: signer.publicKey, newerThan: 12, supports: { _ in true })
            preconditionFailure("Tampered feed accepted")
        } catch PersonalUpdatePackage.Invalid.feed { checks += 1 }
        print("Updates: \(checks) source, signed-feed, package verification and agent-mode checks passed")
    }
}
