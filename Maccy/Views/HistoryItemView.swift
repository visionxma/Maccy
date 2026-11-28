import Defaults
import SwiftUI

struct HistoryItemView: View {
  @Bindable var item: HistoryItemDecorator
  var previous: HistoryItemDecorator?
  var next: HistoryItemDecorator?
  var index: Int

  private var visualIndex: Int? {
    if appState.navigator.isMultiSelectInProgress && item.selectionIndex >= 0 {
      return item.selectionIndex
    }
    return nil
  }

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
    } else if navigator.isMultiSelectInProgress && appState.multiSelectionEnabled {
      // Com itens marcados, clique simples marca/desmarca (cola pelo botão "Colar" no topo ou Enter).
      toggleCheck()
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

  // Apertar e arrastar por cima das linhas: seleciona o intervalo, como texto ou planilha.
  private var dragSelect: some Gesture {
    DragGesture(minimumDistance: 6, coordinateSpace: .named("maccyLista"))
      .onChanged { value in
        guard appState.multiSelectionEnabled else { return }
        let navigator = appState.navigator
        guard let targetId = navigator.rowFrames.first(where: { $0.value.contains(value.location) })?.key,
              let target = appState.history.items.first(where: { $0.id == targetId }) else { return }
        navigator.isKeyboardNavigating = false
        navigator.extendSelection(from: item, to: target, isRange: true)
        navigator.isManualMultiSelect = true
        navigator.selectionAnchor = item
      }
  }

  // Clique na bolinha: marca/desmarca só com o mouse, sem tecla.
  private func toggleCheck() {
    let navigator = appState.navigator
    navigator.isKeyboardNavigating = false
    if navigator.isMultiSelectInProgress && item.isSelected && navigator.selection.count <= 1 {
      // Desmarcar o único marcado: sai do modo de seleção.
      navigator.isManualMultiSelect = false
      navigator.selectionAnchor = nil
      return
    }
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
      selectionIndex: visualIndex,
      selectionAppearance: selectionAppearance,
      onToggleCheck: checkAction
    ) {
      Text(verbatim: item.title)
    }
    .onAppear {
      item.ensureThumbnailImage()
    }
    .background(
      GeometryReader { geo in
        Color.clear
          .onAppear { appState.navigator.rowFrames[item.id] = geo.frame(in: .named("maccyLista")) }
          .onChange(of: geo.frame(in: .named("maccyLista"))) { _, f in appState.navigator.rowFrames[item.id] = f }
      }
    )
    .simultaneousGesture(dragSelect)
    .onTapGesture {
      performSelect()
    }
  }
}
