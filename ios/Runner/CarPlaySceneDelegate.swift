import CarPlay
import UIKit

final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
  private var interfaceController: CPInterfaceController?

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didConnect interfaceController: CPInterfaceController
  ) {
    self.interfaceController = interfaceController
    configureNowPlayingTemplate()

    let continueTab = makeListTemplate(
      title: "Continue Listening",
      systemImage: "play.circle",
      parentId: "continue_listening"
    )
    let downloadsTab = makeListTemplate(
      title: "Downloads",
      systemImage: "arrow.down.circle",
      parentId: "downloads"
    )
    let librariesTab = makeListTemplate(
      title: "Libraries",
      systemImage: "books.vertical",
      parentId: "libraries"
    )

    let tabBar = CPTabBarTemplate(templates: [continueTab, downloadsTab, librariesTab])
    interfaceController.setRootTemplate(tabBar, animated: false, completion: nil)
  }

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didDisconnectInterfaceController interfaceController: CPInterfaceController
  ) {
    self.interfaceController = nil
  }

  private func configureNowPlayingTemplate() {
    let nowPlaying = CPNowPlayingTemplate.shared
    let rateButton = CPNowPlayingPlaybackRateButton { _ in
      Task {
        try? await CarPlayBridgeRegistry.shared.flutterApi?.cyclePlaybackSpeed()
      }
    }
    nowPlaying.updateNowPlayingButtons([rateButton])
  }

  private func makeListTemplate(
    title: String,
    systemImage: String,
    parentId: String
  ) -> CPListTemplate {
    let template = CPListTemplate(title: title, sections: [])
    template.tabImage = UIImage(systemName: systemImage)
    loadChildren(parentId: parentId, into: template)
    return template
  }

  private func loadChildren(parentId: String, into template: CPListTemplate) {
    guard let api = CarPlayBridgeRegistry.shared.flutterApi else { return }
    Task { @MainActor [weak self] in
      guard let self else { return }
      guard let items = try? await api.getChildren(parentMediaId: parentId) else {
        return
      }
      let listItems: [CPListItem] = items.map { entry in
        let item = CPListItem(text: entry.title, detailText: entry.subtitle)
        item.handler = { [weak self] _, completion in
          guard let self else {
            completion()
            return
          }
          if entry.playable {
            Task { @MainActor in
              try? await CarPlayBridgeRegistry.shared.flutterApi?.playMediaId(
                mediaId: entry.id
              )
              self.interfaceController?.pushTemplate(
                CPNowPlayingTemplate.shared,
                animated: true,
                completion: nil
              )
              completion()
            }
          } else {
            let child = CPListTemplate(title: entry.title, sections: [])
            self.loadChildren(parentId: entry.id, into: child)
            self.interfaceController?.pushTemplate(child, animated: true, completion: nil)
            completion()
          }
        }
        return item
      }
      template.updateSections([CPListSection(items: listItems)])
    }
  }
}
