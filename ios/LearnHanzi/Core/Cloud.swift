import Foundation
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import GoogleSignIn

struct Account: Equatable {
    let uid: String
    let email: String
}

enum CloudError: LocalizedError {
    case notConfigured, noWindow, noToken
    var errorDescription: String? {
        switch self {
        case .notConfigured: return "個 app 未設定 Firebase（未有 GoogleService-Info.plist）。"
        case .noWindow: return "開唔到登入畫面。"
        case .noToken: return "Google 冇俾返登入資料。"
        }
    }
}

/// Google 登入 + Firestore。資料格式同網頁版一樣：users/{uid} = { json: <成個進度>, updatedAt }
@MainActor
final class Cloud: ObservableObject {
    @Published private(set) var account: Account?
    @Published private(set) var known = false          // 知唔知道登入狀態（開 app 嗰陣要等一等）
    let configured: Bool

    private var listener: AuthStateDidChangeListenerHandle?

    init() {
        // 冇真嘅 GoogleService-Info.plist 就唔好叫 FirebaseApp.configure()，佢會直接 crash
        // 示範模式（自動截圖）同未行 setup.sh（仲係佔位檔）都唔連 Firebase
        var real = false
        if AppConfig.demo == nil, let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
           let dict = NSDictionary(contentsOfFile: path) {
            real = dict["PLACEHOLDER"] == nil && dict["GOOGLE_APP_ID"] != nil
        }
        configured = real
        guard configured else { known = true; return }
        if FirebaseApp.app() == nil { FirebaseApp.configure() }
        if let clientID = FirebaseApp.app()?.options.clientID {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        }
        listener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            let account = user.map { Account(uid: $0.uid, email: $0.email ?? $0.displayName ?? "Google 帳戶") }
            Task { @MainActor in
                self?.account = account
                self?.known = true
            }
        }
    }

    /// 用原生 Google 登入攞 ID token，再交俾 Firebase
    func signIn() async throws {
        guard configured else { throw CloudError.notConfigured }
        guard let root = Self.rootViewController() else { throw CloudError.noWindow }
        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: root)
        guard let idToken = result.user.idToken?.tokenString else { throw CloudError.noToken }
        let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: result.user.accessToken.tokenString)
        _ = try await Auth.auth().signIn(with: credential)
    }

    func signOut() {
        guard configured else { return }
        GIDSignIn.sharedInstance.signOut()
        try? Auth.auth().signOut()
    }

    func handle(_ url: URL) {
        guard configured else { return }
        _ = GIDSignIn.sharedInstance.handle(url)
    }

    /// 用戶自己撳取消唔算錯誤
    static func isCancel(_ error: Error) -> Bool {
        (error as? GIDSignInError)?.code == .canceled
    }

    func fetch(uid: String) async throws -> String? {
        let snap = try await Firestore.firestore().collection("users").document(uid).getDocument()
        return snap.data()?["json"] as? String
    }

    func write(uid: String, json: String) async throws {
        try await Firestore.firestore().collection("users").document(uid)
            .setData(["json": json, "updatedAt": Engine.nowMs()])
    }

    private static func rootViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first { $0.isKeyWindow } ?? scenes.flatMap(\.windows).first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
