// 识别剪贴板表示并保存本机历史
import CryptoKit
import Foundation
import ImageIO
import SQLite3
import UniformTypeIdentifiers

// 识别单条复制内容的可用表示
public enum ClipKind: Equatable, Sendable {
    case text
    case image(String)

    // 先排除文件和隐私标记，再选择图像或纯文本
    public static func slct(_ names: [String]) -> Self? {
        let types = names.compactMap { UTType($0) }
        let excluded: [UTType] = [.fileURL, .folder, .package, .pdf, .archive, .urlBookmarkData, .movie, .audio]
        guard !types.contains(where: { type in excluded.contains { type.conforms(to: $0) } }),
              !names.contains(where: {
                  $0.hasPrefix("com.apple.fileprovider.") || $0.hasPrefix("com.apple.pasteboard.promised-file-")
                      || $0 == "org.nspasteboard.ConcealedType" || $0 == "org.nspasteboard.TransientType"
              }) else { return nil }
        if let image = types.first(where: { $0.conforms(to: .image) }) { return .image(image.identifier) }
        if names.contains("com.apple.uikit.image") { return .image("com.apple.uikit.image") }
        return types.contains { $0.conforms(to: .plainText) || $0 == .text } ? .text : nil
    }
}

// 保存原文或带真实图像类型的编码数据
public enum ClipValue: Equatable, Sendable {
    case text(String)
    case image(Data, type: String)
}

// 仅向列表提供摘要和缩略图
public struct ClipRow: Identifiable, Sendable {
    public let id: Int64
    public let preview: ClipValue
}

// 保存剪贴板收录错误
public enum ClipError: Error, Equatable {
    case invalid, tooLarge, storage
}

