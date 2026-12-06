import Foundation

/// Pigeon [IosAudioEngineHostApi] implementation delegating to [IosAudioDspEngine].
final class AudioDspHostApiImpl: IosAudioEngineHostApi {
  private let engine: IosAudioDspEngine

  init(flutterApi: IosAudioEngineFlutterApi) {
    engine = IosAudioDspEngine(
      onSnapshot: { snapshot in
        Task { @MainActor in
          try? await flutterApi.onPlaybackStateChanged(snapshot: snapshot)
        }
      },
      onCompleted: {
        Task { @MainActor in
          try? await flutterApi.onTrackCompleted()
        }
      }
    )
  }

  func loadTrack(request: IosAudioTrackRequest) async throws {
    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
      engine.loadTrack(request: request) { result in
        continuation.resume(with: result)
      }
    }
  }

  func play() throws {
    engine.play()
  }

  func pause() throws {
    engine.pause()
  }

  func stop() throws {
    engine.stop()
  }

  func seek(positionSec: Double) throws {
    engine.seek(positionSec: positionSec)
  }

  func setSpeed(speed: Double) throws {
    engine.setSpeed(speed)
  }

  func setVolume(volume: Double) throws {
    engine.setVolume(volume)
  }

  func setSkipSilence(enabled: Bool) throws {
    engine.setSkipSilence(enabled)
  }

  func setDspConfig(config: IosAudioDspConfig) throws {
    engine.setDspConfig(config)
  }
}
