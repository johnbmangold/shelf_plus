import CarPlay
import UIKit

@MainActor
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
  private var interfaceController: CPInterfaceController?
  private var rootTemplates: [(parentId: String, template: CPListTemplate)] = []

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

    rootTemplates = [
      ("continue_listening", continueTab),
      ("downloads", downloadsTab),
      ("libraries", librariesTab),
    ]

    CarPlayBridgeRegistry.shared.onFlutterApiReady = { [weak self] in
      self?.reloadRootTabs()
    }

    let tabBar = CPTabBarTemplate(templates: [continueTab, downloadsTab, librariesTab])
    interfaceController.setRootTemplate(tabBar, animated: false, completion: nil)
  }

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didDisconnectInterfaceController interfaceController: CPInterfaceController
  ) {
    CarPlayBridgeRegistry.shared.onFlutterApiReady = nil
    rootTemplates.removeAll()
    self.interfaceController = nil
  }

  private func reloadRootTabs() {
    for entry in rootTemplates {
      loadChildren(parentId: entry.parentId, into: entry.template)
    }
  }

  private func configureNowPlayingTemplate() {
    let nowPlaying = CPNowPlayingTemplate.shared
    let rateButton = CPNowPlayingPlaybackRateButton { _ in
      Task { @MainActor in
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

  private func loadChildren(
    parentId: String,
    into template: CPListTemplate,
    attempt: Int = 0
  ) {
    guard let api = CarPlayBridgeRegistry.shared.flutterApi else { return }
    Task { @MainActor [weak self] in
      guard let self else { return }
      let items: [CarPlayBrowseItem]
      do {
        items = try await api.getChildren(parentMediaId: parentId)
      } catch {
        // Retry briefly if CarPlay connected while Dart is still registering
        // CarPlayFlutterApi during cold launch.
        if attempt < 3 {
          try? await Task.sleep(nanoseconds: 500_000_000)
          if self.interfaceController != nil {
            self.loadChildren(parentId: parentId, into: template, attempt: attempt + 1)
          }
        }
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
              if let controller = self.interfaceController,
                 !controller.templates.contains(CPNowPlayingTemplate.shared) {
                controller.pushTemplate(
                  CPNowPlayingTemplate.shared,
                  animated: true,
                  completion: nil
                )
              }
              completion()
            }
          } else {
            let child = CPListTemplate(title: entry.title, sections: [])
            self.loadChildren(parentId: entry.id, into: child)
            if let controller = self.interfaceController,
               controller.templates.count < 5 {
              controller.pushTemplate(child, animated: true, completion: nil)
            }
            completion()
          }
        }
        return item
      }
      template.updateSections([CPListSection(items: listItems)])
    }
  }
}
