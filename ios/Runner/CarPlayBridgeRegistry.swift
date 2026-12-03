import Foundation

/// Shared registry exposing the active Pigeon [CarPlayFlutterApi] to both
/// [CarPlaySceneDelegate] and Siri [AppIntents].
final class CarPlayBridgeRegistry {
  static let shared = CarPlayBridgeRegistry()

  var flutterApi: CarPlayFlutterApi?

  private init() {}
}
