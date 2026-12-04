//
//  SectionGridView.swift
//  EluvioWalletTVOS
//
//  Created by Wayne Tran on 2024-10-24.
//

import EluvioCore
import SwiftUI
import SwiftyJSON

struct SectionGridView: View {
  var property: MediaProperty
  var pageId: String
  var section: MediaPropertySection
  var pageCardThemeId: String? = nil
  var margin: CGFloat = 80
  var useScale = false

  @State var items: [MediaPropertySectionMediaItemViewModel] = []

  var forceDisplay: AspectRatio? = nil
  var showBackground = true
  var topPadding: CGFloat = 10
  var gridSpacing: CGFloat = 34
  var fixedColumnCount: Int? = nil
  /// See MediaGridView.lazy
  var lazy = true
  /// Show the section's filter tabs above the grid, when it has any.
  var showFilterTabs = false

  /// Nil until a tab is picked, which means the first tab ("All", when there is one).
  @State private var selectedFilterValue: String?
  @State var inlineBackgroundUrl: String? = nil
  var hasBackground: Bool {
    if let background = inlineBackgroundUrl {
      if !background.isEmpty {
        return true
      }
    }

    return false
  }

  var title: String {
    return section.displayTitle
  }

  var titleAlignment: Alignment {
    switch section.displayTextJustification.lowercased() {
    case "right": .trailing
    case "center": .center
    default: .leading
    }
  }

  var cardTheme: CardTheme? {
    property.resolveCardTheme(pageThemeId: pageCardThemeId, section: section)
  }

  var showItemTitles: Bool {
    section.display?.showItemTitles != false
  }

  private var gridAlignment: HorizontalAlignment {
    switch section.displayJustification.lowercased() {
    case "center": .center
    case "right": .trailing
    default: .leading
    }
  }

  private var filterTabs: SectionFilterTabs? {
    showFilterTabs ? section.filterTabs : nil
  }

  private var filterValue: String {
    selectedFilterValue ?? filterTabs?.options.first?.value ?? ""
  }

  /// The items narrowed down by the selected filter tab, then capped, so a tab can find items
  /// past the cap.
  private var shownItems: [MediaPropertySectionMediaItemViewModel] {
    let filtered =
      filterTabs.map { tabs in
        items.filter { tabs.matches($0.sectionItem?.media, value: filterValue) }
      } ?? items
    return Array(filtered.prefix(100))
  }

  var body: some View {
    MediaGridView(
      property: property, pageId: pageId, sectionId: section.id,
      title: title, items: shownItems,
      titleAlignment: titleAlignment, gridAlignment: gridAlignment,
      cardTheme: cardTheme, showItemTitles: showItemTitles,
      // The section's aspect ratio applies to every card, like in a carousel. Without one, each
      // card keeps its own.
      forceDisplay: forceDisplay ?? AspectRatio(section.display?.aspect_ratio),
      cardSize: CardSize(section.display?.card_size),
      useScale: useScale,
      margin: margin, topPadding: topPadding,
      backgroundUrl: showBackground ? inlineBackgroundUrl : nil,
      gridSpacing: gridSpacing, fixedColumnCount: fixedColumnCount, lazy: lazy,
      belowTitle: filterTabs.map { tabs in
        AnyView(
          VStack(alignment: .leading, spacing: 20) {
            SectionFilterRow(
              tabs: tabs,
              corners: SectionFilterCorners(filterStyle: property.styling?.filter_style),
              selectedValue: Binding(get: { filterValue }, set: { selectedFilterValue = $0 })
            )
            if shownItems.isEmpty {
              Text("Nothing to display").font(.rowSubtitle)
            }
          }
        )
      }
    )
    // Keyed on section so the grid reloads when the same view instance is
    // handed a different section (e.g. SearchView's single-section layout).
    .task(id: section) {
      guard let content = section.content else { return }
      items =
        content
        .filter { $0.resolvedPermissions?.hide != true }
        .map { MediaPropertySectionMediaItemViewModel.create(item: $0) }
      if showBackground {
        inlineBackgroundUrl = section.display?.inline_background_image?.url
      }
    }
  }
}

