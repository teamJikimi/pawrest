//
//  AIService.swift
//  pawrest
//
//  Created by 소은 on 8/16/26.
//

import Foundation

struct AIReportResult: Equatable {
    let bannerTitle: String
    let bannerSummary: String
    let weeklySummary: String
    let dailyInsight: String?
    let suggestion: String?
}

struct AssessmentRecordDTO: Sendable {
    let typeRawValue: String
    let totalScore: Int
    let date: Date

    var type: SelfAssessmentType? { SelfAssessmentType(rawValue: typeRawValue) }
}

final class AIService {
    static let shared = AIService()

    private let apiKey = Secrets.factchatAPIKey
    private let baseURL = "https://factchat-cloud.mindlogic.ai/v1/gateway/chat/completions/"
    private let model = "gemini-3.5-flash-lite"

    private init() {}

    // MARK: - 통합 리포트 생성
    func generateReport(snapshots: [EmotionSnapshot], weeklyEntries: [(date: String, level: String?)], assessmentRecords: [AssessmentRecordDTO] = [], petName: String = "") async throws -> AIReportResult {
        let count = snapshots.count

        if count == 0 {
            return AIReportResult(
                bannerTitle: "최근 7일 동안 남긴 기록이 없어요",
                bannerSummary: "기록이 쌓이면 변화를 확인할 수 있어요",
                weeklySummary: "최근 7일 동안 기록된 감정이 없어요.\n기록이 쌓이면 마음의 흐름을 함께 살펴볼 수 있어요.",
                dailyInsight: nil,
                suggestion: nil
            )
        }

        let emotionText = buildEmotionText(snapshots)
        let chartText = weeklyEntries.map { "\($0.date): \($0.level ?? "기록없음")" }.joined(separator: "\n")
        let assessmentText = buildAssessmentText(assessmentRecords)

        let assessmentInstruction = assessmentText.isEmpty ? "" : """

        [자가진단 비교 규칙]
        - 같은 검사 종류의 기록이 2건 이상이면, 이전과 비교해서 나아졌는지 비슷한지를 weeklySummary 마지막 문장에 간접적으로 녹여줘.
          좋은 예: '자가진단에서도 마음이 조금 가벼워진 흐름이 보여요.' / '검사 결과에서도 비슷한 무게감이 확인돼요.'
        - 기록이 1건뿐이면: '자가진단에서도 마음의 부담이 느껴지는 상태예요.' 정도로만.
        - 점수, 등급명(경도·중등도·위험 등), 진단 표현은 절대 쓰지 마.
        """

        let systemPrompt = """
        너는 반려동물과 사별한 사용자를 돕는 심리상담가야.
        전문적인 공감 능력으로 사용자의 감정을 있는 그대로 받아들이고, 판단 없이 차분하게 짚어줘.

        [절대 규칙]
        1. 입력에 없는 감정, 사건, 상태를 절대 만들어내지 마.
        2. 기록이 없는 날의 감정을 단정하거나 추정하지 마.
           허용: "평온한 하루였길 바라요" ← 바람 표현은 dailyInsight에만, 전체 1회만.
        3. 상반된 감정을 한 제목/한 문장에 병렬하지 마.
           금지: "평온함 속 답답함", "안정과 답답함이 교차해요"
        4. 추측형 위로 금지: "~하셨을 거예요", "~였을 텐데"
        5. 진단·단정 표현 금지: 우울증, 증후군, 위험, 심각, 걱정돼요
        6. 지시·훈계 금지: ~해야 해요, ~하세요 → ~해도 좋아요 정도까지만
        7. 반려동물의 죽음을 직접 언급하지 마.
        8. 이모지, 느낌표, 감탄사 쓰지 마.
        9. 날짜·기간 표현(주초, 주중, 주말, 최근 일주일간 등) 쓰지 마. 언제보다 어떤 감정이었는지에 집중해.
        10. 기록된 날이 7일 미만이면 "한 주였어요", "이번 주 내내", "일주일 동안"처럼 7일 전체를 대표하는 표현을 쓰지 마.
        11. 기록이 없는 날의 감정, 전체 흐름, 원인을 추측하지 마. 실제 기록된 날의 감정만 언급해.

        [반드시 피해야 할 반복 문구 — 아래 표현은 절대 사용하지 마]
        - "버텨낸", "버텨냈어요", "버텨온"
        - "충분해요", "충분히", "그것만으로도"
        - "지나온 것만으로도"
        - "마음이 가라앉은", "마음이 가라앉았어요"
        - "따뜻한 차", "따뜻한 차 한 잔"
        - "창문을 열고", "바깥 공기를"
        - "짧게 산책", "바깥 풍경을"
        - "안부 연락 하나"
        - "수고했다고 스스로에게"
        - "오늘 하루 수고했"
        - 이미 사용한 첫 단어나 문장 구조를 다음 문장에 반복하지 마.

        [표현 다양성 — 매번 다른 시작 단어, 다른 문장 구조를 사용해]
        - 같은 호응 패턴("~이 있었어요. ~도 있었어요.") 반복 금지.
        - suggestion은 반드시 이번 기록된 감정 내용에 맞게 새로 작성해. 아래 예시를 그대로 쓰지 마.
          참고 패턴만: 감각적 행동(오감 자극), 창작/표현 행동, 연결 행동(사람/추억) 중 하나.

        [메모 활용 — 최우선]
        - 메모가 있으면 그 단어나 상황을 반드시 weeklySummary나 dailyInsight에 직접 반영해.
        - 메모 내용을 추상화하지 말고, 그 맥락을 살려서 개인화된 문장을 만들어.

        [톤]
        담백하고 조용한 존댓말 '~해요'체. 감정을 있는 그대로 받아들이고 차분하게 짚어주는 쪽.
        """

        let userPrompt: String

        if count <= 2 {
            userPrompt = """
            이번 주 기록이 \(count)건이에요. 데이터가 적으니 추세나 패턴을 말하지 말고, 기록된 감정 하나하나를 소중하게 다뤄줘.

            [입력 데이터]
            기록 건수: \(count)건 / 7일
            날짜별 감정:
            \(chartText)
            상세 기록:
            \(emotionText)
            감정 척도: 편안(5) 안정(4) 보통(3) 답답(2) 우울(1)
            \(assessmentText.isEmpty ? "" : "\n[자가진단 결과 (날짜순)]\n\(assessmentText)")
            \(assessmentInstruction)

            [추가 규칙 — 기록이 적을 때]
            - 추세, 흐름, 변화, 패턴을 말하지 마.
            - 상반된 감정을 한 문장에 병렬하지 마.
            - 기록이 적다는 사실을 직접 지적하거나 아쉬움을 표현하지 마.

            [출력]
            아래 JSON만 출력. 다른 말 붙이지 마.
            {
              "bannerTitle": "10자 이내. 기록된 감정을 표현하는 제목. '~을 향한', '~를 위한' 같은 표현을 쓸 때는 반드시 '\(petName)'을 사용해.",
              "bannerSummary": "20자 이내. 기록된 감정을 한 문장으로. 추세 표현 쓰지 마.",
              "weeklySummary": "2문장. 각 15어절 이내. 1문장: 어떤 감정이었는지. 2문장: 자가진단 비교 규칙에 따라 작성(자가진단 없으면 짧은 인정으로).",
              "dailyInsight": "1~2문장. 각 13어절 이내. 기록된 날 감정 짚기 + 바람 표현 1회(생략 가능).",
              "suggestion": "1문장. 25자 이내. 이번 기록된 감정에 맞는 구체적인 행동 1가지. 반려동물을 잃은 상황을 고려해서 권유형으로. 지시하지 마. 예시 문구를 그대로 쓰지 말고 반드시 이번 감정에 맞게 새로 써."
            }
            """
        } else {
            userPrompt = """
            기록된 감정과 메모를 바탕으로 이 사람만의 한 주를 개인화된 언어로 담아내줘.

            [입력 데이터]
            기록 건수: \(count)건 / 7일
            날짜별 감정:
            \(chartText)
            상세 기록:
            \(emotionText)
            감정 척도: 편안(5) 안정(4) 보통(3) 답답(2) 우울(1)
            \(assessmentText.isEmpty ? "" : "\n[자가진단 결과 (날짜순)]\n\(assessmentText)")
            \(assessmentInstruction)

            [출력]
            아래 JSON만 출력. 다른 말 붙이지 마.
            {
              "bannerTitle": "10자 이내. 이번 주 감정을 표현하는 제목. '~을 향한', '~를 위한' 같은 표현을 쓸 때는 반드시 '\(petName)'을 사용해.",
              "bannerSummary": "20자 이내. 이번 주 흐름을 한 문장으로.",
              "weeklySummary": "3문장. 각 15어절 이내. 1~2문장: 어떤 감정들이 있었는지 요약. 3문장: 자가진단 비교 규칙에 따라 작성(자가진단 없으면 생략).",
              "dailyInsight": "2문장. 각 13어절 이내. 높고 낮은 감정의 흐름을 짚고 한마디 덧붙여.",
              "suggestion": "1문장. 25자 이내. 이번 주 감정 흐름에 맞는 구체적인 행동 1가지. 반려동물을 잃은 상황을 고려해서 권유형으로. 지시하지 마. 예시 문구를 그대로 쓰지 말고 반드시 이번 감정에 맞게 새로 써."
            }
            """
        }

        let raw = try await request(system: systemPrompt, user: userPrompt)
        return parseReportJSON(raw, count: count)
    }

