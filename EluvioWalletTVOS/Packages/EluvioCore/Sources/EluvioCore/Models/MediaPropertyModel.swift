//
//  MediaPropertyModel.swift
//  EluvioWalletTVOS
//
//  Created by Wayne Tran on 2024-06-10.
//

import Foundation
import SwiftyJSON

public struct PagedContent<T: Codable>: Codable {
  public var contents: [T] = []
  public var paging: ResponsePaging = .init()
}

public struct ResponsePaging: Codable {
  public var start: Int = 0
  public var limit: Int = 0
  public var total: Int = 0
}

public typealias MediaPropertiesResponse = PagedContent<MediaProperty>
public typealias MediaPropertySectionsResponse = PagedContent<MediaPropertySection>
public typealias MediaPropertyItemsResponse = PagedContent<MediaPropertySectionMediaItem>

public class MediaProperty: Codable, Identifiable, Hashable, Permissionable {
  public var associated_marketplaces: [AssociatedMarketplaces]?
  public var tv_header_logo: ImageLink?
  public var header_logo: ImageLink?
  public var id: String = ""
  public var image: ImageLink?
  public var image_tv: ImageLink?
  public var countdown_background_desktop: ImageLink?
  public var start_screen_logo: ImageLink?
  public var start_screen_background: ImageLink?
  public var login: LoginInfo?
  public var name: String?
  public var title: String?
  public var page_title: String?
  public var parent_id: String?
  public var main_page: MediaPropertyPage?
  // Title/description shown for this Property on the Discover page.
  public var main_page_title: String?
  public var main_page_description: String?
  // Set when this Property's main page can't be opened from Discover. Its card is covered
  // by `main_page_inaccessible_message` instead.
  public var main_page_inaccessible: Bool?
  public var main_page_inaccessible_message: String?
  // Shown on the fullscreen error when this Property's media can't be played.
  public var media_not_available_message: String?
  // Points to a theme in `styling.card_themes`.
  public var card_theme_id: String?
  // Defines the card themes this Property's pages and sections can reference.
  public var styling: PropertyStyling?
  // How this Property's search page filters, including the theme its filters draw with.
  public var search: PropertySearchSettings?
  // Fabric link to the promo video played behind the Discover page for this Property.
  public var main_page_background_video_tv: JSON?
  public var media_catalogs: [String]?
  public var permission_auth_state: PermissionStateMap?
  public var permission_sets: [String]?
  public var permissions: PermissionsDto?
  // Set on the client
  public var resolvedPermissions: ResolvedPermission?
  public var resolvedPropertyPermissions: ResolvedPermission?
  public var resolvedSearchPermissions: ResolvedPermission?
  public var permissionChildren: [any Permissionable] { [main_page].filterNotNil() }
  public var require_login: Bool?
  public var slug: String?
  public var sections: [String: MediaPropertySection]?
  public var purchase_settings: PurchaseSettings?
  public var subproperties: [String]?
  public var tenant: TenantDto?
  public var property_selection: [PropertySelection]?
  public var show_property_selection: Bool?
  // Links shown in the property page's header. When defined, they replace the subproperty
  // switcher.
  public var header_links: JSON?
  public var domain: JSON?

  public static func == (lhs: MediaProperty, rhs: MediaProperty) -> Bool {
    return lhs.id == rhs.id
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(id)
  }
}

/// Convenience methods
public extension MediaProperty {
  public var displayName: String {
    if let title = title, title != "" {
      return title
    } else {
      return name ?? ""
    }
  }

  public var startScreenImage: String { start_screen_logo?.url ?? "" }

  public var startScreenBackground: String { start_screen_background?.url ?? "" }

  public var backgroundImage: String { image_tv?.url ?? "" }

  public var purchaseImage: String { purchase_settings?.background_tv?.url ?? backgroundImage }

  /// Whether the server defined any header links, even ones the TV won't show.
  public var hasHeaderLinks: Bool { header_links?.array?.isEmpty == false }

