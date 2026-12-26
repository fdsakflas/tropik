import SwiftUI
import AVFoundation

@main
struct TropikApp: App {
    @StateObject private var web = WebModel()

    init() {
        // Sygnał końca przerwy ma być słyszalny także przy wyciszonym telefonie, bez zatrzymywania muzyki.
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
    }

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .bottom) {
                Color(red: 0.039, green: 0.184, blue: 0.290).ignoresSafeArea()
                WebScreen(model: web).ignoresSafeArea()
                if web.showsBar {
                    GlassBar(web: web)
                        .padding(.horizontal, 14)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .ignoresSafeArea(.keyboard)
            .preferredColorScheme(.dark)
            .onOpenURL { web.open($0) }
        }
    }
}
