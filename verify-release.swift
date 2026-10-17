#!/usr/bin/env swift
import Foundation
import CryptoKit

// Verification uses only the public key embedded in the app, never the Keychain.
guard CommandLine.arguments.count == 4 else { fatalError("Uso: verify-release.swift feed.xml archivio.zip Info.plist") }
let feed = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let archive = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))
let info = try PropertyListSerialization.propertyList(from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[3])), format: nil) as! [String: Any]
let key = try Curve25519.Signing.PublicKey(rawRepresentation: Data(base64Encoded: info["SUPublicEDKey"] as! String)!)
let text = String(decoding: feed, as: UTF8.self)
guard let marker = text.range(of: "<!-- sparkle-signatures:", options: .backwards) else { fatalError("Firma del feed assente") }
let footer = text[marker.upperBound...].split(separator: "\n")
func field(_ name: String) -> String {
    guard let value = footer.first(where: { $0.hasPrefix(name + ": ") }) else { fatalError("Campo firma assente: \(name)") }
    return String(value.dropFirst(name.count + 2))
}
let body = Data(text[..<marker.lowerBound].utf8)
precondition(Int(field("length")) == body.count, "Lunghezza del feed non valida")
precondition(key.isValidSignature(Data(base64Encoded: field("edSignature"))!, for: body), "Firma del feed non valida")
let xml = try XMLDocument(data: feed)
let item = try xml.nodes(forXPath: "//item[sparkle:version='\(info["CFBundleVersion"] as! String)']").first!
let enclosure = try item.nodes(forXPath: "enclosure").first as! XMLElement
precondition(Int(enclosure.attribute(forName: "length")!.stringValue!) == archive.count, "Dimensione dell’archivio non valida")
precondition(key.isValidSignature(Data(base64Encoded: enclosure.attribute(forName: "sparkle:edSignature")!.stringValue!)!, for: archive), "Firma dell’archivio non valida")
precondition(URL(string: enclosure.attribute(forName: "url")!.stringValue!)!.lastPathComponent == URL(fileURLWithPath: CommandLine.arguments[2]).lastPathComponent)
print("Feed e archivio: firme Ed25519, dimensioni, versione e nome verificati con la chiave pubblica dell’app")
