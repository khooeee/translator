import Foundation
import TranslatorCore

/// The samples to play, with what each one says. Audio sits next to the
/// manifest, in `out`.
struct Manifest: Decodable {
    struct Sample: Decodable {
        let id: String
        let language: String
        let text: String
        let english: String
    }

    let samples: [Sample]

    static func load(from url: URL) -> Manifest {
        do {
            return try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: url))
        } catch {
            fail("cannot read \(url.path): \(error)")
        }
    }

    /// The audio of every sample the options select, repeated for each loop.
    func clips(for options: Options) -> [PCMFileAudioSource.Clip] {
        let audioDirectory = options.manifest.deletingLastPathComponent().appendingPathComponent("out")
        let once = samples.filter { options.only?.contains($0.id) ?? true }.map { sample in
            let url = audioDirectory.appendingPathComponent("\(sample.id).pcm")
            guard let pcm = try? Data(contentsOf: url) else {
                fail("missing \(url.path); run python3 -I tools/samples/make_samples.py")
            }
            return PCMFileAudioSource.Clip(id: sample.id, pcm: pcm)
        }
        return Array(repeating: once, count: max(1, options.loops)).flatMap { $0 }
    }
}
