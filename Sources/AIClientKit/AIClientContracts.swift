import Foundation

/// An extensible provider capability identifier. Unknown identifiers are retained.
public struct AIModelCapability: RawRepresentable, Codable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    /// The model can stream incrementally.
    ///
    /// The provider clients in this package check this in ``AIClientProviding/stream(_:)``.
    /// Without it they still return a stream, but deliver the answer after it is complete.
    public static let streaming = Self(rawValue: "streaming")
    public static let reasoning = Self(rawValue: "reasoning")
    public static let images = Self(rawValue: "images")
    public static let tools = Self(rawValue: "tools")
    public static let backgroundResponses = Self(rawValue: "backgroundResponses")
    public static let responsesAPI = Self(rawValue: "responsesAPI")
}

/// Model identity and metadata, independent of SDK representations and app preferences.
public struct AIModelDescriptor: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let provider: AIProviderType
    public let displayName: String
    /// What the caller asserts the model supports. Defaults to empty in the initializer;
    /// include ``AIModelCapability/streaming`` to receive incremental output.
    public let capabilities: Set<AIModelCapability>
    public init(id: String, provider: AIProviderType, displayName: String,
                capabilities: Set<AIModelCapability> = []) {
        self.id = id
        self.provider = provider
        self.displayName = displayName
        self.capabilities = capabilities
    }
}

public struct AIRequestMessage: Codable, Equatable, Sendable {
    public enum Role: String, Codable, Sendable { case system, user, assistant, tool }
    public let role: Role
    public let text: String
    public init(role: Role, text: String) { self.role = role; self.text = text }
}

/// Attachment payloads are values; file access and lifecycle are owned by the host/session service.
public struct AIRequestAttachment: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let mediaType: String
    public let data: Data
    public init(id: UUID = UUID(), mediaType: String, data: Data) {
        self.id = id; self.mediaType = mediaType; self.data = data
    }
}

/// Explicit per-request configuration. No preference or credential lookup occurs here.
///
/// `nil` leaves the choice to the provider adapter. Support varies by adapter and
/// operation, and an adapter can ignore an option it does not support.
public struct AIRequestOptions: Codable, Equatable, Sendable {
    /// The requested output limit, in tokens.
    public var maxTokens: Int?
    /// The sampling temperature, on the provider's scale.
    public var temperature: Double?
    /// The reasoning level, in the provider's vocabulary (for example `"high"`).
    public var reasoningEffort: String?
    /// The provider's service tier name (for example `"default"`).
    public var serviceTier: String?
    public init(maxTokens: Int? = nil, temperature: Double? = nil,
                reasoningEffort: String? = nil, serviceTier: String? = nil) {
        self.maxTokens = maxTokens; self.temperature = temperature
        self.reasoningEffort = reasoningEffort; self.serviceTier = serviceTier
    }
}

/// A complete, self-contained input for ``AIClientProviding``.
public struct AIRequest: Codable, Equatable, Sendable, Identifiable {
    /// Identifies the operation for ``AIClientProviding/cancel(requestID:)``.
    ///
    /// Use a new value for each operation. The clients in this package reject an ID
    /// that is still active on the same client.
    public let id: UUID
    public let model: AIModelDescriptor
    /// The conversation in order, including any system prompt the provider needs.
    public let messages: [AIRequestMessage]
    /// Inline payloads. The text-only clients in this package throw if any are present.
    public let attachments: [AIRequestAttachment]
    public let options: AIRequestOptions
    public init(id: UUID = UUID(), model: AIModelDescriptor, messages: [AIRequestMessage],
                attachments: [AIRequestAttachment] = [], options: AIRequestOptions = .init()) {
        self.id = id; self.model = model; self.messages = messages
        self.attachments = attachments; self.options = options
    }
}

/// Provider adapters own request execution; cancellation is scoped to the request identity.
public protocol AIClientProviding: Sendable {
    /// Starts a request and returns its events for one consumer to iterate.
    ///
    /// Handle errors both from this call, which can reject an unsupported request, and
    /// from iteration, which reports later transport and provider failures. Text
    /// received before an iteration error is partial.
    ///
    /// In this package's clients, ``cancel(requestID:)`` ends iteration without an error,
    /// so treat a stream that ends with no `"message_stop"` as cut short. The converse
    /// is weaker: `AnthropicClient` also emits `"message_stop"` when the response body
    /// ends without one. Check ``AIStreamResult/stopReason`` when completeness matters.
    /// Usage is optional even on success.
    func stream(_ request: AIRequest) async throws -> AsyncThrowingStream<AIStreamResult, Error>
    /// Runs a request and returns the whole answer.
    ///
    /// Choose this when partial output is not useful. A failed or cancelled request
    /// throws and returns no partial text.
    func complete(_ request: AIRequest) async throws -> AICompletionResult
    /// Returns the models the provider currently offers. Can perform a network request.
    func models() async throws -> [AIModelDescriptor]
    /// Cancels the active operation started with this ``AIRequest/id``.
    ///
    /// Other requests keep running. In this package's clients, an ID with no active
    /// operation is ignored, and is not remembered for a later request.
    func cancel(requestID: UUID) async
}

/// Hosts select their own credential namespace and signing/storage policy.
public protocol AICredentialStoring: Sendable {
    func credential(for provider: AIProviderType, endpointID: String?) async throws -> String?
    func setCredential(_ value: String?, for provider: AIProviderType, endpointID: String?) async throws
}
