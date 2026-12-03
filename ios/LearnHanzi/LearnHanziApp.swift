import SwiftUI

@main
struct LearnHanziApp: App {
    @StateObject private var cloud: Cloud
    @StateObject private var store: Store

    init() {
        let cloud = Cloud()
        let demo = AppConfig.demo != nil ? AppConfig.demoProgress(.shared) : nil
        // 示範模式用另一個儲存位，唔會掂到真嘅進度
        let defaults = demo != nil ? (UserDefaults(suiteName: "demo") ?? .standard) : .standard
        _cloud = StateObject(wrappedValue: cloud)
        _store = StateObject(wrappedValue: Store(cloud: cloud, defaults: defaults, demo: demo))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(cloud)
                .onOpenURL { cloud.handle($0) }
        }
    }
}
