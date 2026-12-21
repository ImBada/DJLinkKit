// SPDX-License-Identifier: GPL-2.0-or-later
// Copyright (c) 2026 Bada
// 원본에 없는 입구 `Source.host_file`(PLAN §9)의 자체 회귀
import DJLinkExportDBServer
import DJLinkExportModel
import DJLinkKit
import Foundation
import Testing

@testable import DJLinkExport

@DJLinkActor private final class HostFileSource: Source {
    let value: Library, files: [String: String]
    init(_ value: Library, _ files: [String: String]) {
        self.value = value
        self.files = files
    }
    func library() -> Library? { value }
    func share_root() -> String { "/" }
    func details(_ id: String) -> DJLinkExportModel.TrackDetails? { nil }
    func host_file(_ path: String) -> String { files[path] ?? path }
}

/// 플레이어가 보는 곡 경로와 이 Mac에서 읽을 파일을 따로 둔다.
/// CDJ-3000X는 곡 정보(0x2102)에 형식 칸이 없어 경로 확장자를 보는 것으로 보인다. 확장자 없는 경로는 LOOKUP만 하고 READ를 보내지 않았다(2026-12-21 캡처)
@Suite @DJLinkActor struct HostFileTests {
    @Test("보이는 이름과 다른 파일은 그 파일 하나만 보이는 이름으로 등록하고 폴더를 열지 않는다")
    func exports_register_the_host_file_only() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let deep = dir.appendingPathComponent("a/b/c")
        try FileManager.default.createDirectory(at: deep, withIntermediateDirectories: true)
        let host = deep.appendingPathComponent("copy").path
        try Data("one".utf8).write(to: URL(fileURLWithPath: host))
        try Data("beside".utf8).write(to: deep.appendingPathComponent("beside.mp3"))
        // 깊은 보이는 이름은 실제 폴더 안에 둔다. 앞 세 단계 폴더를 열면 옆 파일(beside.mp3)이 보이게 된다
        let served = "/.vol/1/2.mp3", deepServed = deep.appendingPathComponent("served.mp3").path
        let library = library_from([
            TestTrack(id: 1, title: "t", path: served), TestTrack(id: 2, title: "t", path: deepServed),
        ])
        let root = try #require(Files.exports(library) { [served, deepServed].contains($0) ? host : $0 }.get("/"))
        let node = try #require(root.resolve(".vol/1/2.mp3"))
        #expect(root.source(node) == host)
        #expect(root.attributes(node)?.size == 3)
        #expect(root.resolve(".vol/1/2") == nil)
        // 깊은 이름도 폴더를 열지 않고 그 파일만 잇는다
        #expect(try root.source(#require(root.resolve(String(deepServed.dropFirst())))) == host)
        #expect(root.resolve(String(deep.path.dropFirst()) + "/beside.mp3") == nil)
        // 매핑이 없으면 지금처럼 곡 경로를 그대로 등록한다
        let plain = try #require(Files.exports(library).get("/"))
        #expect(try plain.source(#require(plain.resolve(".vol/1/2.mp3"))) == served)
    }

    @Test("곡 정보는 보이는 경로와 이 Mac 파일의 크기를 보낸다")
    func track_reports_the_served_path_and_host_size() throws {
        let host = FileManager.default.temporaryDirectory.appending(path: "djlink-host-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: host) }
        try Data("12345".utf8).write(to: host)
        let served = "/.vol/1/2.mp3"
        let library = library_from([TestTrack(id: 1, title: "t", path: served)])
        let track = try #require(IndexCatalog(HostFileSource(library, [served: host.path]), Played()).track(1))
        #expect(track.path == served)
        #expect(track.file_size == 5)
        #expect(IndexCatalog(HostFileSource(library, [:]), Played()).track(1)?.file_size == 0)
    }
}
