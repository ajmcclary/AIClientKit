# AIClientKit

SDK-neutral AI request, provider identity, streaming, completion, model metadata,
and credential-store contracts, plus streaming task/buffer coordination extracted from RepoPrompt. Swift 6, strict
concurrency, macOS 27; no app/UI imports. Vendor dependencies are confined to
their provider targets; core contracts and HTTP remain dependency-free.

The initial extraction preserves RepoPrompt's provider Codable spelling and
stream-result metadata. Provider products below contain the extracted network
clients; storage and remaining providers are subsequent adoption slices.

Build and test with `swift build` and `swift test`. Hosts supply credentials,
configuration, request cancellation, and provider implementation explicitly.

Source lineage: RepoPrompt (`github.com/ajmcclary/RepoPrompt`), Apache-2.0.

`AIStreamTaskManager` owns buffering, usage flushes, per-request cancellation,
and late-registration cancellation. Its clock is injectable. Global cancellation
also reaches streams whose provider task has not registered yet.

## Stream results and usage

Append text as it arrives, and keep the latest non-`nil` usage value instead of
adding values: a provider can report usage only at the end or repeat a running
total. `nil` means unreported; zero is a reported count. This example uses a local
stream, so it needs no provider or credentials:

```swift
import AIClientKit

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

// text == "Hello, world", completed == true
// promptTokens == 12, completionTokens == 4
// cachedInputTokens == 0   (reported as zero)
// cacheWriteTokens == nil  (not reported)
```

For a live request, replace `events` with `try await client.stream(request)`.
Include `.streaming` in the model descriptor's capabilities to get incremental
text. A cancelled request can end without `message_stop` and without an error, so
check `completed` before using the text, and `stopReason` to detect truncation.

## Provider products

- `AIClientHTTP`: injectable Foundation HTTP transport and off-executor decoding.
  Session timeout/connectivity profiles are explicit constructor inputs.
- `AIClientOpenAICompatible`: the real custom-endpoint implementation extracted
  from RepoPrompt: chat completions, SSE streaming, model discovery, credential
  validation, headers, token/temperature rules, error mapping, retries, and
  request-scoped cancellation. No application or external vendor SDK imports.

Hosts supply already-composed `AIRequest` messages and resolved model/options.
`OpenAICompatibleMessageBuilder` preserves the legacy custom-endpoint context
placement without consulting preferences. This client supports text requests;
image attachments are rejected explicitly. System/user/assistant/tool text roles
are serialized as supplied; richer vendor-specific tool messages are separate
adapters. HTTP Content-Type and token sentinel behavior are characterized against
the extracted implementation. Normal and cancellation stop events are preserved.

Native-agent implementations remain subsequent extraction slices.

- `AIClientModelDiscovery`: live Anthropic, Gemini, Ollama, and Featherless
  catalogs with injected HTTP clients/credentials. Gemini retains its 20-page
  bound, chat-model filtering, and ordered deduplication; Ollama reads installed
  `/api/tags`; Featherless filters on the server and takes an explicit host title.
  Network request and decoding characterizations are package-owned.

- `AIClientAnthropic`: SDK-backed text messages, thinking budgets, ephemeral
  system-prompt caching, streaming projection, completion, model discovery,
  neutral errors, and cancellation. Supply credentials, endpoint/version/beta
  headers, a session configuration, and catalog HTTP transport. Each request
  owns a separate session copied from the supplied configuration. Cancellation
  terminates only that request. SwiftAnthropic 2.2.2 types remain internal.
  Legacy streaming/completion token and temperature differences are retained.
  The bridge emits one stop event and reconciles native start/delta usage.
  Attachments and structured tool turns are rejected by this text client.

- `AIClientOpenAI`: chat completions, Responses completion/SSE, background-job
  create/fetch/poll/cancel, usage/reasoning projection, models, neutral errors,
  and request cancellation. DeepSeek, Gemini, Ollama, ZAI, and Featherless endpoint
  configurations are reusable values. Hosts supply resolved model profiles,
  credentials, HTTP clients, and polling timing. The erased `AIClientProviding`
  interface accepts the neutral Responses capability or an injected profile resolver.
  Eight complete request fixtures characterize the legacy SDK fork's wire behavior.
  The wire adapter removes the untagged SDK revision dependency from released
  packages. Unknown response fields/statuses survive in `OpenAIResponse.rawJSON`.
  Cancellation during creation reconciles a late response ID and sends one remote
  cancellation; completed jobs are not cancelled. Text conversations are supported;
  attachments and structured tool turns are rejected explicitly.

- `AIClientStorage`: generic-password Keychain access, process-local storage,
  HMAC envelopes, legacy credential recovery, request-safe credential caching,
  provider configuration, and generic JSON preferences. Inputs include namespace,
  account mapping, signing evidence/persistence policy, integrity constants,
  Keychain access, device identity, and clocks. No bundle or global-defaults lookup.
  Plain API keys and legacy 32-byte-HMAC framing remain compatible. New hosts
  require the install secret; the legacy device/salt fallback is explicit.
  Installation-secret creation is atomic and late credential reads cannot replace
  a newly written cache entry. Preference suites and Keychain service names remain
  per host. Tests never read or change existing application credentials.

- `AIModelCatalog`: 47 curated API entries with separate persisted identity,
  model name, label, capabilities, availability, and execution defaults. It also
  owns provider-scoped live reconciliation, legacy aliases, identity hex coding,
  stable scalar ordering, fetched-list caps, and synchronized override snapshots.
  This target depends only on core contracts; it reads no preferences or SDKs.
- `AIModelCatalogStorage`: host-injected live model cache, legacy JSON dictionary
  codec, filtering, and atomic provider transactions. Supply preferences, storage
  key/provider mapping, and notification callback. Unknown provider keys survive;
  malformed data is not rewritten by reads. Override persistence remains injected,
  with revisions for hosts to reject reordered callbacks outside locks.

Catalog fixtures capture the pre-extraction identities/labels/defaults; publishing
this package does not select new model versions. Hosts retain app enum adaptation,
stored selections, preference namespaces, and native-provider runtime policy.


The SwiftAnthropic transport graph constrains swift-distributed-tracing to 1.5.0
and swift-service-context to 1.3.0. Tracing 1.7.0 and ServiceContext 1.4.0 declare
conflicting ServiceContextModule targets on fresh resolution. These graph-only
constraints retain the verified transport API and must remain until a compatible
upstream pair is verified in a fresh downstream graph. AIClientAnthropic explicitly
depends on the same Tracing/ServiceContext products its HTTP transport already uses,
so SwiftPM retains the constraints when resolving AIClientKit transitively.
