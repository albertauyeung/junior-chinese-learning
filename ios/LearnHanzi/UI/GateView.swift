import SwiftUI

/// 登入閘：用 Google 登入咗先用得
struct GateView: View {
    @EnvironmentObject private var cloud: Cloud
    @Environment(\.unit) private var u
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 4 * u) {
            Spacer(minLength: 0)
            TitleText(text: "學字樂園", size: 11 * u)
            Panel(padding: 4) {
                VStack(spacing: 3 * u) {
                    if !cloud.configured {
                        message("個 app 未設定 Google 登入：要先行 ios/setup.sh 再 build（睇 ios/README.md）。")
                    } else if !cloud.known {
                        message("載入緊…")
                    } else {
                        message("請家長用 Google 帳戶登入。\n小朋友嘅進度會儲上雲端，換機都唔會唔見。")
                        Button {
                            Task { await signIn() }
                        } label: {
                            Text(busy ? "登入緊…" : "用 Google 登入")
                        }
                        .buttonStyle(BlockButtonStyle(color: Palette.water, size: 4.4, wide: true))
                        .disabled(busy)
                        if let error {
                            Text(error)
                                .font(.system(size: 2.4 * u, weight: .medium))
                                .foregroundStyle(Palette.red)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: 60 * u)
            }
            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
        .padding(4 * u)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.block(3 * u))
            .foregroundStyle(Palette.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func signIn() async {
        busy = true
        error = nil
        defer { busy = false }
        do {
            try await cloud.signIn()
        } catch {
            if !Cloud.isCancel(error) { self.error = "登入唔到：\(error.localizedDescription)" }
        }
    }
}