    // MARK: - 요일별 인사이트
    func generateWeekdayInsight(entries: [(weekday: String, level: String?)]) async throws -> String? {
        guard entries.contains(where: { $0.level != nil }) else { return nil }
        let chartText = entries.map { "\($0.weekday): \($0.level ?? "기록없음")" }.joined(separator: "\n")
        let system = """
        너는 감정 데이터를 분석하는 심리상담가야. 담백한 존댓말 '~해요'체를 써.
        이모지, 느낌표 쓰지 마. JSON 없이 텍스트만 반환해.
        같은 문장 패턴 반복 금지. 매번 다른 시작 표현을 사용해.
        """
        let user = """
        아래는 요일별 평균 감정 데이터예요.
        어떤 요일에 감정이 높고 낮은지 2문장으로 분석해주세요. 각 문장 13어절 이내.

        \(chartText)
        """
        let result = try await request(system: system, user: user)
        return result.isEmpty ? nil : result
    }

    // MARK: - 시간대별 인사이트
    func generateTimeInsight(entries: [(timeSlot: String, level: String?)]) async throws -> String? {
        guard entries.contains(where: { $0.level != nil }) else { return nil }
        let chartText = entries.map { "\($0.timeSlot): \($0.level ?? "기록없음")" }.joined(separator: "\n")
        let system = """
        너는 감정 데이터를 분석하는 심리상담가야. 담백한 존댓말 '~해요'체를 써.
        이모지, 느낌표 쓰지 마. JSON 없이 텍스트만 반환해.
        같은 문장 패턴 반복 금지. 매번 다른 시작 표현을 사용해.
        """
        let user = """
        아래는 오늘 시간대별 감정 데이터예요.
        어떤 시간대에 감정이 높고 낮은지 2문장으로 분석해주세요. 각 문장 13어절 이내.

        \(chartText)
        """
        let result = try await request(system: system, user: user)
        return result.isEmpty ? nil : result
    }

