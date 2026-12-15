//
//  AppView.swift
//  pawrest
//
//  Created by 곽예리 on 7/12/26.
//

import SwiftUI
import SwiftData
import ComposableArchitecture

struct AppView: View {
    @Bindable var store: StoreOf<AppReducer>
    @Query private var userProfiles: [UserProfile]

    var body: some View {
        Group {
            switch store.destination {
            case .splash:
                SplashView(store: store.scope(state: \.splash, action: \.splash))
            case .login:
                LoginView(store: store.scope(state: \.login, action: \.login))
                    .onChange(of: store.login.isSignedIn) { _, isSignedIn in
                        guard isSignedIn else { return }
                        store.send(.loginSucceeded(hasProfile: !userProfiles.isEmpty))
                    }
            case .onboardingUserProfile:
                OnboardingUserProfileView(store: store.scope(state: \.onboardingUserProfile, action: \.onboardingUserProfile))
            case .onboardingPetProfile:
                OnboardingPetProfileView(store: store.scope(state: \.onboardingPetProfile, action: \.onboardingPetProfile))
            case .onboardingIntroduce:
                OnboardingIntroduceView(store: store.scope(state: \.onboardingIntroduce, action: \.onboardingIntroduce))
            case .tabBar:
                TabBarView(store: store.scope(state: \.tabBar, action: \.tabBar))
            }
        }
        .alert("업데이트 안내", isPresented: Binding(
            get: { store.showUpdateAlert },
            set: { _ in store.send(.updateAlertDismissed) }
        )) {
            Button("업데이트") { store.send(.updateAlertConfirmed) }
            Button("나중에", role: .cancel) { store.send(.updateAlertDismissed) }
        } message: {
            Text("새로운 버전이 출시됐어요.\n더 나은 서비스를 위해 업데이트해 주세요.")
        }
    }
}