  /// The header links this TV app can show to the current user.
  public var headerLinks: [HeaderLink] {
    header_links?.array?.compactMap {
      HeaderLink.create(from: $0, permissionStates: permission_auth_state ?? [:])
    } ?? []
  }

  public var accountType: AccountType {
    if let providerId = login?.settings?.provider_id?.nilIfEmpty() {
      return providerId
    } else if login?.settings?.use_auth0 == true,
      let domain = login?.settings?.auth0_domain?.nilIfEmpty()
    {
      return "auth0_\(domain)"
    } else if login?.settings?.use_openid == true,
      let endpoint = login?.settings?.openid_endpoint?.nilIfEmpty()
    {
      return "openid_\(endpoint)"
    } else {
      return "ory"
    }
  }

  /// Base URL the device-activation login page is served from. A Property that
  /// carries a `tv_login_custom_domain` signs in on its own domain; the rest
  /// fall back to the network-wide wallet URL.
  public var tvLoginBaseUrl: String? {
    guard let domain = domain?["tv_login_custom_domain"].string?.trim().nilIfEmpty() else {
      return nil
    }
    let url = domain.hasPrefix("http") ? domain : "https://" + domain
    return url.hasSuffix("/") ? String(url.dropLast()) : url
  }
}

public struct PurchaseSettings: Codable {
  public var background_tv: ImageLink?
}

public struct PropertySelection: Codable {
  public var property_id: String
  public var title: String?
  public var icon: ImageLink?
  public var tile: ImageLink?
}

public enum PermissionBehavior: String, Codable, Hashable {
  case hide = "hide"
  case disable = "disable"
  case showPurchase = "show_purchase"
  case showIfUnauthorized = "show_if_unauthorized"
  case showAlternativePage = "show_alternate_page"
  // Server didn't return a response we recognized (usually "")
  case undefined

  public init(from decoder: Decoder) throws {
    let value = try decoder.singleValueContainer().decode(String.self)
    self = PermissionBehavior(rawValue: value) ?? .undefined
  }
}
public struct PermissionsDto: Codable, Hashable {
  // Permission items required to access this object.
  public var permission_item_ids: [String]?

  // Content permissions, trickles down to children.
  public var behavior: PermissionBehavior?
  public var alternate_page_id: String?
  public var secondary_market_purchase_option: String?

  // Only applies to Pages
  public var page_permissions: [String]?
  public var page_permissions_behavior: PermissionBehavior?
  public var page_permissions_alternate_page_id: String?
  public var page_permissions_secondary_market_purchase_option: String?

  // Only applies to Properties
  public var property_permissions: [String]?
  public var property_permissions_behavior: PermissionBehavior?
  public var property_permissions_alternate_page_id: String?
  public var property_permissions_secondary_market_purchase_option: String?

  // Search results permission behavior
  public var search_permissions_behavior: PermissionBehavior?
  public var search_permissions_alternate_page_id: String?
  public var search_permissions_secondary_market_purchase_option: String?
}

public struct AssociatedMarketplaces: Codable {
  public var marketplace_id: String
  public var marketplace_slug: String
  public var tenant_slug: String
}

public final class MediaPropertyPage: Permissionable, Encodable, Equatable {
  public static func == (lhs: MediaPropertyPage, rhs: MediaPropertyPage) -> Bool {
    lhs.id == rhs.id
  }

  public var id: String = "main"
  public var layout: JSON?
  public var permissions: PermissionsDto?
  public var resolvedPermissions: ResolvedPermission?
  public var resolvedPagePermissions: ResolvedPermission?
  // Sections aren't directly connected to the object, so stop propagation here.
  public var permissionChildren: [any Permissionable] { [] }
  public var label: String?
  public var slug: String?
  public var sections: [String]?
  // Points to a theme in the Property's `styling.card_themes`.
  public var card_theme_id: String?
  /// Hex color drawn behind the whole page.
  public var background_color: String?

  /// Section IDs from layout — this is where the server stores the page's section references.
  public var sectionIds: [String] {
    layout?["sections"].arrayValue.compactMap { $0.string } ?? []
  }
}

