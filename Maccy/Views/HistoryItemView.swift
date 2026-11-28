import Defaults
import SwiftUI

struct HistoryItemView: View {
  @Bindable var item: HistoryItemDecorator
  var previous: HistoryItemDecorator?
  var next: HistoryItemDecorator?
  var index: Int

  private var selectionAppearance: SelectionAppearance {
    let previousSelected = previous?.isSelected ?? false
    let nextSelected = next?.isSelected ?? false
    switch (previousSelected, nextSelected) {
    case (true, false):
      return .topConnection
    case (false, true):
      return .bottomConnection
    case (true, true):
      return .topBottomConnection
    default:
      return .none
    }
  }

  @Default(.showHexColorSwatch) private var showHexColorSwatch
  @Environment(AppState.self) private var appState

  private var colorSwatchImage: NSImage? {
    guard showHexColorSwatch else { return nil }
    return ColorImage.from(item.title)
  }

  private func performSelect() {
    let navigator = appState.navigator
    let mouseFlags = NSEvent.modifierFlags.intersection(.deviceIndependentFlagsMask)
    if mouseFlags.contains(.command) && appState.multiSelectionEnabled {
      // ⌘ + clique: marca/desmarca o item, como no Finder.
      navigator.isKeyboardNavigating = false
      if !navigator.isMultiSelectInProgress && !item.isSelected {
        if let lead = navigator.leadHistoryItem { navigator.addToSelection(item: lead) }
      }
      navigator.addToSelection(item: item)
      navigator.isManualMultiSelect = true
      navigator.selectionAnchor = item
    } else if mouseFlags.contains(.shift) && appState.multiSelectionEnabled {
      // ⇧ + clique: seleciona o intervalo desde o último item marcado.
      navigator.isKeyboardNavigating = false
      let anchor = navigator.selectionAnchor ?? appState.history.firstVisibleItem ?? item
      navigator.extendSelection(from: anchor, to: item, isRange: true)
      navigator.isManualMultiSelect = true
    } else if navigator.isMultiSelectInProgress && item.isSelected {
      // Clique simples num item já marcado: cola todos os marcados.
      let items = navigator.selection.items
      Task { appState.history.pasteMultiple(items, flags: []) }
    } else {
      navigator.isManualMultiSelect = false
      navigator.selectionAnchor = item
      let flags = NSEvent.ModifierFlags.currentModifierFlags
      Task {
        appState.history.select(item, flags: flags)
      }
    }
  }

  private var checkAction: (() -> Void)? {
    guard appState.multiSelectionEnabled else { return nil }
    return { toggleCheck() }
  }

  // Clique na bolinha: marca/desmarca só com o mouse, sem tecla.
  private func toggleCheck() {
    let navigator = appState.navigator
    navigator.isKeyboardNavigating = false
    if !navigator.isMultiSelectInProgress {
      // Primeira bolinha: começa a seleção só com este item.
      navigator.select(item: item)
      navigator.isManualMultiSelect = true
      navigator.selectionAnchor = item
      return
    }
    navigator.addToSelection(item: item)
    navigator.isManualMultiSelect = true
    navigator.selectionAnchor = item
  }

  var body: some View {
    ListItemView(
      id: item.id,
      selectionId: item.id,
      appIcon: item.applicationImage,
      image: item.thumbnailImage,
      accessoryImage: item.thumbnailImage != nil ? nil : colorSwatchImage,
      attributedTitle: item.attributedTitle,
      shortcuts: item.shortcuts,
      isSelected: item.isSelected,
      selectionIndex: item.multiSelectionIndex,
      selectionAppearance: selectionAppearance,
      accessibilityLabel: item.accessibilityLabel,
      onToggleCheck: checkAction
    ) {
      Text(verbatim: item.title)
    }
    .accessibilityIdentifier("copy-history-item")
    .buttonAction(performSelect)
    .onAppear {
      item.ensureThumbnailImage()
    }
    .accessibilityAction(named: Text(item.isPinned ? "history_item_unpin_action" : "history_item_pin_action")) {
      appState.history.togglePin(item)
    }
    .accessibilityAction(named: Text("history_item_delete_action")) {
      appState.history.delete(item)
    }
  }
}
