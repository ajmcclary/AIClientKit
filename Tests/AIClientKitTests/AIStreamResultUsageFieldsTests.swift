import Foundation
import XCTest
import AIClientKit

final class AIStreamResultUsageFieldsTests: XCTestCase {
	func testNewUsageFieldsDefaultToNil() {
		let result = AIStreamResult(type: "message_stop", text: nil)
		XCTAssertNil(result.cachedInputTokens)
		XCTAssertNil(result.cacheWriteTokens)
		XCTAssertNil(result.reportedModel)
		XCTAssertNil(result.modelUsage)
	}

	func testNewUsageFieldsRoundTripThroughInit() {
		let perModel = [
			AIStreamModelUsage(model: "claude-sonnet-4-5", inputTokens: 10, outputTokens: 4, cachedInputTokens: 1200, cacheWriteTokens: 300),
			AIStreamModelUsage(model: "claude-haiku-4-5", inputTokens: 2, outputTokens: 1, cachedInputTokens: nil, cacheWriteTokens: nil),
		]
		let result = AIStreamResult(
			type: "message_stop",
			text: nil,
			promptTokens: 12,
			completionTokens: 5,
			cachedInputTokens: 1200,
			cacheWriteTokens: 300,
			reportedModel: "claude-sonnet-4-5",
			modelUsage: perModel
		)
		XCTAssertEqual(result.cachedInputTokens, 1200)
		XCTAssertEqual(result.cacheWriteTokens, 300)
		XCTAssertEqual(result.reportedModel, "claude-sonnet-4-5")
		XCTAssertEqual(result.modelUsage, perModel)
		XCTAssertEqual(result.promptTokens, 12)
	}
}