public final class MediaPropertySection: Identifiable, Hashable, Permissionable, Encodable {
  public var id: String = UUID().uuidString
  public var content: [MediaPropertySectionItem]? = []
  public var description: String?
  public var authorized: Bool?
  public var display: DisplaySettings?
  public var label: String?
  public var permissions: PermissionsDto?
  public var type: String?
  public var hero_items: JSON?
  public var sections_resolved: [MediaPropertySection]?
  /// The section's filter tabs. See `filterTabs`.
  public var filters: SectionFilters?
  /// "authenticated" (signed-in only), "unauthenticated" (signed-out only), or empty for always.
  public var visibility: String?
  public var resolvedPermissions: ResolvedPermission?
  public var permissionChildren: [any Permissionable] {
    (content ?? []) + (sections_resolved ?? [])
  }

  public var displayLimit: Int {
    display?.display_limit ?? 0
  }

  public var displayTitle: String {
    display?.title ?? ""
  }

  public var hideTitle: Bool {
    display?.hide_title == true
  }

  public var displaySubtitle: String {
    display?.subtitle ?? ""
  }

  public var displayJustification: String {
    display?.justification ?? ""
  }

  public var displayTextJustification: String {
    display?.text_justification ?? ""
  }

  /// Same as web: a set display_limit replaces the default threshold, and only carousels and
  /// grids ever show View All.
  public var showViewAll: Bool {
    let count = content?.count ?? 0
    switch display?.display_format {
    case "carousel": return count > (displayLimit > 0 ? displayLimit : 5)
    case "grid": return count > (displayLimit > 0 ? displayLimit : 1000)
    default: return false
    }
  }

  public static func == (lhs: MediaPropertySection, rhs: MediaPropertySection) -> Bool {
    return lhs.id == rhs.id
      && lhs.displayTitle == rhs.displayTitle
      && lhs.displaySubtitle == rhs.displaySubtitle
      && lhs.content == rhs.content
      && lhs.hero_items == rhs.hero_items
      && lhs.sections_resolved == rhs.sections_resolved
      // Otherwise a section cached before it had tabs would keep showing without them.
      && lhs.filterTabs == rhs.filterTabs
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(id)
    hasher.combine(displayTitle)
  }
}

public final class MediaPropertySectionItem: Identifiable, Hashable, Permissionable, Encodable {
  public var id: String? = UUID().uuidString
  public var banner_image: ImageLink?
  public var banner_image_mobile: ImageLink?
  public var media_id: String? = UUID().uuidString
  public var media_type: String?
  public var type: String?
  public var media: MediaPropertySectionMediaItem?
  public var description: String?
  public var disabled: Bool? = false
  public var display: DisplaySettings?
  public var label: String?
  public var expand: Bool?
  public var use_media_settings: Bool? = false
  public var subproperty_id: String?
  public var subproperty_page_id: String?
  public var permissions: PermissionsDto?
  public var page_id: String?
  public var url: String?
  /// Defined for "search_page_link" items: the filter values the search page
  /// should open with already selected.
  public var primary_filter: String?
  public var secondary_filter: String?
  public var resolvedPermissions: ResolvedPermission?
  public var permissionChildren: [any Permissionable] { [media].filterNotNil() }

  public func getBannerUrl() -> String {
    return banner_image?.url ?? ""
  }

  public static func == (lhs: MediaPropertySectionItem, rhs: MediaPropertySectionItem) -> Bool {
    return lhs.id == rhs.id
      && lhs.media == rhs.media
      && lhs.display?.title == rhs.display?.title
      && lhs.display?.subtitle == rhs.display?.subtitle
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(id)
    hasher.combine(media?.title)
  }
}

public extension MediaPropertySectionItem {
  /// Same as Android's SectionItemEntity.isHidden: the item is hidden by its own permissions
  /// or by its media's.
  var isHidden: Bool {
    resolvedPermissions?.hide == true || media?.resolvedPermissions?.hide == true
  }

