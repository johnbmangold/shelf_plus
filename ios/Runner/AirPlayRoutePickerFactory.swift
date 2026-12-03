import AVKit
import Flutter
import UIKit

final class AirPlayRoutePickerView: NSObject, FlutterPlatformView {
  private let pickerView: AVRoutePickerView

  init(frame: CGRect) {
    let picker = AVRoutePickerView(frame: frame)
    if #available(iOS 13.0, *) {
      picker.prioritizesVideoDevices = false
    }
    self.pickerView = picker
    super.init()
  }

  func view() -> UIView {
    return pickerView
  }
}

final class AirPlayRoutePickerFactory: NSObject, FlutterPlatformViewFactory {
  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    return AirPlayRoutePickerView(frame: frame)
  }
}
