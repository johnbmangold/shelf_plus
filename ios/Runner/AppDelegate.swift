import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    HomeWidgetHostApiSetup.setUp(
      binaryMessenger: messenger,
      api: HomeWidgetHostApiImpl()
    )
    CastHostApiSetup.setUp(
      binaryMessenger: messenger,
      api: CastHostApiImpl()
    )
    CarPlayBridgeRegistry.shared.flutterApi = CarPlayFlutterApi(
      binaryMessenger: messenger
    )
    IosAudioEngineHostApiSetup.setUp(
      binaryMessenger: messenger,
      api: AudioDspHostApiImpl(
        flutterApi: IosAudioEngineFlutterApi(binaryMessenger: messenger)
      )
    )
    engineBridge.applicationRegistrar.register(
      AirPlayRoutePickerFactory(),
      withId: "com.shcworks.shelfplus/airplay_route_picker"
    )
  }
}
