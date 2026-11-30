import CryptoKit
import Foundation

struct PersonalUpdatePackage {
    let version: String
    let build: Int
    let url: URL
    let length: Int
    let signature: Data

    enum Invalid: LocalizedError {
        case feed, archive, response, installation

        var errorDescription: String? {
            switch self {
            case .feed: return "Il feed degli aggiornamenti non ha una firma valida."
            case .archive: return "Il pacchetto scaricato non corrisponde all’aggiornamento firmato."
            case .response: return "Non riesco a scaricare l’aggiornamento da GitHub."
            case .installation: return "Per gli aggiornamenti personali, installa SuperSnippetto nella cartella Applicazioni con l’installer personale."
            }
        }
    }

    static func latest(in data: Data, key: Curve25519.Signing.PublicKey, newerThan build: Int,
                       supports: (OperatingSystemVersion) -> Bool) throws -> Self? {
        let marker = Data("<!-- sparkle-signatures:".utf8)
        guard data.count <= 1_048_576, let footer = data.range(of: marker, options: .backwards),
              let fields = String(data: data[footer.upperBound...], encoding: .utf8)?.split(separator: "\n"),
              let lengthLine = fields.first(where: { $0.hasPrefix("length: ") }),
              let signatureLine = fields.first(where: { $0.hasPrefix("edSignature: ") }),
              Int(lengthLine.dropFirst("length: ".count)) == footer.lowerBound,
              let signature = Data(base64Encoded: String(signatureLine.dropFirst("edSignature: ".count))),
              key.isValidSignature(signature, for: data[..<footer.lowerBound]) else { throw Invalid.feed }

        let xml = try XMLDocument(data: data, options: .nodeLoadExternalEntitiesNever)
        guard let root = xml.rootElement(), root.name == "rss" else { throw Invalid.feed }
        let namespace = "http://www.andymatuschak.org/xml-namespaces/sparkle"
        return root.elements(forName: "channel").flatMap { $0.elements(forName: "item") }.compactMap { item -> Self? in
            func field(_ name: String) -> String? {
                item.elements(forLocalName: name, uri: namespace).first?.stringValue
            }
            guard let version = field("shortVersionString"), osVersion(version) != nil,
                  let number = field("version").flatMap(Int.init), number > build, (1...999_999_999).contains(number),
                  field("channel") == nil, field("maximumSystemVersion") == nil,
                  field("hardwareRequirements").map({ $0 == "arm64" }) ?? true,
                  field("minimumSystemVersion").map({ osVersion($0).map(supports) ?? false }) ?? true,
                  let enclosure = item.elements(forName: "enclosure").first,
                  let url = enclosure.attribute(forName: "url")?.stringValue.flatMap({ URL(string: $0) }),
                  UpdateSource.permitsArchive(url),
                  url.deletingLastPathComponent().lastPathComponent == "v\(version)",
                  url.lastPathComponent == "SuperSnippetto-\(version)-macOS-arm64.zip",
                  let length = enclosure.attribute(forName: "length")?.stringValue.flatMap(Int.init),
                  (1...67_108_864).contains(length),
                  let encoded = enclosure.attribute(forLocalName: "edSignature", uri: namespace)?.stringValue,
                  let signature = Data(base64Encoded: encoded), signature.count == 64 else { return nil }
            return Self(version: version, build: number, url: url, length: length, signature: signature)
        }.max { $0.build < $1.build }
    }

    func verifiedDigest(of archive: Data, key: Curve25519.Signing.PublicKey) throws -> String {
        guard archive.count == length, key.isValidSignature(signature, for: archive) else { throw Invalid.archive }
        return SHA256.hash(data: archive).map { String(format: "%02x", $0) }.joined()
    }

    private static func osVersion(_ value: String) -> OperatingSystemVersion? {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { Int($0) }
        guard (1...3).contains(parts.count), numbers.count == parts.count, numbers.allSatisfy({ (0...10_000).contains($0) }),
              parts.allSatisfy({ $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }) else { return nil }
        return OperatingSystemVersion(majorVersion: numbers[0], minorVersion: numbers.count > 1 ? numbers[1] : 0,
                                      patchVersion: numbers.count > 2 ? numbers[2] : 0)
    }
}
