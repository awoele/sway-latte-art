import SwiftUI
import UniformTypeIdentifiers

private struct GIFDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.gif] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

private struct MP4Document: FileDocument {
    static var readableContentTypes: [UTType] { [.mpeg4Movie] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct ShelfBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .data] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct PourVideoExport: View {
    let archive: URL
    @State private var preparing = false
    @State private var choosingFile = false
    @State private var document: MP4Document?
    @State private var failed = false

    var body: some View {
        Button { preparing = true } label: {
            Label(preparing ? "正在渲染高清视频…" : "导出高清视频 (MP4)", systemImage: "video.fill")
        }
        .disabled(preparing)
        .task(id: preparing) {
            guard preparing else { return }
            defer { preparing = false }
            let input = archive
            let work = Task.detached(priority: .userInitiated) {
                let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
                defer { try? FileManager.default.removeItem(at: url) }
                let saved = try SavedPour.read(from: input)
                try saved.recording.writeMP4(to: url, size: 720, fps: 30)
                return try Data(contentsOf: url)
            }
            do {
                let data = try await withTaskCancellationHandler(operation: { try await work.value },
                                                                 onCancel: { work.cancel() })
                try Task.checkCancellation()
                document = MP4Document(data: data)
                choosingFile = true
            } catch is CancellationError { }
            catch { failed = true }
        }
        .fileExporter(isPresented: $choosingFile, document: document, contentType: .mpeg4Movie,
                      defaultFilename: archive.deletingPathExtension().lastPathComponent) { result in
            document = nil
            if case .failure(let error) = result, (error as NSError).code != NSUserCancelledError { failed = true }
        }
        .alert("视频导出失败", isPresented: $failed) {
            Button("好") {}
        } message: { Text("请检查作品记录和可用空间后再试。") }
    }
}

struct PourMovieExport: View {
    let archive: URL
    @State private var preparing = false
    @State private var choosingFile = false
    @State private var document: GIFDocument?
    @State private var failed = false

    var body: some View {
        Button { preparing = true } label: {
            Label(preparing ? "正在生成动图…" : "导出拉花动图 (GIF)", systemImage: "film")
        }
        .disabled(preparing)
        .task(id: preparing) {
            guard preparing else { return }
            defer { preparing = false }
            let input = archive
            let work = Task.detached(priority: .userInitiated) {
                let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".gif")
                defer { try? FileManager.default.removeItem(at: url) }
                let saved = try SavedPour.read(from: input)
                try saved.recording.writeGIF(to: url)
                return try Data(contentsOf: url)
            }
            do {
                let data = try await withTaskCancellationHandler(operation: { try await work.value },
                                                                 onCancel: { work.cancel() })
                try Task.checkCancellation()
                document = GIFDocument(data: data)
                choosingFile = true
            } catch is CancellationError { }
            catch { failed = true }
        }
        .fileExporter(isPresented: $choosingFile, document: document, contentType: .gif,
                      defaultFilename: archive.deletingPathExtension().lastPathComponent) { result in
            document = nil
            if case .failure(let error) = result, (error as NSError).code != NSUserCancelledError { failed = true }
        }
        .alert("动图导出失败", isPresented: $failed) {
            Button("好") {}
        } message: { Text("请检查作品记录和可用空间后再试。") }
    }
}
