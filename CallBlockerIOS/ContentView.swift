import SwiftUI
import CallKit

struct ContentView: View {
    @State private var input = ""
    @State private var prefixInput = ""
    @State private var numbers: [Int64] = SharedStorage.blockedNumbers()
    @State private var ranges: [BlockedRange] = SharedStorage.blockedRanges()
    @State private var status = "Đang kiểm tra…"
    @State private var message: String?
    @State private var prefixMessage: String?
    @State private var isReloading = false

    private var usedQuota: Int64 { SharedStorage.totalRangeNumbers(ranges) }

    var body: some View {
        NavigationStack {
            List {
                Section("Trạng thái chặn cuộc gọi") {
                    Text(status)
                    if isReloading {
                        HStack {
                            ProgressView()
                            Text("Đang nạp danh sách chặn…")
                        }
                    }
                    Button("Mở Cài đặt để bật CallBlocker") {
                        CXCallDirectoryManager.sharedInstance.openSettings { _ in }
                    }
                }

                Section {
                    HStack {
                        TextField("VD: 027738", text: $prefixInput)
                            .keyboardType(.phonePad)
                        Button("Chặn", action: addPrefix)
                            .disabled(prefixInput.isEmpty || isReloading)
                    }
                    if let prefixMessage {
                        Text(prefixMessage).font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(ranges) { range in
                        HStack {
                            Text(range.display).font(.body.monospaced())
                            Spacer()
                            Text("\(range.count.formatted()) số").foregroundStyle(.secondary)
                        }
                    }
                    .onDelete(perform: deleteRanges)
                } header: {
                    Text("Chặn theo đầu số")
                } footer: {
                    Text("Đã dùng \(usedQuota.formatted()) / \(SharedStorage.maxTotalRangeNumbers.formatted()) số. Mỗi đầu số tối đa \(SharedStorage.maxRangeSize.formatted()) số: máy bàn cần ít nhất 5 chữ số (VD 02773), nên dùng 6 chữ số (VD 027738 = 100.000 số).")
                }

                Section("Thêm số lẻ cần chặn") {
                    HStack {
                        TextField("VD: 0912 345 678", text: $input)
                            .keyboardType(.phonePad)
                        Button("Thêm", action: addNumber)
                            .disabled(input.isEmpty || isReloading)
                    }
                    if let message {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                    }
                }

                Section("Danh sách số lẻ (\(numbers.count))") {
                    ForEach(numbers, id: \.self) { number in
                        Text(SharedStorage.display(number))
                    }
                    .onDelete(perform: deleteNumbers)
                }
            }
            .navigationTitle("CallBlocker")
            .onAppear(perform: refreshStatus)
        }
    }

    // MARK: - Đầu số

    private func addPrefix() {
        switch SharedStorage.addRange(prefixInput) {
        case .success(let range):
            prefixMessage = "Đã chặn \(range.display) (\(range.count.formatted()) số)"
            prefixInput = ""
            reloadExtension()
        case .failure(.invalid):
            prefixMessage = "Đầu số không hợp lệ. Nhập dạng trong nước, VD 027738."
        case .failure(.tooShort(let count, let missing)):
            prefixMessage = "Đầu số này gồm \(count.formatted()) số, quá nhiều. Nhập thêm ít nhất \(missing) chữ số."
        case .failure(.quotaExceeded(let total)):
            prefixMessage = "Vượt giới hạn: tổng sẽ là \(total.formatted()) số. Xóa bớt đầu số khác hoặc nhập đầu số dài hơn."
        }
    }

    private func deleteRanges(at offsets: IndexSet) {
        offsets.map { ranges[$0] }.forEach(SharedStorage.removeRange)
        reloadExtension()
    }

    // MARK: - Số lẻ

    private func addNumber() {
        if let number = SharedStorage.add(input) {
            message = "Đã thêm \(SharedStorage.display(number))"
            input = ""
            reloadExtension()
        } else {
            message = "Số không hợp lệ"
        }
    }

    private func deleteNumbers(at offsets: IndexSet) {
        offsets.map { numbers[$0] }.forEach(SharedStorage.remove)
        reloadExtension()
    }

    // MARK: - Nạp vào CallKit

    /// Báo iOS nạp lại danh sách vào Call Directory Extension.
    private func reloadExtension() {
        numbers = SharedStorage.blockedNumbers()
        ranges = SharedStorage.blockedRanges()
        isReloading = true
        CXCallDirectoryManager.sharedInstance.reloadExtension(
            withIdentifier: SharedStorage.extensionBundleID
        ) { error in
            DispatchQueue.main.async {
                isReloading = false
                if let error {
                    message = "Lỗi nạp danh sách: \(error.localizedDescription)"
                }
            }
        }
    }

    private func refreshStatus() {
        CXCallDirectoryManager.sharedInstance.getEnabledStatusForExtension(
            withIdentifier: SharedStorage.extensionBundleID
        ) { state, _ in
            DispatchQueue.main.async {
                switch state {
                case .enabled:  status = "✅ Đã bật"
                case .disabled: status = "⚠️ Chưa bật: vào Cài đặt → Điện thoại → Chặn & Nhận diện cuộc gọi"
                default:        status = "Không xác định (máy ảo Simulator không hỗ trợ)"
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
