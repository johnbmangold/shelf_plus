import Foundation

/// iOS host implementation for [CastHostApi]. Audio output routing on iOS is
/// handled natively via AirPlay (`AVRoutePickerView`).
final class CastHostApiImpl: CastHostApi {
  func showDevicePicker() throws {}
  func loadMedia(request: CastMediaRequest) throws {}
  func play() throws {}
  func pause() throws {}
  func seek(positionSec: Double) throws {}
  func setSpeed(speed: Double) throws {}
  func disconnect() throws {}

  func getSessionState() throws -> CastSessionSnapshot {
    return CastSessionSnapshot(
      status: .disconnected,
      deviceName: nil,
      positionSec: 0.0,
      isPlaying: false
    )
  }
}
