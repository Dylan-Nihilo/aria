import SwiftUI

@main
struct AriaApp: App {
    @StateObject private var appModel = AriaAppModel()

    var body: some Scene {
        WindowGroup {
            RootShellView()
                .environmentObject(appModel)
        }
    }
}
