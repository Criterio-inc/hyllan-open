import Foundation

public enum Namn {
    private static let svenska = Locale(identifier: "sv_SE")
    private static let aliassvansar = [" alias", "-alias", " - alias", " \u{2013} alias"]

    /// Filnamnet så som det ska stå i panelen: utan ".app" och utan Finders tillägg "alias".
    public static func visning(avFilnamn filnamn: String) -> String {
        var namn = filnamn.precomposedStringWithCanonicalMapping
        if namn.lowercased().hasSuffix(".app") { namn.removeLast(4) }
        for svans in aliassvansar where namn.lowercased().hasSuffix(svans) && namn.count > svans.count {
            namn.removeLast(svans.count)
            break
        }
        return namn.trimmingCharacters(in: .whitespaces)
    }

    /// Svensk ordning: å, ä och ö sist, och siffror i nummerordning.
    public static func kommerFore(_ a: String, _ b: String) -> Bool {
        a.compare(b, options: [.caseInsensitive, .numeric], range: nil, locale: svenska) == .orderedAscending
    }
}
