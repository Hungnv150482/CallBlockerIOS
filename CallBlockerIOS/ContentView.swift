import SwiftUI
import CallKit

struct ContentView: View {
    @State private var input = ""
    @State private var numbers: [Int64] = SharedStorage.blockedNumbers()
    @State private var status = "Đang kiểm tra…"
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Trạng thái chặn cuộc gọi") {
                    Text(status)
                    Button("Mở Cài đặt để bật CallBlocker") {
                        CXCallDirectoryManager.sharedInstance.openSettings { _ in }
                    }
                }

                Section("Thêm số cần chặn") {
                    HStack {
                        TextField("VD: 0912 345 678", text: $input)
                            .keyboardType(.phonePad)
                        Button("Thêm", action: addNumber)
                            .disabled(input.isEmpty)
                    }
                    if let message {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                    }
                }

                Section("Danh sách chặn (\(numbers.count))") {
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

    /// Báo iOS nạp lại danh sách vào Call Directory Extension.
    private func reloadExtension() {
        numbers = SharedStorage.blockedNumbers()
        CXCallDirectoryManager.sharedInstance.reloadExtension(
            withIdentifier: SharedStorage.extensionBundleID
        ) { error in
            DispatchQueue.main.async {
                if let error { message = "Lỗi nạp danh sách: \(error.localizedDescription)" }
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
                case .disabled: status = "⚠️ Chưa bật: vào Cài đặt → Ứng dụng → Điện thoại → Chặn & Nhận diện cuộc gọi"
                default:        status = "Không xác định (máy ảo Simulator không hỗ trợ)"
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
