import Foundation
import SwiftyJSON

/// Whether a hero action or header link should show to the current user, from its `visibility`
/// and `permissions` (permission item ids), like the web wallet's `ActionVisible`. A missing
/// `visibility` shows it; an unknown one hides it, like the web wallet.
public func isActionVisible(_ json: JSON, permissionStates: PermissionStateMap) -> Bool {
  let loggedIn = !AccountStore.shared.isLoggedOut
  let authorized =
    json["permissions"].arrayValue.contains { permissionStates[$0.stringValue]?.authorized == true }
  switch json["visibility"].stringValue {
  case "", "always": return true
  case "authorized": return authorized
  case "authenticated": return loggedIn
  case "unauthorized": return loggedIn && !authorized
  case "unauthenticated": return !loggedIn
  case "unauthenticated_or_unauthorized": return !loggedIn || !authorized
  default: return false
  }
}
