import Foundation

/// Shared registry exposing the active Pigeon [CarPlayFlutterApi] to both
/// [CarPlaySceneDelegate] and Siri [AppIntents].
@MainActor
final class CarPlayBridgeRegistry {
  static let shared = CarPlayBridgeRegistry()

  var onFlutterApiReady: (() -> Void)?

  var flutterApi: CarPlayFlutterApi? {
    didSet {
      if flutterApi != nil {
        onFlutterApiReady?()
      }
    }
  }

  private init() {}
}
