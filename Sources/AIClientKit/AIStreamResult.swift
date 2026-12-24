import Foundation

/// One provider-neutral event in a streamed response.
///
/// Read an event by the fields it carries, using ``type`` to recognize lifecycle
/// points. A typical turn looks like this:
///
/// 1. **Content**: ``text``, ``reasoning``, or both carry the next fragment. Append
///    each to its own buffer.
/// 2. **Tool invocation**, from adapters that run tools: a `"tool_call"` names the
///    tool and its arguments, and a later `"tool_result"` carries the outcome. Match
///    the two with ``toolInvocationID``.
/// 3. **Finish**: `"message_stop"` marks normal completion and carries ``stopReason``
///    and usage when the adapter has them.
///
/// The type does not enforce these combinations. Text and reasoning can share an
/// event, and usage can arrive with content as well as at the finish.
///
/// ### Usage
///
/// Every usage field is optional. `nil` means this event does not report the value;
/// zero is a reported count. Keep the latest non-`nil` value instead of adding values
/// across events, because an adapter can repeat a running total on several events.
/// ``contextUsedTokens`` is an estimate; the other token counts come from provider reports.
///
/// ### Identifiers
///
/// ``toolInvocationID`` pairs tool events, ``contentMessageID`` groups content by
/// provider message, and ``providerSessionID`` resumes a conversation. None of them is
/// the ``AIRequest/id`` used for cancellation.
///
/// The text-only HTTP clients in this package fill only text, reasoning, prompt and
/// completion tokens, and stop reason, and not every client reports all of those. The
/// remaining fields serve other adapters, such as native agents.
public struct AIStreamResult: Sendable {
	/// The ``type`` value for adapter lifecycle events, as opposed to response content.
	public static let lifecycleType = "lifecycle"

	/// The adapter's name for this event.
	///
	/// Common values are `"content"`, `"message_stop"`, `"tool_call"`, `"tool_result"`,
	/// `"final_content"`, and ``lifecycleType``. The set is open: `AnthropicClient`, for
	/// example, forwards native names such as `"content_block_delta"` for text. Tolerate
	/// unknown values, and do not require `"content"` before reading ``text``.
	///
	/// Before appending `"final_content"`, check whether the adapter uses it to repeat
	/// text it already streamed.
	public let type: String
	/// Response text to append, or `nil` when the event has none. Can be empty.
	public let text: String?
	/// Reasoning or progress text, kept separate from the answer in ``text``.
	///
	/// Can be empty, and can accompany ``text`` in one event.
	public let reasoning: String?
	/// Input tokens the provider reported, or `nil` when this event reports none.
	///
	/// Whether cached input is included is provider-specific; see ``cachedInputTokens``.
	public let promptTokens: Int?
	/// Output tokens the provider reported, or `nil` when this event reports none.
	///
	/// Reasoning tokens can be included, depending on the provider.
	public let completionTokens: Int?
	/// The cost supplied by the adapter, or `nil` when it supplies none.
	///
	/// This type fixes neither a currency nor whether the amount is billed or estimated.
	/// Check the adapter before displaying or totaling it.
	public let cost: Double?

	// Tool-specific metadata (for type: "tool_call" or "tool_result")

	/// The tool being called or completed. Not unique within a turn; correlate
	/// events with ``toolInvocationID``.
	public let toolName: String?
	/// The arguments of a `"tool_call"`, as a JSON string. Not validated.
	public let toolArgs: String?
	/// The execution result of a `"tool_result"`, as text.
	public let toolOutput: String?
	/// Correlates a `"tool_call"` with its `"tool_result"`.
	///
	/// When `nil`, the adapter supplied no correlation, and matching by ``toolName`` is
	/// ambiguous if a tool runs more than once.
	public let toolInvocationID: UUID?
	/// A JSON form of the tool result, when the adapter supplies one.
	///
	/// Independent of ``toolOutput``: either, both, or neither can be present. Not validated.
	public let toolResultJSON: String?
	/// A JSON form of the tool arguments, when the adapter supplies one.
	///
	/// Independent of ``toolArgs``: either, both, or neither can be present. Not validated.
	public let toolArgsJSON: String?
	/// Whether the tool reported failure. `nil` means unreported, not success.
	///
	/// A tool failure is ordinary event data; it does not by itself end the stream.
	public let toolIsError: Bool?

