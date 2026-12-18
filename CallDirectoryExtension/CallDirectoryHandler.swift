import Foundation
import CallKit

/// Tiến trình chạy riêng, được iOS gọi khi app yêu cầu nạp lại danh sách chặn.
final class CallDirectoryHandler: CXCallDirectoryProvider {

    override func beginRequest(with context: CXCallDirectoryExtensionContext) {
        context.delegate = self

        // Nạp lại toàn bộ mỗi lần: đơn giản và luôn đúng thứ tự tăng dần.
        if context.isIncremental {
            context.removeAllBlockingEntries()
        }

        // Trộn số lẻ (tăng dần) với các dải đầu số (đã gộp, tăng dần, không giao nhau)
        // để mọi số được thêm theo thứ tự tăng dần và không trùng.
        let singles = SharedStorage.blockedNumbers()
        var i = 0

        for range in SharedStorage.mergedRanges() {
            // Số lẻ nhỏ hơn dải hiện tại
            while i < singles.count && singles[i] < range.lowerBound {
                context.addBlockingEntry(withNextSequentialPhoneNumber: singles[i])
                i += 1
            }
            // Bỏ qua số lẻ đã nằm trong dải (tránh trùng)
            while i < singles.count && singles[i] <= range.upperBound {
                i += 1
            }
            // Thêm cả dải theo từng đợt 10.000 số để không phình bộ nhớ
            var start = range.lowerBound
            while start <= range.upperBound {
                let end = min(start + 9_999, range.upperBound)
                autoreleasepool {
                    for n in start...end {
                        context.addBlockingEntry(withNextSequentialPhoneNumber: n)
                    }
                }
                start = end + 1
            }
        }

        // Số lẻ còn lại, lớn hơn mọi dải
        while i < singles.count {
            context.addBlockingEntry(withNextSequentialPhoneNumber: singles[i])
            i += 1
        }

        context.completeRequest()
    }
}

extension CallDirectoryHandler: CXCallDirectoryExtensionContextDelegate {
    func requestFailed(for extensionContext: CXCallDirectoryExtensionContext, withError error: Error) {
        NSLog("CallDirectoryExtension lỗi: \(error.localizedDescription)")
    }
}
