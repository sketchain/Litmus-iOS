import SwiftUI

@main
struct LitmusApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task { await model.start() }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.phase {
        case .launching:
            ProgressView()
        case .signedOut:
            LoginView()
        case .signedIn(let session):
            ProjectListView()
                .environment(\.litmus, session.api)
                .id(session.id)
        }
    }
}

private struct LitmusAPIKey: EnvironmentKey {
    static let defaultValue: LitmusAPI? = nil
}

extension EnvironmentValues {
    /// The API of the signed-in session.
    var litmus: LitmusAPI? {
        get { self[LitmusAPIKey.self] }
        set { self[LitmusAPIKey.self] = newValue }
    }
}
