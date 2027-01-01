//
//  pawrestTests.swift
//  pawrestTests
//
//  Created by 소은 on 1/2/27.
//

import XCTest
@testable import pawrest

@MainActor
final class RiskLevelTests: XCTestCase {

    // PBQ (TC-01~06)
    func testPBQBoundary() {
        XCTAssertEqual(RiskLevel.fromPBQ(score: 0),  .stable)    // TC-01
        XCTAssertEqual(RiskLevel.fromPBQ(score: 27), .stable)    // TC-02
        XCTAssertEqual(RiskLevel.fromPBQ(score: 28), .caution)   // TC-03
        XCTAssertEqual(RiskLevel.fromPBQ(score: 36), .caution)   // TC-04
        XCTAssertEqual(RiskLevel.fromPBQ(score: 37), .highRisk)  // TC-05
        XCTAssertEqual(RiskLevel.fromPBQ(score: 48), .highRisk)  // TC-06
    }

    // CES-D (TC-07~12)
    func testCESDBoundary() {
        XCTAssertEqual(RiskLevel.fromCESD(score: 0),  .stable)   // TC-07
        XCTAssertEqual(RiskLevel.fromCESD(score: 20), .stable)   // TC-08
        XCTAssertEqual(RiskLevel.fromCESD(score: 21), .caution)  // TC-09
        XCTAssertEqual(RiskLevel.fromCESD(score: 40), .caution)  // TC-10
        XCTAssertEqual(RiskLevel.fromCESD(score: 41), .danger)   // TC-11
        XCTAssertEqual(RiskLevel.fromCESD(score: 60), .danger)   // TC-12
    }

    // PDS (TC-13~20)
    func testPDSBoundary() {
        XCTAssertEqual(RiskLevel.fromPDS(score: 0),  .stable)    // TC-13
        XCTAssertEqual(RiskLevel.fromPDS(score: 10), .stable)    // TC-14
        XCTAssertEqual(RiskLevel.fromPDS(score: 11), .caution)   // TC-15
        XCTAssertEqual(RiskLevel.fromPDS(score: 20), .caution)   // TC-16
        XCTAssertEqual(RiskLevel.fromPDS(score: 21), .danger)    // TC-17
        XCTAssertEqual(RiskLevel.fromPDS(score: 35), .danger)    // TC-18
        XCTAssertEqual(RiskLevel.fromPDS(score: 36), .highRisk)  // TC-19
        XCTAssertEqual(RiskLevel.fromPDS(score: 51), .highRisk)  // TC-20
    }

    // 설계 중 발견: CES-D 만점(60)으로는 고위험 배지가 나올 수 없음
    func testCESDHighRiskReachable() {
        let reachable = (0...ScaleType.cesd.maxScore)
            .contains { RiskLevel.fromCESD(score: $0) == .highRisk }
        XCTAssertTrue(reachable, "CES-D 고위험(61+)은 만점 60점으로 도달 불가")
    }
}
