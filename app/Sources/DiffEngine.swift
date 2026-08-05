//
//  DiffEngine.swift
//  行级文本对比（LCS 算法）：返回两边的差异行标记，供并排对比高亮
//
import Foundation

/// 行级 diff 结果
struct DiffResult {
    /// 左侧（原文件）每行状态：.same / .changed / .removed
    let leftStatus: [DiffLineStatus]
    /// 右侧（新文件）每行状态：.same / .changed / .added
    let rightStatus: [DiffLineStatus]

    enum DiffLineStatus {
        case same
        case changed
        case removed   // 仅左侧
        case added     // 仅右侧
    }
}

enum DiffEngine {

    /// 计算两个文本的行级差异
    static func diff(left: String, right: String) -> DiffResult {
        let leftLines = left.components(separatedBy: "\n")
        let rightLines = right.components(separatedBy: "\n")
        // 去掉末尾空串（split 尾部的 \n 空元素）
        let a = leftLines.last == "" ? Array(leftLines.dropLast()) : leftLines
        let b = rightLines.last == "" ? Array(rightLines.dropLast()) : rightLines

        // LCS DP 表
        let n = a.count, m = b.count
        var dp = [[Int]](repeating: [Int](repeating: 0, count: m + 1), count: n + 1)
        for i in stride(from: n - 1, through: 0, by: -1) {
            for j in stride(from: m - 1, through: 0, by: -1) {
                if a[i] == b[j] {
                    dp[i][j] = dp[i + 1][j + 1] + 1
                } else {
                    dp[i][j] = max(dp[i + 1][j], dp[i][j + 1])
                }
            }
        }

        var leftStatus = [DiffResult.DiffLineStatus](repeating: .changed, count: n)
        var rightStatus = [DiffResult.DiffLineStatus](repeating: .changed, count: m)

        // 回溯标记
        var i = 0, j = 0
        while i < n && j < m {
            if a[i] == b[j] {
                leftStatus[i] = .same
                rightStatus[j] = .same
                i += 1; j += 1
            } else if dp[i + 1][j] >= dp[i][j + 1] {
                leftStatus[i] = .removed
                i += 1
            } else {
                rightStatus[j] = .added
                j += 1
            }
        }
        while i < n { leftStatus[i] = .removed; i += 1 }
        while j < m { rightStatus[j] = .added; j += 1 }

        return DiffResult(leftStatus: leftStatus, rightStatus: rightStatus)
    }
}
