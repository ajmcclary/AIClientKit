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

	/// Mirrors the README's "Stream results and usage" example; change both together.
	func testREADMEExampleAccumulatesTextAndFinalUsage() async throws {
		let events = AsyncThrowingStream<AIStreamResult, Error> { continuation in
			continuation.yield(AIStreamResult(type: "content", text: "Hello, "))
			continuation.yield(AIStreamResult(type: "content", text: "world"))
			continuation.yield(AIStreamResult(type: "message_stop", text: nil,
				promptTokens: 12, completionTokens: 4, stopReason: "stop", cachedInputTokens: 0))
			continuation.finish()
		}

		var text = ""
		var promptTokens: Int?, completionTokens: Int?
		var cachedInputTokens: Int?, cacheWriteTokens: Int?
		var completed = false
		for try await event in events {
			text += event.text ?? ""
			promptTokens = event.promptTokens ?? promptTokens
			completionTokens = event.completionTokens ?? completionTokens
			cachedInputTokens = event.cachedInputTokens ?? cachedInputTokens
			cacheWriteTokens = event.cacheWriteTokens ?? cacheWriteTokens
			if event.type == "message_stop" { completed = true }
		}

		XCTAssertEqual(text, "Hello, world")
		XCTAssertTrue(completed)
		XCTAssertEqual(promptTokens, 12)
		XCTAssertEqual(completionTokens, 4)
		XCTAssertEqual(cachedInputTokens, 0)
		XCTAssertNil(cacheWriteTokens)
	}

	func testToolMetadataKeepsUnreportedDistinctFromReportedValues() {
		let invocation = UUID()
		let call = AIStreamResult(type: "tool_call", text: nil, toolName: "read_file",
			toolArgs: "{}", toolInvocationID: invocation)
		let result = AIStreamResult(type: "tool_result", text: nil, toolName: "read_file",
			toolOutput: "", toolInvocationID: invocation, toolIsError: false)

		XCTAssertEqual(call.toolInvocationID, result.toolInvocationID)
		// The plain and JSON forms are independent; neither fills in the other.
		XCTAssertEqual(call.toolArgs, "{}")
		XCTAssertNil(call.toolArgsJSON)
		XCTAssertEqual(result.toolOutput, "")
		XCTAssertNil(result.toolResultJSON)
		// Unreported status is not success.
		XCTAssertNil(call.toolIsError)
		XCTAssertEqual(result.toolIsError, false)
	}
}
