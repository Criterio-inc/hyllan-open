import Foundation

/// En sak på hyllan: namnet som visas och filen den ligger som i gruppens mapp.
public struct Post: Hashable, Sendable {
    public let namn: String
    public let fil: String

    public init(namn: String, fil: String) {
        self.namn = namn
        self.fil = fil
    }
}

/// En mapp i Dockmappar.
public struct Grupp: Equatable, Sendable {
    public let namn: String
    public var poster: [Post]

    public init(namn: String, poster: [Post]) {
        self.namn = namn
        self.poster = poster
    }
}

/// En spalt i panelen. En lång grupp kan fortsätta i spalten bredvid.
public struct Spalt: Equatable, Sendable {
    public let rubrik: String
    /// Hur många gruppen har totalt, oavsett sökning och delning.
    public let antal: Int
    public var poster: [Post]
    /// Sant när spalten fortsätter gruppen i spalten till vänster.
    public let fortsattning: Bool

    public init(rubrik: String, antal: Int, poster: [Post], fortsattning: Bool = false) {
        self.rubrik = rubrik
        self.antal = antal
        self.poster = poster
        self.fortsattning = fortsattning
    }
}
