// Runs the app's translation pipeline end to end, outside the app: real
// TranslationSession, WebSocket STT client and Inworld client, with audio
// from files instead of the microphone. Reports recognition accuracy,
// language detection, latency, cost, reconnects and memory.
//
//   INWORLD_API_KEY=... swift run translator-cli tools/samples/manifest.json
//
// Options:
//   --base-url URL      Inworld API base (default https://api.inworld.ai);
//                       point it at tools/mock-inworld for a run without a key
//   --speed X           playback speed; 1 is real time (default 1)
//   --loops N           play the whole manifest N times in one session (default 1)
//   --only a,b          play only these sample IDs
//   --drop-every SECS   cut the STT connection this often (mock server only)
//   --model ID          translation model
//   --reasoning-effort LEVEL  reasoning_effort sent with each translation
//                       (default none)
//   --server-turn-defaults   compare with the server's turn detection settings
//   --mode MODE         conversation (default) or speech: longer turns,
//                       whole sentences, more context
//   --speak             also turn each translation into speech with Inworld
//                       TTS (not played out loud) and report how long the
//                       audio takes to start. Clips wait while speech "plays",
//                       so the run takes longer.
//   --speaking-rate X   speed of spoken translations, 0.5–1.5 (default 1)
//   --report PATH       also write the report as JSON
//   --stt-price X       USD per hour of audio (default 0.15, On-Demand)
//   --input-price X     USD per million input tokens (default 0.30)
//   --output-price X    USD per million output tokens (default 2.50)
//   --tts-price X       USD per million characters spoken (default 15)

import Darwin
import Foundation
import TranslatorCore

let options = Options.parse(CommandLine.arguments)
guard let apiKey = ProcessInfo.processInfo.environment["INWORLD_API_KEY"], !apiKey.isEmpty else {
    fail("set INWORLD_API_KEY (any value works with the mock server)")
}
let manifest = Manifest.load(from: options.manifest)
let clips = manifest.clips(for: options)

// MARK: - Session

var clientConfiguration = InworldClient.Configuration(baseURL: options.baseURL)
if let model = options.model { clientConfiguration.translationModel = model }
if let effort = options.reasoningEffort { clientConfiguration.translationReasoningEffort = effort }
let speakingRate = options.speakingRate
let client = InworldClient(configuration: clientConfiguration, selectedSpeakingRate: { speakingRate }) { apiKey }
let translator = MeteredTranslator(client)
let synthesizer = MeteredSynthesizer(client)
let audio = PCMFileAudioSource(playlist: clips, speed: options.speed)

var sessionConfiguration = TranslationSession.Configuration()
if options.useServerTurnDefaults {
    sessionConfiguration.conversation.stt = STTConfiguration()
    sessionConfiguration.speech.stt = STTConfiguration()
}
sessionConfiguration.idleTimeout = nil
let session = TranslationSession(
    audio: audio,
    connector: WebSocketSTTConnector(),
    credentials: client,
    translator: translator,
    connectivity: AlwaysOnline(),
    speech: (synthesizer, audio),
    configuration: sessionConfiguration
)
await session.setSpeaksTranslations(options.speak)

// MARK: - Run

let collector = Collector()
let startedAt = Date()
var memory = MemoryLog(startedAt: startedAt)

print("Playing \(clips.count) clips in \(options.mode) mode (\(String(format: "%.0f", PCM16.seconds(ofBytes: clips.reduce(0) { $0 + $1.pcm.count }, sampleRate: AudioChunk.sampleRate)))s of speech) at \(options.speed)x against \(options.baseURL.absoluteString)\n")

let consumer = Task {
    for await event in session.events { collector.handle(event) }
}

let dropper = Task {
    guard let interval = options.dropEvery else { return }
    var request = URLRequest(url: options.baseURL.appendingPathComponent("__mock/drop"))
    request.httpMethod = "POST"
    while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(interval))
        if Task.isCancelled { return }
        _ = try? await URLSession.shared.data(for: request)
        print("  ✂ dropped the STT connection")
    }
}

await session.start(mode: options.mode)
while !audio.isFinished {
    try? await Task.sleep(for: .seconds(1))
    memory.sampleIfDue()
    if collector.statuses.last == .idle { break }
}
// Let the last turn finalize and translate, as a user would before tapping Stop.
try? await Task.sleep(for: .seconds(3))
if options.speak {
    // And let the phone finish talking, within reason.
    let deadline = Date().addingTimeInterval(30)
    while collector.speaking != nil, Date() < deadline {
        try? await Task.sleep(for: .milliseconds(200))
    }
}
dropper.cancel()
await session.stop()
try? await Task.sleep(for: .milliseconds(300))
consumer.cancel()
memory.sample()

// MARK: - Report

let report = RunReport(
    options: options,
    samples: manifest.samples,
    collector: collector,
    audio: audio,
    translation: translator.usage,
    speech: synthesizer.usage,
    elapsed: Date().timeIntervalSince(startedAt),
    memory: memory
)
report.printSummary()
if let url = options.report { try report.write(to: url) }

// Fail the run for scripts when phrases arrived out of order or unsettled.
if report.integrity.problems > 0 { exit(1) }
