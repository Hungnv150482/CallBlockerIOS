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

        // blockedNumbers() đã sắp xếp tăng dần và loại trùng.
        for number in SharedStorage.blockedNumbers() {
            context.addBlockingEntry(withNextSequentialPhoneNumber: number)
        }

        context.completeRequest()
    }
}

extension CallDirectoryHandler: CXCallDirectoryExtensionContextDelegate {
    func requestFailed(for extensionContext: CXCallDirectoryExtensionContext, withError error: Error) {
        NSLog("CallDirectoryExtension lỗi: \(error.localizedDescription)")
    }
}
