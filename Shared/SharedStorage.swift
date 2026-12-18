import Foundation

/// Lũy thừa 10 dạng Int64 (10^n)
fileprivate func pow10(_ n: Int) -> Int64 {
    var result: Int64 = 1
    for _ in 0..<max(n, 0) { result *= 10 }
    return result
}

/// Một dải số bị chặn theo đầu số, VD đầu số "027738" → chặn 027738xxxxx.
struct BlockedRange: Codable, Hashable, Identifiable {
    /// Đầu số dạng quốc tế, VD "8427738"
    let prefix: String
    /// Tổng số chữ số của số đầy đủ dạng quốc tế (máy bàn VN: 12, di động VN: 11)
    let length: Int

    var id: String { prefix }
    var freeDigits: Int { length - prefix.count }
    var count: Int64 { pow10(freeDigits) }
    var lowerBound: Int64 { (Int64(prefix) ?? 0) * pow10(freeDigits) }
    var upperBound: Int64 { lowerBound + count - 1 }
    var closedRange: ClosedRange<Int64> { lowerBound...upperBound }

    /// Hiển thị dạng trong nước, VD "027738xxxxx"
    var display: String {
        "0" + String(prefix.dropFirst(SharedStorage.defaultCountryCode.count))
            + String(repeating: "x", count: freeDigits)
    }
}

/// Bộ lưu trữ dùng chung giữa app và Call Directory Extension (qua App Group).
/// File này thuộc CẢ HAI target: CallBlockerIOS và CallDirectoryExtension.
enum SharedStorage {
    static let appGroupID = "group.com.example.callblocker"
    static let extensionBundleID = "com.example.callblocker.CallDirectoryExtension"
    static let defaultCountryCode = "84"

    /// Một đầu số tối đa 1 triệu số; tổng mọi dải tối đa 2 triệu số.
    static let maxRangeSize: Int64 = 1_000_000
    static let maxTotalRangeNumbers: Int64 = 2_000_000

    private static let blockedKey = "blockedNumbers"
    private static let rangesKey = "blockedRanges"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    // MARK: - Chuẩn hóa số

    /// Đổi chuỗi nhập sang chữ số dạng quốc tế (chưa kiểm tra độ dài):
    /// bỏ "+", khoảng trắng, dấu gạch; bỏ "00" quốc tế; đổi số "0" đầu thành mã nước (84).
    static func internationalDigits(_ raw: String) -> String? {
        var digits = raw.filter { $0.isASCII && $0.isNumber }
        guard !digits.isEmpty else { return nil }

        let hasPlus = raw.trimmingCharacters(in: .whitespaces).hasPrefix("+")
        if !hasPlus {
            if digits.hasPrefix("00") {
                digits.removeFirst(2)                                       // 0084... → 84...
            } else if digits.hasPrefix("0") {
                digits = defaultCountryCode + String(digits.dropFirst())    // 09... → 849...
            } else if digits.count == 9 {
                digits = defaultCountryCode + digits                        // 912345678 → 84912345678
            }
        }
        return digits
    }

    /// Chuyển số về dạng số nguyên quốc tế mà CallKit yêu cầu.
    /// Ví dụ: "+84 912 345 678", "0912345678", "0084912345678", "912345678" → 84912345678
    static func normalize(_ raw: String) -> Int64? {
        guard let digits = internationalDigits(raw),
              (8...15).contains(digits.count),          // E.164: tối đa 15 chữ số
              let value = Int64(digits) else { return nil }
        return value
    }

    /// Hiển thị lại số cho người dùng, ví dụ 84912345678 → "+84912345678"
    static func display(_ number: Int64) -> String { "+\(number)" }

    /// Độ dài đầy đủ (dạng quốc tế) của số Việt Nam theo đầu số:
    /// máy bàn 02x → 84 + 10 chữ số = 12; di động → 84 + 9 chữ số = 11.
    static func fullLength(forInternationalPrefix prefix: String) -> Int? {
        let vn = defaultCountryCode
        guard prefix.hasPrefix(vn), prefix.count > vn.count else { return nil }
        return prefix.dropFirst(vn.count).hasPrefix("2") ? 12 : 11
    }

    // MARK: - Danh sách số lẻ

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

    // MARK: - Chặn theo đầu số

    enum RangeError: Error {
        case invalid
        case tooShort(count: Int64, missingDigits: Int)
        case quotaExceeded(total: Int64)
    }

    static func blockedRanges() -> [BlockedRange] {
        guard let data = defaults.data(forKey: rangesKey),
              let list = try? JSONDecoder().decode([BlockedRange].self, from: data) else { return [] }
        return list.sorted { $0.lowerBound < $1.lowerBound }
    }

    private static func saveRanges(_ list: [BlockedRange]) {
        let data = try? JSONEncoder().encode(Array(Set(list)))
        defaults.set(data, forKey: rangesKey)
    }

    /// Gộp các dải chồng lấn / liền kề → các dải tăng dần, không giao nhau.
    static func mergedRanges(_ list: [BlockedRange]? = nil) -> [ClosedRange<Int64>] {
        let sorted = (list ?? blockedRanges()).map(\.closedRange).sorted { $0.lowerBound < $1.lowerBound }
        var merged: [ClosedRange<Int64>] = []
        for r in sorted {
            if let last = merged.last, r.lowerBound <= last.upperBound + 1 {
                merged[merged.count - 1] = last.lowerBound...max(last.upperBound, r.upperBound)
            } else {
                merged.append(r)
            }
        }
        return merged
    }

    /// Tổng số lượng số đang bị chặn theo đầu số (đã gộp trùng).
    static func totalRangeNumbers(_ list: [BlockedRange]? = nil) -> Int64 {
        mergedRanges(list).reduce(0) { $0 + ($1.upperBound - $1.lowerBound + 1) }
    }

    /// Thêm một đầu số, VD "027738" hoặc "0277 38".
    static func addRange(_ raw: String) -> Result<BlockedRange, RangeError> {
        guard let prefix = internationalDigits(raw),
              let length = fullLength(forInternationalPrefix: prefix),
              prefix.count <= length else { return .failure(.invalid) }

        let range = BlockedRange(prefix: prefix, length: length)
        guard range.count <= maxRangeSize else {
            let maxFree = String(maxRangeSize).count - 1    // 1_000_000 → tối đa 6 chữ số tự do
            return .failure(.tooShort(count: range.count, missingDigits: range.freeDigits - maxFree))
        }

        var list = blockedRanges()
        guard !list.contains(range) else { return .success(range) }
        list.append(range)

        let total = totalRangeNumbers(list)
        guard total <= maxTotalRangeNumbers else { return .failure(.quotaExceeded(total: total)) }

        saveRanges(list)
        return .success(range)
    }

    static func removeRange(_ range: BlockedRange) {
        saveRanges(blockedRanges().filter { $0 != range })
    }
}
