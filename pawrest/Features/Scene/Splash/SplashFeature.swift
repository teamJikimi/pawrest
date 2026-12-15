//
//  SplashFeature.swift
//  pawrest
//
//  Created by 곽예리 on 7/12/26.
//

import Foundation
import ComposableArchitecture

@ObservableState
struct SplashState: Equatable {}

@CasePathable
enum SplashAction: Equatable {
    case onAppear
    case delegate(Delegate)

    @CasePathable
    enum Delegate: Equatable {
        case finished
        case alreadyOnboarded(needsUpdate: Bool)
    }
}

struct SplashReducer: Reducer {
    var body: some Reducer<SplashState, SplashAction> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                return .run { send in
                    async let sleepTask: Void = Task.sleep(for: .seconds(2))
                    async let versionTask = AppVersionChecker.fetchLatestVersion()
                    let (_, latestVersion) = await (try? sleepTask, versionTask)
                    let needsUpdate = AppVersionChecker.needsUpdate(latestVersion: latestVersion)
                    print("[AppVersionChecker] latestVersion: \(latestVersion ?? "nil"), needsUpdate: \(needsUpdate)")
                    let isOnboarded = UserDefaults.standard.bool(forKey: "isOnboardingComplete")
                    if isOnboarded {
                        await send(.delegate(.alreadyOnboarded(needsUpdate: needsUpdate)))
                    } else {
                        await send(.delegate(.finished))
                    }
                }

            case .delegate:
                return .none
            }
        }
    }
}

enum AppVersionChecker {
    static func fetchLatestVersion() async -> String? {
        guard let url = URL(string: "https://itunes.apple.com/lookup?bundleId=com.jikimi.pawrest&country=kr") else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 5

        // IPv4 강제 사용 설정
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 10

        let session = URLSession(configuration: config)

        for attempt in 1...3 {
            do {
                let (data, _) = try await session.data(for: request)
                guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let results = json["results"] as? [[String: Any]],
                      let version = results.first?["version"] as? String else {
                    print("[AppVersionChecker] JSON 파싱 실패 (시도 \(attempt))")
                    continue
                }
                print("[AppVersionChecker] 버전 조회 성공: \(version)")
                return version
            } catch {
                print("[AppVersionChecker] 네트워크 오류 (시도 \(attempt)): \(error.localizedDescription)")
                if attempt < 3 {
                    try? await Task.sleep(for: .milliseconds(500))
                }
            }
        }
        return nil
    }

    static func needsUpdate(latestVersion: String?) -> Bool {
        guard let latest = latestVersion,
              let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String else { return false }
        return current.compare(latest, options: .numeric) == .orderedAscending
    }
}
