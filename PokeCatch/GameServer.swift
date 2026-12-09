import Foundation

enum GameServer: String, CaseIterable {
    case domestic, international

    var title: String { self == .domestic ? "国服" : "国际服" }
    var url: URL {
        URL(string: self == .domestic ? "https://cqmth.asia/" : "https://pokecatch-online.app/")!
    }
    var supportsSpeed: Bool { self == .domestic }
}
