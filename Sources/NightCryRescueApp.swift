import SwiftUI

@main
struct NightCryRescueApp: App {
    @StateObject private var store = RescueStore()
    @StateObject private var engine = SoundEngine()
    @StateObject private var pro = ProStore()
    @StateObject private var notifications = NotificationScheduler()

    init() {
        NotificationBridge.install()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(engine)
                .environmentObject(pro)
                .environmentObject(notifications)
                .preferredColorScheme(.dark)
                .tint(Theme.amber)
                .task {
                    store.closeStaleSession()
                    await pro.start()
                    await notifications.refreshAuthorization()
                }
        }
    }
}