	/// Provider-specific session ID for resuming conversations (e.g., Claude CLI session_id)
	public let providerSessionID: String?
	/// Why generation ended, in the provider's own vocabulary (for example `stop` or `length`).
	///
	/// Check it on `"message_stop"` to detect truncated output. `nil` means the reason
	/// was not reported, so it does not prove the output is complete.
	public let stopReason: String?
	/// The serving model's context capacity in tokens, when the adapter knows it.
	public let modelContextWindow: Int?
	/// Best-effort estimate of input-side context used for the turn, in tokens (e.g. Claude input + cache tokens)
	///
	/// Compare it with ``modelContextWindow`` to show remaining space. Use
	/// ``promptTokens`` for reported usage.
	public let contextUsedTokens: Int?
	/// Stable provider message identifier for content chunks when available.
	/// Used by lightweight aggregators to separate whole-message chunks without affecting token deltas.
	public let contentMessageID: String?
	/// Cache reads reported for the turn, or `nil` when the provider reported none or
	/// the adapter does not forward them.
	/// Whether `promptTokens` already includes them is provider-specific.
	public let cachedInputTokens: Int?
	/// Cache writes reported for the turn, or `nil` when the provider reported none or
	/// the adapter does not forward them.
	public let cacheWriteTokens: Int?
	/// The model the provider said served the turn, when it said.
	///
	/// Can differ from the requested ``AIModelDescriptor/id``.
	public let reportedModel: String?
	/// Per-model usage, when the provider breaks a turn down by model.
	///
	/// This is a breakdown of the turn, not usage to add to ``promptTokens`` and ``completionTokens``.
	public let modelUsage: [AIStreamModelUsage]?

	/// Creates an event for a provider adapter or a test fixture.
	///
	/// Values are stored as given, without validating that they suit `type`. Leave a
	/// value `nil` when the provider did not report it; pass zero only for a reported zero.
	public init(
		type: String,
		text: String?,
		reasoning: String? = nil,
		promptTokens: Int? = nil,
		completionTokens: Int? = nil,
		cost: Double? = nil,
		toolName: String? = nil,
		toolArgs: String? = nil,
		toolOutput: String? = nil,
		toolInvocationID: UUID? = nil,
		toolResultJSON: String? = nil,
		toolArgsJSON: String? = nil,
		toolIsError: Bool? = nil,
		providerSessionID: String? = nil,
		stopReason: String? = nil,
		modelContextWindow: Int? = nil,
		contextUsedTokens: Int? = nil,
		contentMessageID: String? = nil,
		cachedInputTokens: Int? = nil,
		cacheWriteTokens: Int? = nil,
		reportedModel: String? = nil,
		modelUsage: [AIStreamModelUsage]? = nil
	) {
		self.type = type
		self.text = text
		self.reasoning = reasoning
		self.promptTokens = promptTokens
		self.completionTokens = completionTokens
		self.cost = cost
		self.toolName = toolName
		self.toolArgs = toolArgs
		self.toolOutput = toolOutput
		self.toolInvocationID = toolInvocationID
		self.toolResultJSON = toolResultJSON
		self.toolArgsJSON = toolArgsJSON
		self.toolIsError = toolIsError
		self.providerSessionID = providerSessionID
		self.stopReason = stopReason
		self.modelContextWindow = modelContextWindow
		self.contextUsedTokens = contextUsedTokens
		self.contentMessageID = contentMessageID
		self.cachedInputTokens = cachedInputTokens
		self.cacheWriteTokens = cacheWriteTokens
		self.reportedModel = reportedModel
		self.modelUsage = modelUsage
	}
}

/// One model's share of a turn's usage (for example, Claude's `modelUsage`).
public struct AIStreamModelUsage: Sendable, Equatable {
	/// The provider's identifier for the model.
	public let model: String
	/// Input tokens attributed to this model.
	public let inputTokens: Int
	/// Output tokens attributed to this model.
	public let outputTokens: Int
	/// Cache-read tokens for this model, or `nil` when unreported.
	/// Whether ``inputTokens`` already includes them is provider-specific.
	public let cachedInputTokens: Int?
	/// Cache-write tokens for this model, or `nil` when unreported.
	public let cacheWriteTokens: Int?

	/// Creates one model's usage. Pass `nil`, not zero, for unreported cache counts.
	public init(model: String, inputTokens: Int, outputTokens: Int, cachedInputTokens: Int?, cacheWriteTokens: Int?) {
		self.model = model
		self.inputTokens = inputTokens
		self.outputTokens = outputTokens
		self.cachedInputTokens = cachedInputTokens
		self.cacheWriteTokens = cacheWriteTokens
	}
}

/// The whole answer from a non-streaming completion, with usage when reported.
///
/// As in ``AIStreamResult``, `nil` usage is unreported and zero is a reported count.
public struct AICompletionResult: Sendable {
	/// The complete response text. Can be empty.
	public let text: String
	/// Input tokens the provider reported, or `nil` when unreported.
	public let promptTokens: Int?
	/// Output tokens the provider reported, or `nil` when unreported.
	/// Reasoning tokens can be included, depending on the provider.
	public let completionTokens: Int?
	/// The adapter-supplied cost, with the same caveats as ``AIStreamResult/cost``.
	public let cost: Double?
	/// Provider finish reason when reported (for example `stop` or `length`), so a
	/// truncated completion is distinguishable from a normal one.
	public let stopReason: String?

	/// Creates a completion result. Leave usage `nil` when the provider did not report it.
	public init(text: String, promptTokens: Int? = nil, completionTokens: Int? = nil, cost: Double? = nil, stopReason: String? = nil) {
		self.text = text
		self.promptTokens = promptTokens
		self.completionTokens = completionTokens
		self.cost = cost
		self.stopReason = stopReason
	}
}
