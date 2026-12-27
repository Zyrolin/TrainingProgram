import SwiftUI

/// Іконка профілю атлета в правому верхньому куті toolbar, що відкриває `ProfileView`.
struct ProfileToolbarModifier: ViewModifier {
    @State private var isShowingProfile = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingProfile = true
                    } label: {
                        Image(systemName: "person.crop.circle")
                            .font(.title3)
                    }
                    .accessibilityLabel("Профіль")
                }
            }
            .sheet(isPresented: $isShowingProfile) {
                ProfileView()
            }
    }
}

extension View {
    /// Додає іконку загального профілю атлета в toolbar поточної вкладки.
    func profileToolbar() -> some View {
        modifier(ProfileToolbarModifier())
    }
}
