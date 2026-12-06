// MOTION — Live Activity UI for the Umami Street order.
// Lock Screen banner plus compact, minimal and expanded Dynamic Island
// presentations. Timers are rendered natively by the system, so they keep
// counting while the app is suspended.
// Copyright (c) 2026 The Debuggers LTD. MIT licence.

import ActivityKit
import SwiftUI
import WidgetKit

private let orange = Color(red: 1.0, green: 0.54, blue: 0.24)
private let green = Color(red: 0.44, green: 0.82, blue: 0.55)

@main
struct OrderActivityBundle: WidgetBundle {
  var body: some Widget {
    OrderActivityWidget()
  }
}

private func label(_ phase: String) -> String {
  switch phase {
  case "preparing": return "Order in"
  case "onTheWay": return "In the wok"
  case "arriving": return "Packing"
  default: return "Ready to collect"
  }
}

private struct BowlIcon: View {
  var size: CGFloat
  var body: some View {
    ZStack {
      Circle().fill(Color(red: 0.16, green: 0.13, blue: 0.12))
      Circle().fill(
        RadialGradient(colors: [Color(red: 0.9, green: 0.6, blue: 0.3), Color(red: 0.55, green: 0.27, blue: 0.1)],
                       center: .center, startRadius: 0, endRadius: size * 0.45)
      ).padding(size * 0.1)
      Circle().fill(Color(red: 1.0, green: 0.7, blue: 0.2)).frame(width: size * 0.2).offset(x: size * 0.14, y: size * 0.08)
    }
    .frame(width: size, height: size)
  }
}

private struct Countdown: View {
  let state: OrderActivityAttributes.ContentState
  var font: Font
  var body: some View {
    if state.phase == "delivered" {
      Text("Ready").font(font).foregroundStyle(green)
    } else {
      Text(timerInterval: state.startDate...state.endDate, countsDown: true)
        .font(font)
        .monospacedDigit()
        .foregroundStyle(orange)
        .multilineTextAlignment(.trailing)
    }
  }
}

private struct Progress: View {
  let state: OrderActivityAttributes.ContentState
  var body: some View {
    if state.phase == "delivered" {
      ProgressView(value: 1).tint(green)
    } else {
      ProgressView(timerInterval: state.startDate...state.endDate, countsDown: false) {
        EmptyView()
      } currentValueLabel: {
        EmptyView()
      }
      .tint(orange)
    }
  }
}

struct OrderActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: OrderActivityAttributes.self) { context in
      // Lock Screen / banner.
      HStack(spacing: 14) {
        BowlIcon(size: 46)
        VStack(alignment: .leading, spacing: 6) {
          HStack {
            VStack(alignment: .leading, spacing: 1) {
              Text(context.attributes.restaurant).font(.caption).foregroundStyle(.secondary)
              Text(label(context.state.phase)).font(.headline)
            }
            Spacer()
            Countdown(state: context.state, font: .system(.title2, design: .monospaced).weight(.bold))
              .frame(maxWidth: 90)
          }
          Progress(state: context.state)
        }
      }
      .padding(16)
      .activityBackgroundTint(Color.black.opacity(0.85))
      .activitySystemActionForegroundColor(orange)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          BowlIcon(size: 44).padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Countdown(state: context.state, font: .system(.title, design: .monospaced).weight(.bold))
            .frame(maxWidth: 96)
            .padding(.trailing, 4)
        }
        DynamicIslandExpandedRegion(.center) {
          VStack(alignment: .leading, spacing: 1) {
            Text(context.attributes.restaurant).font(.caption2).foregroundStyle(.secondary)
            Text(label(context.state.phase)).font(.headline)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 6) {
            Progress(state: context.state)
            Text(context.attributes.dish + " · Counter 3, code A27")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
          .padding(.horizontal, 4)
        }
      } compactLeading: {
        BowlIcon(size: 22)
      } compactTrailing: {
        Countdown(state: context.state, font: .system(.footnote, design: .monospaced).weight(.bold))
          .frame(maxWidth: 46)
      } minimal: {
        BowlIcon(size: 22)
      }
      .keylineTint(orange)
    }
  }
}
