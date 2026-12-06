// MOTION — shared between the Runner app and the OrderActivity widget extension.
// Copyright (c) 2026 The Debuggers LTD. MIT licence.

import Foundation

#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.1, *)
struct OrderActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    /// preparing | onTheWay | arriving | delivered
    var phase: String
    var startDate: Date
    var endDate: Date
  }

  var dish: String
  var restaurant: String
}
#endif
