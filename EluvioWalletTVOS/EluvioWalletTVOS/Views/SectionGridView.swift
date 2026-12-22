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

  @State var items: [MediaPropertySectionMediaItemViewModel] = []

  var forceDisplay: AspectRatio? = nil
  var showBackground = true
  var topPadding: CGFloat = 10
  var gridSpacing: CGFloat = 34
  /// See MediaGridView.lazy
  var lazy = true
  /// Show the section's filter tabs above the grid, when it has any.
  var showFilterTabs = false
  /// See MediaGridView.centerHeader
  var centerHeader = false

  /// Empty for "All", where the grid starts, even when there's no tab for it.
  @State private var selectedFilterValue = ""
  /// Bumped to move focus to the grid's first card.
  @State private var focusFirstCard = 0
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

  /// The items narrowed down by the selected filter tab, then capped, so a tab can find items
  /// past the cap.
  private var shownItems: [MediaPropertySectionMediaItemViewModel] {
    let filtered =
      filterTabs.map { tabs in
        items.filter { tabs.matches($0.sectionItem?.media, value: selectedFilterValue) }
      } ?? items
    return Array(filtered.prefix(100))
  }

  var body: some View {
    MediaGridView(
      property: property, pageId: pageId, sectionId: section.id,
      title: title, titleIcon: section.display?.title_icon?.url ?? "", items: shownItems,
      titleAlignment: titleAlignment, gridAlignment: gridAlignment,
      cardTheme: cardTheme, showItemTitles: showItemTitles,
      // The section's aspect ratio applies to every card, like in a carousel. Without one, each
      // card keeps its own.
      forceDisplay: forceDisplay ?? AspectRatio(section.display?.aspect_ratio),
      cardSize: CardSize(section.display?.card_size),
      margin: margin, topPadding: topPadding,
      backgroundUrl: showBackground ? inlineBackgroundUrl : nil,
      gridSpacing: gridSpacing, lazy: lazy,
      focusFirstCard: focusFirstCard,
      centerHeader: centerHeader,
      belowTitle: filterTabs.map { tabs in
        AnyView(
          VStack(alignment: centerHeader ? .center : .leading, spacing: 20) {
            SectionFilterRow(
              tabs: tabs,
              corners: SectionFilterCorners(filterStyle: property.styling?.filter_style),
              selectedValue: $selectedFilterValue,
              focusItems: { focusFirstCard += 1 },
              centered: centerHeader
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
      topPadding: 40,
      centerHeader: true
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
  /// Shown before the title, like a carousel's title icon.
  var titleIcon: String = ""
  var items: [MediaPropertySectionMediaItemViewModel]
  var titleAlignment: Alignment = .leading
  var gridAlignment: HorizontalAlignment = .leading
  var cardTheme: CardTheme? = nil
  var showItemTitles = true
  var forceDisplay: AspectRatio? = nil
  var cardSize: CardSize = .medium
  var margin: CGFloat = 80
  var topPadding: CGFloat = 10
  var backgroundUrl: String? = nil
  var gridSpacing: CGFloat = 34
  /// Build cards only as they near the screen. Turn off for a grid that sits on a scrolling
  /// page below other rows: the focus engine can only move to cards that exist, so if the
  /// grid's first row is just off screen, Down from the row above has nowhere to go.
  var lazy = true
  /// Moves focus to the first card whenever it changes.
  var focusFirstCard = 0
  /// Centers the title and what's below it on the screen, whatever the grid's alignment, and
  /// makes the title a page title.
  var centerHeader = false
  /// Shown between the title and the grid, like a section's filter tabs.
  var belowTitle: AnyView? = nil

  @State var width: CGFloat = 0
  @FocusState private var focusedCard: MediaPropertySectionMediaItemViewModel?

  private func card(_ item: MediaPropertySectionMediaItemViewModel, scale: CGFloat) -> some View {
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
    .focused($focusedCard, equals: item)
  }

  // MARK: Web's grid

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
        card(item, scale: cardScale(item))
          // A card takes all the width it's offered and centers itself in it
          .frame(width: height * cardAspectRatio(item).value)
      }
    }
    .frame(maxWidth: .infinity, alignment: Alignment(horizontal: gridAlignment, vertical: .top))
    .padding(.trailing, rowTrailingMargin)
  }

  var body: some View {
    VStack(alignment: gridAlignment, spacing: 0) {
      VStack(alignment: centerHeader ? .center : .leading, spacing: 0) {
        HStack(alignment: .center, spacing: 20) {
          if !titleIcon.isEmpty {
            ScaledWebImage(url: titleIcon, height: 60)
              .resizable()
              .aspectRatio(contentMode: .fit)
              .frame(width: 60, height: 60)
          }
          if !title.isEmpty {
            Text(title)
              // A page title, not a row's
              .font(centerHeader ? .sectionContainerTitle : .rowTitle)
            if !centerHeader { Spacer() }
          }
        }
        .padding(.top, topPadding)
        .padding(.bottom, 20)

        if let belowTitle {
          belowTitle.padding(.bottom, 30)
        }
      }
      .frame(maxWidth: centerHeader ? .infinity : nil)
      // Matches the leading margin, so the header is centered on the screen
      .padding(.trailing, centerHeader ? rowTrailingMargin : 0)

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
    }
    // minWidth 0: take the width offered, not the rows' width. The rows were packed into the last
    // width measured, so letting them size the grid would keep it from ever shrinking (when a
    // section's logo appears next to it), and widen the whole page.
    .frame(
      minWidth: 0,
      maxWidth: .infinity,
      maxHeight: .infinity,
      alignment: Alignment(horizontal: gridAlignment, vertical: .center)
    )
    .onChange(of: focusFirstCard) {
      // After the new cards are drawn, so the first one is there to focus.
      DispatchQueue.main.async { focusedCard = items.first }
    }
    // Measures the available width, which the rows are packed into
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
