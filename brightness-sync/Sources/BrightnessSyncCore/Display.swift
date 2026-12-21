import Foundation

/// One line of `m1ddc display list`, e.g. `[2] DELL S2722QC (99ABE5C7-9967-4902-9D29-0527964027F3)`.
public struct DisplayEntry: Equatable, Sendable {
    public var name: String
    public var uuid: String

    public init(name: String, uuid: String) {
        self.name = name
        self.uuid = uuid
    }
}

/// Parses `m1ddc display list` output; lines that don't look like a display are skipped.
public func parseDisplayList(_ output: String) -> [DisplayEntry] {
    output.split(whereSeparator: \.isNewline).compactMap { raw in
        let line = raw.trimmingCharacters(in: .whitespaces)
        guard line.hasPrefix("["), line.hasSuffix(")"),
              let close = line.firstIndex(of: "]"),
              let open = line.lastIndex(of: "(")
        else { return nil }
        let uuid = String(line[line.index(after: open)..<line.index(before: line.endIndex)])
        guard UUID(uuidString: uuid) != nil else { return nil }
        let name = line[line.index(after: close)..<open].trimmingCharacters(in: .whitespaces)
        return DisplayEntry(name: name, uuid: uuid)
    }
}

/// The external display to drive: the first entry whose name contains one of `names`
/// (case-insensitive), trying the names in order.
public func matchDisplay(_ displays: [DisplayEntry], names: [String]) -> DisplayEntry? {
    for pattern in names where !pattern.isEmpty {
        if let hit = displays.first(where: { $0.name.range(of: pattern, options: .caseInsensitive) != nil }) {
            return hit
        }
    }
    return nil
}