/// A media list's contents as a MediaGridView - the media list counterpart of SectionGridView.
struct MediaListGridView: View {
  var property: MediaProperty
  var mediaItemIds: [String]
  var title: String = ""
  var parentMediaItem: MediaPropertySectionMediaItem

  private var items: [MediaPropertySectionMediaItem] {
    MediaItemStore.shared.observeMediaItems(ids: mediaItemIds)
  }

  var body: some View {
    MediaGridView(
      property: property, mediaListId: parentMediaItem.id, title: title,
      items: items
        .filter { $0.resolvedPermissions?.hide != true }
        .map { MediaPropertySectionMediaItemViewModel.create(media: $0) },
      topPadding: 40
    )
    .focusSection()
    .task {
      await MediaItemStore.shared.fetchMediaItems(
        propertyId: property.id,
        ids: mediaItemIds,
        parentPermissions: parentMediaItem.resolvedPermissions,
        permissionStates: property.permission_auth_state ?? [:])
    }
  }
}

/// A titled grid of media cards - the page behind both a section's View All and a media
/// list. Callers turn their own content into view items; this only lays them out.
struct MediaGridView: View {
  var property: MediaProperty
  var pageId: String = ""
  var sectionId: String = ""
  /// Set when these items are the contents of a media list, which autoplay needs to know
  var mediaListId: String = ""
  var title: String
  var items: [MediaPropertySectionMediaItemViewModel]
  var titleAlignment: Alignment = .leading
  var gridAlignment: HorizontalAlignment = .leading
  var cardTheme: CardTheme? = nil
  var showItemTitles = true
  var forceDisplay: AspectRatio? = nil
  var cardSize: CardSize = .medium
  var useScale = false
  var margin: CGFloat = 80
  var topPadding: CGFloat = 10
  var backgroundUrl: String? = nil
  var gridSpacing: CGFloat = 34
  /// Overrides the width-based column count and sizes the cards to fill the width;
  /// still capped at the item count
  var fixedColumnCount: Int? = nil
  /// Build cards only as they near the screen. Turn off for a grid that sits on a scrolling
  /// page below other rows: the focus engine can only move to cards that exist, so if the
  /// grid's first row is just off screen, Down from the row above has nowhere to go.
  var lazy = true
  /// Shown between the title and the grid, like a section's filter tabs.
  var belowTitle: AnyView? = nil

  var aspectRatio: AspectRatio {
    forceDisplay ?? items.first?.thumb_aspect_ratio ?? .square
  }

  var scale: CGFloat {
    // A fixed column count grows the cards to fill their columns
    if fixedColumnCount != nil, width > 0 {
      let naturalWidth =
        MediaCard.baseHeight(cardSize: .medium, aspectRatio: aspectRatio) * aspectRatio.value
      return itemMaxWidth / naturalWidth
    }

    if !useScale {
      return 1.0
    }

    if aspectRatio == .square {
      return 0.8
    } else {
      return 0.7
    }
  }

  @State var width: CGFloat = 0

  private var itemMaxWidth: CGFloat {
    if let fixedColumnCount, width > 0 {
      let gaps = CGFloat(fixedColumnCount - 1) * gridSpacing
      return ((width - gaps) / CGFloat(fixedColumnCount)).rounded(.down)
    }
    if !useScale {
      switch aspectRatio {
      case .square: return 245
      case .portrait: return 320
      default: return 420
      }
    }
    switch aspectRatio {
    case .square: return 240
    case .portrait: return 260
    default: return 280
    }
  }

  // Columns that fit the measured width, capped at the item count so the grid
  // shrink-wraps its content. The parent VStack then aligns the block per
  // gridAlignment (leading reproduces the original full-width layout).
  private var columnCount: Int {
    guard width > 0 else { return 1 }
    let fit =
      fixedColumnCount ?? max(1, Int((width + gridSpacing) / (itemMaxWidth + gridSpacing)))
    return min(fit, max(1, items.count))
  }

