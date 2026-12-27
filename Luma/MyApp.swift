import SwiftUI

@main
struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView { messages in
                try await OpenRouterService.sendMessage(history: messages)
            }
        }
    }
}
