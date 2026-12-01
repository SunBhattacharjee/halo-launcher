import Foundation

struct ClipboardItem: Codable, Identifiable {
    enum Kind: String, Codable {
        case text
        case image
        case files
    }

    var id = UUID()
    var kind: Kind
    var text: String? = nil
    var rtf: Data? = nil
    var imageName: String? = nil
    var imageSize: CGSize? = nil
    var filePaths: [String]? = nil
    var sourceAppName: String? = nil
    var sourceBundleID: String? = nil
    var sourceAppPath: String? = nil
    var date = Date()
    var isPinned = false

    var title: String {
        switch kind {
        case .text:
            let line = (text ?? "").split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
            return String(line.trimmingCharacters(in: .whitespaces).prefix(140))
        case .image:
            guard let imageSize else { return "Image" }
            return "Image (\(Int(imageSize.width))×\(Int(imageSize.height)))"
        case .files:
            let names = (filePaths ?? []).map { URL(fileURLWithPath: $0).lastPathComponent }
            return names.count == 1 ? names[0] : "\(names.count) Files"
        }
    }

    var searchableText: String {
        switch kind {
        case .text: text ?? ""
        case .image: "image"
        case .files: (filePaths ?? []).map { URL(fileURLWithPath: $0).lastPathComponent }.joined(separator: " ")
        }
    }

    func hasSameContent(as other: ClipboardItem) -> Bool {
        kind == other.kind && kind != .image && text == other.text && filePaths == other.filePaths
    }
}
