import Foundation

/// A section's filter tabs, as the API serves them. Secondary filters and grouping aren't
/// supported yet.
public struct SectionFilters: Codable {
  /// The attribute to filter by. "__media-type" filters by the media's type instead.
  public var primary_filter: String?
  /// The tabs, in order. An empty value is the "All" tab.
  public var filter_options: [SectionFilterOption]?
  /// "box" (the default), "text" or "image".
  public var primary_filter_style: String?
  /// False means the tabs only show on the section's "View All" page.
  public var show_primary_filter_in_page_view: Bool?
}

public struct SectionFilterOption: Codable {
  public var primary_filter_value: String?
  public var primary_filter_image: ImageLink?
  public var primary_filter_image_tv: ImageLink?
}

/// A section's filter tabs, ready to show.
public struct SectionFilterTabs: Equatable {
  public enum Style { case box, text, image }

  public struct Option: Hashable {
    /// An empty value is the "All" tab.
    public let value: String
    public let imageUrl: String?
  }

  /// "__media-type" filters by the media's type instead of an attribute.
  public let attributeId: String
  /// The tabs, in order.
  public let options: [Option]
  public let style: Style
  /// False means the tabs only show on the section's "View All" page.
  public let showOnPage: Bool

  /// Whether `media` belongs under the tab with `value`. Every item belongs under "All".
  public func matches(_ media: MediaPropertySectionMediaItem?, value: String) -> Bool {
    if value.isEmpty { return true }
    guard let media else { return false }
    if attributeId == "__media-type" {
      return media.media_type == value
    }
    return media.attributes?[attributeId]?.contains(value) == true
  }
}

extension MediaPropertySection {
  /// The section's filter tabs, whether or not they show on the page. Nil when it has none.
  public var filterTabs: SectionFilterTabs? {
    guard let filters, let attributeId = filters.primary_filter, !attributeId.isEmpty else {
      return nil
    }
    let options = (filters.filter_options ?? []).map {
      SectionFilterTabs.Option(
        value: $0.primary_filter_value ?? "",
        // Prefer the TV image, like the search page's filters do.
        imageUrl: ($0.primary_filter_image_tv ?? $0.primary_filter_image)?.url
      )
    }
    // A lone "All" tab isn't worth showing.
    guard options.contains(where: { !$0.value.isEmpty }) else { return nil }

    let style: SectionFilterTabs.Style =
      switch filters.primary_filter_style {
      case "text": .text
      // Only when every tab has an image to show.
      case "image" where options.allSatisfy({ !($0.imageUrl ?? "").isEmpty }): .image
      default: .box
      }
    return SectionFilterTabs(
      attributeId: attributeId,
      options: options,
      style: style,
      showOnPage: filters.show_primary_filter_in_page_view == true
    )
  }
}
