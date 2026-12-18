//
//  SectionFilterRow.swift
//  EluvioWalletTVOS
//

import EluvioCore
import SwiftUI

/// Corners of "box" filter tabs, from the Property's `styling.filter_style`, like the web wallet.
enum SectionFilterCorners {
  case rounded, squared, alternating

  init(filterStyle: String?) {
    switch filterStyle {
    case "squared": self = .squared
    case "alternating": self = .alternating
    default: self = .rounded
    }
  }

  var shape: UnevenRoundedRectangle {
    let radius: CGFloat = 10
    return switch self {
    case .rounded: UnevenRoundedRectangle(cornerRadii: .init(
      topLeading: radius, bottomLeading: radius, bottomTrailing: radius, topTrailing: radius))
    case .squared: UnevenRoundedRectangle(cornerRadii: .init())
    // Only the top-left and bottom-right corners are rounded.
    case .alternating: UnevenRoundedRectangle(cornerRadii: .init(
      topLeading: radius, bottomTrailing: radius))
    }
  }
}

/// A section's filter tabs. Pressing a tab selects it. Pressing the selected tab goes back to all
/// the items, and moves focus to the "All" tab, or to the first item when there's no such tab.
/// Styles follow the web wallet's: box (outlined chips), text (plain labels) and image (the
/// option's image, with its name below while it's focused or selected).
struct SectionFilterRow: View {
  var tabs: SectionFilterTabs
  var corners: SectionFilterCorners
  /// Empty for "All", even when there's no tab for it.
  @Binding var selectedValue: String
  /// Focuses the first of the items the tabs filter.
  var focusItems: () -> Void
  /// Whether focus can move onto the tabs. They stay focusable while one has focus.
  var canFocus = true
  /// Called with whether one of the tabs has focus.
  var onFocusChange: (Bool) -> Void = { _ in }
  /// Centers the tabs when they fit on screen. They still scroll from the left when they don't.
  var centered = false

  @FocusState private var focusedValue: String?
  @State private var width: CGFloat = 0

  private var hasAll: Bool { tabs.options.contains { $0.value.isEmpty } }

  private func press(_ value: String) {
    guard selectedValue == value else {
      selectedValue = value
      return
    }
    selectedValue = ""
    if hasAll {
      focusedValue = ""
    } else {
      focusItems()
    }
  }

  private var spacing: CGFloat {
    switch tabs.style {
    // The web spaces box tabs 15px apart, plus each tab's 5px right margin (x1.5 for TV).
    case .box: 30
    case .text: 12
    case .image: 15
    }
  }

  var body: some View {
    ScrollView(.horizontal) {
      HStack(spacing: spacing) {
        ForEach(tabs.options, id: \.self) { option in
          SectionFilterTab(
            option: option,
            style: tabs.style,
            corners: corners,
            selected: selectedValue == option.value,
            // With no "All" tab to show that nothing is filtered out, every tab looks selected
            // instead.
            looksSelected: selectedValue == option.value || (!hasAll && selectedValue.isEmpty),
            focused: focusedValue == option.value,
            onSelect: { press(option.value) }
          )
          .focused($focusedValue, equals: option.value)
          .disabled(!canFocus && focusedValue == nil)
        }
      }
      .frame(minWidth: centered ? width : 0)
    }
    .background(
      GeometryReader { proxy in
        Color.clear
          .onChange(of: proxy.size.width, initial: true) { _, newValue in width = newValue }
      }
    )
    // Scroll views clip, which would cut off the focused tab's scale and glow.
    .scrollClipDisabled()
    .focusSection()
    // Entering the row lands on the selected tab, rather than the closest one.
    .defaultFocus($focusedValue, selectedValue, priority: .userInitiated)
    .onChange(of: focusedValue) { _, value in
      onFocusChange(value != nil)
    }
  }
}

private struct SectionFilterTab: View {
  var option: SectionFilterTabs.Option
  var style: SectionFilterTabs.Style
  var corners: SectionFilterCorners
  var selected: Bool
  var looksSelected: Bool
  var focused: Bool
  var onSelect: () -> Void

  private var label: String { option.value.isEmpty ? "All" : option.value }
  private var active: Bool { looksSelected || focused }

  var body: some View {
    Button(action: onSelect) {
      switch style {
      case .box: box
      case .text: text
      case .image: image
      }
    }
    .buttonStyle(SectionFilterTabButtonStyle())
    .focusEffectDisabled()
    // Only while focused: scaling grows the tab past its edges, so a selected first tab would
    // stick out past the View All button above it.
    .scaleEffect(focused ? 1.08 : 1)
    // Selected and focused look the same on the web, so tell focus apart with a glow, like the
    // toolbar buttons.
    .shadow(color: focused ? ToolbarIcon.glow : .clear, radius: 10)
    .animation(.easeOut(duration: 0.15), value: focused)
    // An image tab's name goes in the space below it, over that space rather than in it, so a long
    // name is cut off instead of widening the tab.
    .padding(.bottom, style == .image ? 30 : 0)
    .overlay(alignment: .bottom) {
      if style == .image { imageLabel }
    }
  }

  /// Copied from the web wallet's .attribute-filter__option--box (x1.5 for TV).
  private var box: some View {
    // --property-text-secondary
    let unselected = Color(hex: 0xCCCCCC)
    return Text(label)
      // The section page's filter font size, 14px.
      .font(.system(size: 21, weight: .semibold))
      .lineLimit(1)
      .foregroundStyle(active ? Color.black : unselected)
      .padding(.horizontal, 30)
      .padding(.vertical, 8)
      .frame(minWidth: 180)
      // --property-text-primary, for every active state.
      .background(active ? Color.white : Color.clear, in: corners.shape)
      .overlay(corners.shape.strokeBorder(active ? Color.white : unselected, lineWidth: 1.5))
  }

  private var text: some View {
    Text(label)
      .font(.system(size: 24))
      .lineLimit(1)
      .foregroundStyle(focused ? Color.black : looksSelected ? Color.white : Color(hex: 0x7B7B7B))
      .padding(.horizontal, 15)
      .padding(.vertical, 8)
      .background(focused ? Color.white : Color.clear, in: RoundedRectangle(cornerRadius: 8))
  }

  private var image: some View {
    ScaledWebImage(url: option.imageUrl ?? "", height: 120)
      .resizable()
      .scaledToFit()
      .frame(height: 120)
      .clipShape(RoundedRectangle(cornerRadius: 20))
      .opacity(active ? 1 : 0.5)
      .accessibilityLabel(label)
  }

  /// The image's name while it's focused or selected, a touch smaller than card titles. "All" has
  /// none.
  private var imageLabel: some View {
    Text(option.value)
      .font(.system(size: 18))
      .lineLimit(1)
      // Not on every tab when they all only look selected.
      .opacity(selected || focused ? 1 : 0)
  }
}

/// Draws the tab as is: the tab shows focus and selection itself.
private struct SectionFilterTabButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
  }
}