// 串行处理图片和独立的历史数据库
public actor ClipHistory {
    public static let imageLimit = 8 * 1024 * 1024
    public static let textLimit = 1024 * 1024
    private let folder: URL
    private var handle: Connection?

    // 使用扩展自己的应用支持目录
    public init(folder: URL = URL.applicationSupportDirectory.appending(path: "Clipboard", directoryHint: .isDirectory)) {
        self.folder = folder
    }

    // 管理独立的 SQLite 连接
    private final class Connection {
        let db: OpaquePointer

        // 排除备份并启用安全删除和容量上限
        init(_ folder: URL) throws {
            var directory = folder
            let manager = FileManager.default
            try manager.createDirectory(at: directory, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
            #if os(iOS)
            try manager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: directory.path)
            #endif
            let url = directory.appending(path: "history.sqlite3")
            var pointer: OpaquePointer?
            guard sqlite3_open(url.path, &pointer) == SQLITE_OK, let pointer else {
                sqlite3_close(pointer)
                throw ClipError.storage
            }
            db = pointer
            sqlite3_busy_timeout(db, 1000)
            let schema = """
                PRAGMA auto_vacuum=FULL;
                PRAGMA secure_delete=ON;
                CREATE TABLE IF NOT EXISTS clips (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    digest BLOB UNIQUE NOT NULL,
                    kind BLOB NOT NULL,
                    preview BLOB NOT NULL,
                    payload BLOB NOT NULL
                );
                CREATE TRIGGER IF NOT EXISTS clip_limit AFTER INSERT ON clips BEGIN
                    DELETE FROM clips WHERE id IN (
                        SELECT id FROM (
                            SELECT id, row_number() OVER (ORDER BY id DESC) AS position,
                                   sum(length(payload)) OVER (ORDER BY id DESC) AS bytes FROM clips
                        ) WHERE position > 30 OR bytes > 67108864
                    );
                END;
                """
            guard sqlite3_exec(db, schema, nil, nil, nil) == SQLITE_OK else { throw ClipError.storage }
        }

        // 释放数据库句柄
        deinit { sqlite3_close(db) }
    }

    // 绑定参数并遍历查询结果
    private func qry(_ sql: String, id: Int64? = nil, blobs: [Data] = [],
                     row: (OpaquePointer) throws -> Void = { _ in }) throws {
        if handle == nil { handle = try Connection(folder) }
        guard let db = handle?.db else { throw ClipError.storage }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw ClipError.storage
        }
        defer { sqlite3_finalize(statement) }
        if let id, sqlite3_bind_int64(statement, 1, id) != SQLITE_OK { throw ClipError.storage }
        for (index, data) in blobs.enumerated() {
            let result = data.withUnsafeBytes { buffer in
                sqlite3_bind_blob(statement, Int32(index + 1), buffer.baseAddress, Int32(buffer.count),
                                  unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            }
            guard result == SQLITE_OK else { throw ClipError.storage }
        }
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: try row(statement)
            case SQLITE_DONE: return
            default: throw ClipError.storage
            }
        }
    }

    // 按二进制长度提取数据
    private func blb(_ statement: OpaquePointer, _ column: Int32) throws -> Data {
        guard let bytes = sqlite3_column_blob(statement, column) else { throw ClipError.storage }
        return Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, column)))
    }

    // 校验来源并只解码缩略图
    private func thmb(_ data: Data) throws -> (String, Data) {
        guard data.count <= Self.imageLimit else { throw ClipError.tooLarge }
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let name = CGImageSourceGetType(source) as String?, let type = UTType(name),
              type.conforms(to: .image), CGImageSourceGetStatus(source) == .statusComplete,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int, width > 0, height > 0
        else { throw ClipError.invalid }
        guard width <= 48_000_000 / height else { throw ClipError.tooLarge }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 180]
        let thumb = NSMutableData()
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let target = CGImageDestinationCreateWithData(thumb, UTType.png.identifier as CFString, 1, nil)
        else { throw ClipError.invalid }
        CGImageDestinationAddImage(target, image, nil)
        guard CGImageDestinationFinalize(target) else { throw ClipError.invalid }
        return (name, thumb as Data)
    }

    // 记录原始内容，重复项移到首位
    public func sv(_ value: ClipValue) throws {
        let payload: Data
        let preview: Data
        let kind: String
        switch value {
        case .text(let text):
            guard text.utf8.count <= Self.textLimit else { throw ClipError.tooLarge }
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ClipError.invalid }
            payload = Data(text.utf8)
            preview = Data(text.prefix(120).utf8)
            kind = UTType.utf8PlainText.identifier
        case .image(let bytes, _):
            payload = bytes
            (kind, preview) = try thmb(bytes)
        }
        try Task.checkCancellation()
        try qry("INSERT OR REPLACE INTO clips (digest, kind, preview, payload) VALUES (?, ?, ?, ?)",
                blobs: [Data(SHA256.hash(data: payload)), Data(kind.utf8), preview, payload])
    }

    // 返回由新到旧的摘要
    public func lst() throws -> [ClipRow] {
        var items = [ClipRow]()
        try qry("SELECT id, kind, preview FROM clips ORDER BY id DESC") { cursor in
            let kind = String(decoding: try blb(cursor, 1), as: UTF8.self)
            let data = try blb(cursor, 2)
            let preview: ClipValue = kind == UTType.utf8PlainText.identifier
                ? .text(String(decoding: data, as: UTF8.self)) : .image(data, type: UTType.png.identifier)
            items.append(ClipRow(id: sqlite3_column_int64(cursor, 0), preview: preview))
        }
        return items
    }

    // 仅在选中时读取原文或原图
    public func ld(_ id: Int64) throws -> ClipValue? {
        var value: ClipValue?
        try qry("SELECT kind, payload FROM clips WHERE id=?", id: id) { cursor in
            let kind = String(decoding: try blb(cursor, 0), as: UTF8.self)
            let data = try blb(cursor, 1)
            value = kind == UTType.utf8PlainText.identifier
                ? .text(String(decoding: data, as: UTF8.self)) : .image(data, type: kind)
        }
        return value
    }

    // 删除指定记录
    public func rmv(_ id: Int64) throws {
        try qry("DELETE FROM clips WHERE id=?", id: id)
    }

    // 清空本地历史
    public func clr() throws {
        try qry("DELETE FROM clips")
    }
}
