import Foundation

/// Bộ lưu trữ dùng chung giữa app và Call Directory Extension (qua App Group).
/// File này thuộc CẢ HAI target: CallBlockerIOS và CallDirectoryExtension.
enum SharedStorage {
    static let appGroupID = "group.com.example.callblocker"
    static let extensionBundleID = "com.example.callblocker.CallDirectoryExtension"
    static let defaultCountryCode = "84"

    private static let blockedKey = "blockedNumbers"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    // MARK: - Chuẩn hóa số

    /// Chuyển số về dạng số nguyên quốc tế mà CallKit yêu cầu:
    /// bỏ "+", khoảng trắng, dấu gạch; bỏ "00" quốc tế; đổi số "0" đầu thành mã nước (84).
    /// Ví dụ: "+84 912 345 678", "0912345678", "0084912345678", "912345678" → 84912345678
    static func normalize(_ raw: String) -> Int64? {
        var digits = raw.filter { $0.isASCII && $0.isNumber }
        guard !digits.isEmpty else { return nil }

        let hasPlus = raw.trimmingCharacters(in: .whitespaces).hasPrefix("+")
        if !hasPlus {
            if digits.hasPrefix("00") {
                digits.removeFirst(2)                       // 0084... → 84...
            } else if digits.hasPrefix("0") {
                digits = defaultCountryCode + digits.dropFirst()   // 09... → 849...
            } else if digits.count == 9 {
                digits = defaultCountryCode + digits        // 912345678 → 84912345678
            }
        }

        // Số quốc tế hợp lệ dài tối đa 15 chữ số (E.164)
        guard (8...15).contains(digits.count), let value = Int64(digits) else { return nil }
        return value
    }

    /// Hiển thị lại số cho người dùng, ví dụ 84912345678 → "+84912345678"
    static func display(_ number: Int64) -> String { "+\(number)" }

    // MARK: - Danh sách chặn

    /// Danh sách số bị chặn, LUÔN sắp xếp tăng dần và không trùng lặp
    /// (CallKit từ chối nạp nếu sai thứ tự hoặc trùng số).
    static func blockedNumbers() -> [Int64] {
        let stored = defaults.array(forKey: blockedKey) as? [NSNumber] ?? []
        return Array(Set(stored.map(\.int64Value))).sorted()
    }

    private static func save(_ numbers: [Int64]) {
        let clean = Array(Set(numbers)).sorted()
        defaults.set(clean.map { NSNumber(value: $0) }, forKey: blockedKey)
    }

    /// Thêm số; trả về số đã chuẩn hóa, hoặc nil nếu số không hợp lệ.
    @discardableResult
    static func add(_ raw: String) -> Int64? {
        guard let number = normalize(raw) else { return nil }
        save(blockedNumbers() + [number])
        return number
    }

    static func remove(_ number: Int64) {
        save(blockedNumbers().filter { $0 != number })
    }

    static func removeAll() {
        save([])
    }
}
