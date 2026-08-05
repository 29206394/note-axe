//
//  FileWatcher.swift
//  外部修改监听：DispatchSource 监听文件变化，回调通知
//
import Foundation

/// 监听单个文件的修改（外部进程写入/删除/重命名）
final class FileWatcher {
    private var source: DispatchSourceFileSystemObject?
    private var fileHandle: FileHandle?   // 必须持有，否则 fd 被释放监听失效
    private let fileURL: URL
    private var lastModificationDate: Date?

    var onChange: ((FileWatcherEvent) -> Void)?

    enum FileWatcherEvent {
        case modified   // 内容被外部修改
        case deleted    // 文件被删除
    }

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// 开始监听（需在文件加载后调用）
    func start() {
        stop()
        guard let fileHandle = try? FileHandle(forReadingFrom: fileURL) else { return }
        self.fileHandle = fileHandle
        lastModificationDate = (try? fileURL.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate

        source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fileHandle.fileDescriptor,
            eventMask: [.write, .delete, .rename, .extend],
            queue: .main
        )
        source?.setEventHandler { [weak self] in
            guard let self = self else { return }
            let flags = self.source?.data as? DispatchSource.FileSystemEvent ?? []
            if flags.contains(.delete) || flags.contains(.rename) {
                self.onChange?(.deleted)
                return
            }
            // write/extend：检查内容是否真的变化（避免自身保存触发）
            let currentDate = (try? self.fileURL.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            if let current = currentDate, let last = self.lastModificationDate, current > last {
                self.lastModificationDate = current
                self.onChange?(.modified)
            }
        }
        source?.resume()
    }

    func stop() {
        source?.cancel()
        source = nil
        fileHandle = nil   // 释放 fd
    }

    deinit {
        stop()
    }
}