  // Width of the column block; centering it in the parent splits the leftover
  // space equally on leading and trailing.
  private var contentWidth: CGFloat {
    CGFloat(columnCount) * itemMaxWidth + CGFloat(columnCount - 1) * gridSpacing
  }

  // Fixed widths so the rendered layout matches contentWidth exactly
  // (adaptive packs at the minimum and would disagree).
  // Using .adaptive won't allow us to center/right align the grid content
  private var columns: [GridItem] {
    Array(repeating: GridItem(.fixed(itemMaxWidth), spacing: gridSpacing), count: columnCount)
  }

  private func card(
    _ item: MediaPropertySectionMediaItemViewModel, forceDisplay: AspectRatio?, scale: CGFloat
  ) -> some View {
    SectionItemView(
      sectionId: sectionId,
      pageId: pageId,
      property: property,
      forceDisplay: forceDisplay,
      cardSize: cardSize,
      titleAlignment: titleAlignment,
      cardTheme: cardTheme,
      showItemTitle: showItemTitles,
      viewItem: item,
      mediaListId: mediaListId,
      scaleFactor: scale
    )
    .padding(.bottom, 40)
  }

  /// A fixed column count (search): fixed-width columns, cards grown to fill them.
  private var fixedColumns: some View {
    LazyVGrid(columns: columns, alignment: .center, spacing: gridSpacing) {
      ForEach(items, id: \.self) { card($0, forceDisplay: aspectRatio, scale: scale) }
    }
    .frame(width: width > 0 ? contentWidth : nil)
  }

  // MARK: Web's grid, for grids without a fixed column count

  /// The grid is only padded on the leading side unless it's centered, so rows add a trailing
  /// margin of their own, to keep cards off the right edge by at least as much.
  private var rowTrailingMargin: CGFloat {
    gridAlignment == .center ? 0 : margin
  }

  /// Web's column count. A 1920pt screen lays out like web does in a 1600px window, which gives
  /// medium landscape cards 4 columns.
  private var webColumns: Int {
    webGridColumns(
      cardSize: cardSize, forcedAspectRatio: forceDisplay,
      windowWidth: UIScreen.main.bounds.width * 5 / 6)
  }

  private var rowWidth: CGFloat { width - rowTrailingMargin }

  /// Every card is as tall as a slot as wide as one of web's columns, shaped by the section's
  /// aspect ratio, or 16:9 when the section mixes them. The columns share the row's width evenly;
  /// web caps a card at 1000px, 1200pt here.
  private var cardHeight: CGFloat {
    let columns = CGFloat(webColumns)
    let columnWidth = min(1200, (rowWidth - (columns - 1) * gridSpacing) / columns)
    return (columnWidth / (forceDisplay ?? .landscape).value).rounded(.down)
  }

  private func cardAspectRatio(_ item: MediaPropertySectionMediaItemViewModel) -> AspectRatio {
    forceDisplay ?? item.thumb_aspect_ratio
  }

  private func cardScale(_ item: MediaPropertySectionMediaItemViewModel) -> CGFloat {
    cardHeight / MediaCard.baseHeight(cardSize: cardSize, aspectRatio: cardAspectRatio(item))
  }

  /// Unlike web, which centers narrower cards in their column, each row takes as many cards as fit
  /// at their own width. A grid of one aspect ratio comes out in web's columns, and square or
  /// portrait cards in a mixed grid share rows with more cards.
  private var rows: [Range<Int>] {
    guard width > 0 else { return [] }
    let height = cardHeight
    return packGridRows(
      widths: items.map { height * cardAspectRatio($0).value },
      rowWidth: rowWidth, spacing: gridSpacing)
  }

