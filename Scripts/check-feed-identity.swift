import Foundation

// Only Mihiraki's own feed may be merged into a new appcast.
let document = try XMLDocument(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]), options: [.nodeLoadExternalEntitiesNever])
let enclosures = try document.nodes(forXPath: "/rss/channel/item/enclosure")
guard !enclosures.isEmpty else { fatalError("Previous feed has no enclosures") }
for case let enclosure as XMLElement in enclosures {
    guard let url = enclosure.attribute(forName: "url")?.stringValue,
          url.hasPrefix("https://github.com/iomz/Mihiraki/releases/download/") else {
        fputs("Refusing a previous feed that does not belong to Mihiraki.\n", stderr)
        exit(1)
    }
}