  /// True when the user can't play/open this item. Section items wrap a media
  /// object, and the actual gating lives on the media's permissions — the
  /// section item's own permissions describe whether to show the *card*, not
  /// whether the content behind it is playable.
  ///
  /// Mirrors the tvOS dimming rule (SectionItemView.opacity): permission
  /// exists, user is not authorized, and behavior isn't `showIfUnauthorized`
  /// (that one means "render normally so the user can tap into a purchase
  /// prompt").
  var isInaccessible: Bool {
    if disabled == true { return true }
    guard let perm = media?.resolvedPermissions else { return false }
    if perm.authorized { return false }
    return perm.behavior != .showIfUnauthorized
  }
}

public struct IconItem: Codable {
  public var icon: ImageLink?
}

public struct MediaItemAdditionView: Codable, Identifiable, Hashable {
  public var id: String? = UUID().uuidString
  public var image: ImageLink?
  public var image_tv: ImageLink?
  public var image_hash: String? = ""
  public var label: String? = ""
  public var media_link: JSON?
  public var media_link_info: JSON?

  public var effectiveImage: ImageLink? {
    image_tv ?? image
  }

  public static func == (lhs: MediaItemAdditionView, rhs: MediaItemAdditionView) -> Bool {
    return lhs.id == rhs.id
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(id)
  }
}

public final class MediaPropertySectionMediaItem: Identifiable, Hashable, Permissionable, Encodable {
  public var id: String = UUID().uuidString
  public var additional_views: [MediaItemAdditionView]?
  public var additional_views_label: String? = ""
  public var catalog_title: String? = ""
  public var description: String? = ""
  public var description_rich_text: String? = ""
  public var controls: String? = ""
  public var viewed_settings: JSON?
  public var tags: [JSON]?
  /// Attribute ID to its values. Section filter tabs filter by these.
  public var attributes: [String: [String]]?
  public var end_time: String? = ""
  public var offerings: [String]? = []
  public var start_time: String? = ""
  public var stream_start_time: String? = ""
  public var label: String? = ""
  public var live_video: Bool? = false
  public var gallery: [GalleryItem]? = nil
  public var headers: [String]? = nil
  public var media: [String]? = nil
  public var media_lists: [String]?
  public var media_catalog_id: String? = ""
  public var media_file: ImageLink?
  public var media_link: JSON?
  public var media_type: String? = ""
  public var poster_image: ImageLink?
  public var thumbnail_image_square: ImageLink?
  public var thumbnail_image_portrait: ImageLink?
  public var thumbnail_image_landscape: ImageLink?
  public var countdown_background_desktop: ImageLink?
  public var title: String? = ""
  public var subtitle: String? = ""
  public var type: String? = ""
  public var icons: [IconItem]? = nil
  public var `public`: Bool? = nil
  // Normalized at decode time from the server's [{permission_item_id: "..."}] format
  public var permissions: PermissionsDto?
  // Original server JSON for permissions, used by legacy Fabric.swift code
  public var legacy_permissions: JSON?
  public var resolvedPermissions: ResolvedPermission?
  public var permissionChildren: [any Permissionable] { [] }
}

public struct TenantDto: Codable {
  public var tenant_id: String
  public var tenant_iten: String?
}

public struct LoginInfo: Codable {
  public var settings: LoginSettings?
  public var styling: LoginStyling?
}

public struct LoginSettings: Codable {
  // Bakes in the provider and any qualifier, so it is compared without being
  // parsed. Still rolling out: absent means unknown, not ory, so the fields
  // below remain the fallback until every Property serves it.
  public var provider_id: String?

  public var use_auth0: Bool?
  public var disable_login: Bool?
  public var auth0_domain: String?
  public var use_openid: Bool?
  public var openid_endpoint: String?
}

public struct LoginStyling: Codable {
  public var background_image_tv: ImageLink?
  public var background_image_desktop: ImageLink?

  public var logo_tv: ImageLink?
  public var logo: ImageLink?
}