  private func flowRow(_ range: Range<Int>) -> some View {
    let height = cardHeight
    return HStack(alignment: .top, spacing: gridSpacing) {
      ForEach(items[range], id: \.self) { item in
        card(item, forceDisplay: forceDisplay, scale: cardScale(item))
          // A card takes all the width it's offered and centers itself in it
          .frame(width: height * cardAspectRatio(item).value)
      }
    }
    .frame(maxWidth: .infinity, alignment: Alignment(horizontal: gridAlignment, vertical: .top))
    .padding(.trailing, rowTrailingMargin)
  }

  var body: some View {
    VStack(alignment: gridAlignment, spacing: 0) {
      HStack {
        if !title.isEmpty {
          Text(title)
            .font(.rowTitle)
          Spacer()
        }
      }
      .padding(.top, topPadding)
      .padding(.bottom, 20)

      if let belowTitle {
        belowTitle.padding(.bottom, 30)
      }

      if fixedColumnCount == nil {
        if lazy {
          LazyVStack(alignment: .leading, spacing: gridSpacing) {
            ForEach(rows, id: \.self) { flowRow($0) }
          }
        } else {
          // The focus engine can only move to cards that exist, see lazy
          VStack(alignment: .leading, spacing: gridSpacing) {
            ForEach(rows, id: \.self) { flowRow($0) }
          }
        }
      } else {
        fixedColumns
      }
    }
    .frame(
      maxWidth: .infinity,
      maxHeight: .infinity,
      alignment: Alignment(horizontal: gridAlignment, vertical: .center)
    )
    // Measures the available width so the grid can shrink to its content width
    // and be centered by the parent VStack (see columnCount / contentWidth).
    .background(
      GeometryReader { proxy in
        Color.clear
          .onChange(of: proxy.size.width, initial: true) { _, newValue in width = newValue }
      }
    )
    .background(
      Group {
        if let url = backgroundUrl {
          // Pinned to the left edge: a wider image is cropped on the right only.
          Color.clear
            .overlay(alignment: .topLeading) {
              ScaledWebImage(url: url, height: UIScreen.main)
                .resizable()
                .aspectRatio(contentMode: .fill)
            }
            .clipped()
            .zIndex(-10)
        }
      }
      .frame(maxWidth: .infinity)
    )
    .padding(gridAlignment == .center ? .horizontal : .leading, margin)
  }
}

/// Web's column count for a grid (GridContentColumns in elv-media-wallet): the window's width
/// divided by the card size's target width, rounded. Square and portrait cards target 2/3 of that
/// width.
func webGridColumns(cardSize: CardSize, forcedAspectRatio: AspectRatio?, windowWidth: CGFloat) -> Int {
  if windowWidth < 500 { return 1 }
  // --property-section-card-width-* in web's variables.css
  let sizeWidth: CGFloat =
    switch cardSize {
    case .extraSmall: 250
    case .small: 300
    case .medium: 400
    case .large: 500
    case .extraLarge: 550
    }
  var targetWidth = min(0.75 * windowWidth, sizeWidth)
  if forcedAspectRatio == .square || forcedAspectRatio == .portrait {
    targetWidth = targetWidth * 2 / 3
  }
  return max(1, Int((windowWidth / targetWidth).rounded()))
}

/// Splits cards of `widths` into rows, in order, each taking as many as fit in `rowWidth` with
/// `spacing` between them. A card wider than the row gets a row of its own.
func packGridRows(widths: [CGFloat], rowWidth: CGFloat, spacing: CGFloat) -> [Range<Int>] {
  var rows: [Range<Int>] = []
  var rowStart = 0
  var usedWidth: CGFloat = 0
  for (index, width) in widths.enumerated() {
    if index > rowStart && usedWidth + spacing + width > rowWidth {
      rows.append(rowStart..<index)
      rowStart = index
      usedWidth = width
    } else {
      usedWidth += index > rowStart ? spacing + width : width
    }
  }
  if rowStart < widths.count { rows.append(rowStart..<widths.count) }
  return rows
}
