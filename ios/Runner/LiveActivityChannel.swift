// MOTION — platform channel that starts, updates and ends the order
// Live Activity shown in the Dynamic Island.
// Copyright (c) 2026 The Debuggers LTD. MIT licence.

import ActivityKit
import Flutter
import Foundation

final class LiveActivityChannel: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "motion/live_activity", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(LiveActivityChannel(), channel: channel)
  }

  /// Stored as Any so the class itself has no availability requirement.
  private var activity: Any?
  private var startDate = Date()
  private var endDate = Date()

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.2, *) else {
      if call.method == "isSupported" { result(false) } else { result(nil) }
      return
    }
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "isSupported":
      result(ActivityAuthorizationInfo().areActivitiesEnabled)
    case "start":
      start(args, result: result)
    case "update":
      update(phase: args["phase"] as? String ?? "onTheWay", result: result)
    case "end":
      end(result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 16.2, *)
  private func start(_ args: [String: Any], result: @escaping FlutterResult) {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else {
      result(false)
      return
    }
    // Only ever one order activity at a time.
    for existing in Activity<OrderActivityAttributes>.activities {
      Task { await existing.end(nil, dismissalPolicy: .immediate) }
    }
    startDate = Date(timeIntervalSince1970: (args["startEpochMs"] as? Double ?? 0) / 1000)
    endDate = Date(timeIntervalSince1970: (args["endEpochMs"] as? Double ?? 0) / 1000)
    let attributes = OrderActivityAttributes(
      dish: args["dish"] as? String ?? "Your order",
      restaurant: "Umami Street"
    )
    let state = OrderActivityAttributes.ContentState(
      phase: args["phase"] as? String ?? "preparing",
      startDate: startDate,
      endDate: endDate
    )
    do {
      activity = try Activity.request(
        attributes: attributes,
        content: ActivityContent(state: state, staleDate: endDate.addingTimeInterval(120)),
        pushType: nil
      )
      result(true)
    } catch {
      result(FlutterError(code: "start_failed", message: error.localizedDescription, details: nil))
    }
  }

  @available(iOS 16.2, *)
  private func update(phase: String, result: @escaping FlutterResult) {
    guard let activity = activity as? Activity<OrderActivityAttributes> else {
      result(nil)
      return
    }
    let state = OrderActivityAttributes.ContentState(phase: phase, startDate: startDate, endDate: endDate)
    Task {
      await activity.update(ActivityContent(state: state, staleDate: nil))
      result(nil)
    }
  }

  @available(iOS 16.2, *)
  private func end(result: @escaping FlutterResult) {
    guard let activity = activity as? Activity<OrderActivityAttributes> else {
      result(nil)
      return
    }
    self.activity = nil
    Task {
      await activity.end(nil, dismissalPolicy: .immediate)
      result(nil)
    }
  }
}
