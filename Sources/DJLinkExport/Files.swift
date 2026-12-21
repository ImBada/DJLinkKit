// SPDX-License-Identifier: GPL-2.0-or-later
// Copyright (c) 2026 Chris Le (원본 rbxport). Swift 이식: Copyright (c) 2026 Bada
import DJLinkExportModel
import DJLinkExportNFS
// 원본: rbxport/crates/rbl-link/src/files.rs (90bfb53).
import DJLinkKit

public enum Files {
    /// - Parameter host_file: 곡 경로를 이 Mac에서 읽을 파일(`Source.host_file`). 원본에 없는 입구다(PLAN §9)
    @DJLinkActor public static func exports(_ library: Library, host_file: (String) -> String = { $0 }) -> Exports {
        let exports = Exports.new()
        var trees: [Vfs] = []
        for row in 0..<library.len() {
            let path = library.folder_path.get(row)
            guard let (export, relative) = split(path) else { continue }
            let tree: Vfs
            if let existing = trees.first(where: { $0.export_name() == export }) {
                tree = existing
            } else {
                tree = Vfs.new(export)
                trees.append(tree)
            }
            let file = host_file(path)
            if file != path {
                // 보이는 이름과 이 Mac 파일이 다르면 그 파일 하나만 등록한다. 그 파일의 폴더는 열지 않는다
                tree.add_file_unsized(relative, file)
            } else if let (folder, host) = root_of(path, relative) {
                tree.allow_folder(folder, host)
                tree.allow_track(path)
            } else {
                tree.add_file_unsized(relative, path)
            }
        }
        for tree in trees { exports.insert(tree) }
        return exports
    }
    static func root_of(_ path: String, _ relative: String) -> (String, String)? {
        let bytes = Array(relative.utf8)
        var end = 0
        var components = 0
        var start = 0
        while start < bytes.count {
            var finish = start
            while finish < bytes.count && bytes[finish] != 47 { finish += 1 }
            if finish > start {
                components += 1
                end = finish
                if components == 3 { break }
            }
            start = finish + 1
        }
        guard components >= 3, bytes.dropFirst(end).contains(where: { $0 != 47 }) else { return nil }
        let folder = String(decoding: bytes.prefix(end), as: UTF8.self)
        let prefix = Array(path.utf8).dropLast(bytes.count)
        return (folder, String(decoding: prefix, as: UTF8.self) + folder)
    }
    public static func split(_ path: String) -> (String, String)? { split_export(path) }
}
