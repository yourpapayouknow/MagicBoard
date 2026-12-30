// 验证剪贴板类型、去重、容量和删除
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import MagicBoardShared

// 使用独立临时目录测试本机历史
final class ClipboardTests: XCTestCase {
    // 检查同一条目带有文件或敏感标识时拒收全部表示
    func testfltr() {
        let text = UTType.utf8PlainText.identifier
        let png = UTType.png.identifier
        for file in [UTType.fileURL, .folder, .pdf, .zip, .movie, .audio, .urlBookmarkData, .package] {
            XCTAssertNil(ClipKind.slct([text, png, file.identifier]))
        }
        for name in ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType",
                     "com.apple.fileprovider.item", "com.apple.pasteboard.promised-file-url"] {
            XCTAssertNil(ClipKind.slct([name, text]))
        }
        for names in [[], ["public.data"], ["public.html"], ["public.url"], ["unknown"]] {
            XCTAssertNil(ClipKind.slct(names))
        }
        XCTAssertEqual(ClipKind.slct([text, png]), .image(png))
        XCTAssertEqual(ClipKind.slct([text, "public.rtf"]), .text)
        XCTAssertEqual(ClipKind.slct(["public.utf16-plain-text"]), .text)
        for type in [UTType.png, .jpeg, .heic, .gif] {
            XCTAssertEqual(ClipKind.slct([type.identifier]), .image(type.identifier))
        }
    }

    // 建立隔离存储路径
    private func tmp() -> URL {
        FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
    }

    // 检查容量上限、去重置顶和跨实例重开
    func testlst() async throws {
        let url = tmp()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = ClipHistory(folder: url)
        let first = try await store.lst()
        XCTAssertTrue(first.isEmpty)
        for index in 0...30 { try await store.sv(.text("文本\(index)")) }
        try await store.sv(.text("文本2"))
        let again = ClipHistory(folder: url)
        let list = try await again.lst()
        XCTAssertEqual(list.count, 30)
        XCTAssertEqual(list[0].preview, .text("文本2"))
        XCTAssertEqual(list[1].preview, .text("文本30"))
        XCTAssertEqual(list.last?.preview, .text("文本1"))
        XCTAssertEqual(list.filter { $0.preview == .text("文本2") }.count, 1)
        try await again.rmv(list[0].id)
        let removed = try await store.ld(list[0].id)
        XCTAssertNil(removed)
        try await store.clr()
        let final = try await again.lst()
        XCTAssertTrue(final.isEmpty)
        let values = try url.resourceValues(forKeys: [.isExcludedFromBackupKey])
        XCTAssertEqual(values.isExcludedFromBackup, true)
    }

    // 验证预览截断不影响原文
    func testtxt() async throws {
        let url = tmp()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = ClipHistory(folder: url)
        let value = "  第一行\n" + String(repeating: "中文", count: 180) + "\u{0}  "
        try await store.sv(.text(value))
        let list = try await store.lst()
        let item = try XCTUnwrap(list.first)
        XCTAssertEqual(item.preview, .text(String(value.prefix(120))))
        let text = try await store.ld(item.id)
        XCTAssertEqual(text, .text(value))
    }

    // 生成本地测试图片
    private func png() throws -> Data {
        let ctx = try XCTUnwrap(CGContext(data: nil, width: 640, height: 360, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let image = try XCTUnwrap(ctx.makeImage())
        let buffer = NSMutableData()
        let type = UTType.png.identifier
        let target = try XCTUnwrap(CGImageDestinationCreateWithData(buffer, type as CFString, 1, nil))
        CGImageDestinationAddImage(target, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(target))
        return buffer as Data
    }

    // 确认预览像素和原始字节
    func testmg() async throws {
        let url = tmp()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = ClipHistory(folder: url)
        let raw = try png()
        let type = UTType.png.identifier
        try await store.sv(.image(raw, type: UTType.image.identifier))
        try await store.sv(.image(raw, type: type))
        let list = try await store.lst()
        XCTAssertEqual(list.count, 1)
        let item = try XCTUnwrap(list.first)
        guard case .image(let data, _) = item.preview else { return XCTFail("预览缺失") }
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let thumbnail = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(thumbnail.width, 180)
        XCTAssertLessThan(thumbnail.height, thumbnail.width)
        let loaded = try await store.ld(item.id)
        XCTAssertEqual(loaded, .image(raw, type: type))
    }

    // 填满64MiB后仅移除最旧记录
    func testcpc() async throws {
        let url = tmp()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = ClipHistory(folder: url)
        var raw = try png()
        raw.count = ClipHistory.imageLimit
        for index in 0..<8 {
            raw[raw.count - 1] = UInt8(index)
            try await store.sv(.image(raw, type: UTType.png.identifier))
        }
        let full = try await store.lst()
        XCTAssertEqual(full.count, 8)
        try await store.sv(.text("新"))
        let list = try await store.lst()
        XCTAssertEqual(list.count, 8)
        XCTAssertEqual(list.first?.preview, .text("新"))
        XCTAssertEqual(list.dropFirst().map(\.id), full.dropLast().map(\.id))
    }

    // 检查空值、伪图片和过大内容
    func testnvld() async throws {
        let url = tmp()
        defer { try? FileManager.default.removeItem(at: url) }
        let store = ClipHistory(folder: url)
        let fixtures: [(ClipValue, ClipError)] = [
            (.text(""), .invalid), (.text(" \t\n"), .invalid),
            (.text(String(repeating: "a", count: ClipHistory.textLimit + 1)), .tooLarge),
            (.image(Data(), type: "public.png"), .invalid),
            (.image(Data("not an image".utf8), type: "public.jpeg"), .invalid),
            (.image(Data(count: ClipHistory.imageLimit + 1), type: "public.png"), .tooLarge)
        ]
        for (clip, expected) in fixtures {
            do { try await store.sv(clip); XCTFail("无效内容已写入") }
            catch let error as ClipError { XCTAssertEqual(error, expected) }
        }
        let result = try await store.lst()
        XCTAssertTrue(result.isEmpty)
    }
}