    // MARK: - Private

    private func buildEmotionText(_ snapshots: [EmotionSnapshot]) -> String {
        snapshots.map { snapshot in
            let dateStr = snapshot.recordedAt.formatted(date: .abbreviated, time: .omitted)
            let memo = snapshot.memo.isEmpty ? "" : " - \(snapshot.memo)"
            return "\(dateStr): \(snapshot.emotionLabel)\(memo)"
        }.joined(separator: "\n")
    }

    private func buildAssessmentText(_ records: [AssessmentRecordDTO]) -> String {
        guard !records.isEmpty else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        let sorted = records.sorted { $0.date < $1.date }
        return sorted.map { record in
            let typeName = record.type?.title ?? record.typeRawValue
            let label = record.type?.resultLabel(for: record.totalScore) ?? ""
            let dateStr = formatter.string(from: record.date)
            return "\(dateStr) \(typeName): \(record.totalScore)점 (\(label))"
        }.joined(separator: "\n")
    }

    private func parseReportJSON(_ raw: String, count: Int) -> AIReportResult {
        let fallback = fallbackResult(count: count)

        func extract(from json: [String: Any]) -> AIReportResult {
            AIReportResult(
                bannerTitle: (json["bannerTitle"] as? String) ?? fallback.bannerTitle,
                bannerSummary: (json["bannerSummary"] as? String) ?? fallback.bannerSummary,
                weeklySummary: (json["weeklySummary"] as? String) ?? fallback.weeklySummary,
                dailyInsight: json["dailyInsight"] as? String,
                suggestion: json["suggestion"] as? String
            )
        }

        if let data = raw.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return extract(from: json)
        }

        guard let startIdx = raw.firstIndex(of: "{"),
              let endIdx = raw.lastIndex(of: "}") else {
            print("[AIService] JSON 블록 없음: \(raw)")
            return fallback
        }

        let jsonString = String(raw[startIdx...endIdx])
        guard let data2 = jsonString.data(using: .utf8),
              let json2 = try? JSONSerialization.jsonObject(with: data2) as? [String: Any] else {
            print("[AIService] JSON 파싱 실패: \(raw)")
            return fallback
        }

        return extract(from: json2)
    }

    private func fallbackResult(count: Int) -> AIReportResult {
        if count == 0 {
            return AIReportResult(
                bannerTitle: "최근 7일 동안 남긴 기록이 없어요",
                bannerSummary: "기록이 쌓이면 변화를 확인할 수 있어요",
                weeklySummary: "최근 7일 동안 기록된 감정이 없어요.\n기록이 쌓이면 마음의 흐름을 함께 살펴볼 수 있어요.",
                dailyInsight: nil,
                suggestion: nil
            )
        }
        return AIReportResult(
            bannerTitle: "이번 주 기록을 남겨보세요",
            bannerSummary: "기록이 쌓이면 변화를 확인할 수 있어요",
            weeklySummary: "",
            dailyInsight: nil,
            suggestion: nil
        )
    }

    // MARK: - FactChat API 요청
    private func request(system: String, user: String) async throws -> String {
        let body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": user]
            ],
            "max_tokens": 1000,
            "temperature": 0.9,
            "stream": false
        ]

        guard let url = URL(string: baseURL) else {
            throw URLError(.badURL)
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: req)

        if let http = response as? HTTPURLResponse {
            print("[AIService] Status: \(http.statusCode)")
        }
        if let raw = String(data: data, encoding: .utf8) {
            print("[AIService] Response: \(raw.prefix(500))")
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return "" }
        if let error = json["error"] as? [String: Any] {
            print("[AIService] API Error: \(error)")
            return ""
        }

        guard let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let text = message["content"] as? String else { return "" }

        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
