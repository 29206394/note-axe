// DiffEngine 离屏单元测试
// 验证：相同/新增/删除/修改行的状态标记
// 编译: swiftc -o /tmp/diff_test diff_test.swift app/Sources/Editor/DiffEngine.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct DiffTestMain {
    static func main() {
        // ===== 相同 =====
        let same = DiffEngine.diff(left: "a\nb\nc\n", right: "a\nb\nc\n")
        check("相同全 same", same.leftStatus.allSatisfy { $0 == .same } && same.rightStatus.allSatisfy { $0 == .same })
        check("相同行数", same.leftStatus.count == 3)

        // ===== 新增行（右侧多一行）=====
        let added = DiffEngine.diff(left: "a\nb\n", right: "a\nb\nc\n")
        check("新增: 左 2 行", added.leftStatus.count == 2)
        check("新增: 右末行 added", added.rightStatus.last == .added)
        check("新增: 右前 2 行 same", added.rightStatus.prefix(2).allSatisfy { $0 == .same })

        // ===== 删除行（左侧多一行）=====
        let removed = DiffEngine.diff(left: "a\nb\nc\n", right: "a\nb\n")
        check("删除: 左末行 removed", removed.leftStatus.last == .removed)
        check("删除: 左前 2 行 same", removed.leftStatus.prefix(2).allSatisfy { $0 == .same })

        // ===== 修改行（中间一行不同 → LCS 表现为 左 removed + 右 added）=====
        let changed = DiffEngine.diff(left: "a\nX\nc\n", right: "a\nY\nc\n")
        check("修改: 左第 2 行 removed", changed.leftStatus[1] == .removed)
        check("修改: 右第 2 行 added", changed.rightStatus[1] == .added)
        check("修改: 首尾 same", changed.leftStatus[0] == .same && changed.leftStatus[2] == .same)

        // ===== 插入导致移位（经典 LCS）=====
        let shift = DiffEngine.diff(left: "a\nb\nc\n", right: "a\nX\nb\nc\n")
        check("插入: 右 4 行", shift.rightStatus.count == 4)
        check("插入: 左 3 行", shift.leftStatus.count == 3)
        check("插入: 右新增位 added", shift.rightStatus[1] == .added)

        // ===== 空文本 =====
        let empty = DiffEngine.diff(left: "", right: "x\n")
        check("空左: 右全 added", empty.rightStatus.allSatisfy { $0 == .added })

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
