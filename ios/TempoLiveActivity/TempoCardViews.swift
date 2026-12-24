import SwiftUI

/// CarPlay and Apple Watch: the average first, everything else second.
struct SmallCard: View {
  let view: TempoCarView
  let stale: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(alignment: .center) {
        Average(view: view, stale: stale, size: 38, short: true)
        Spacer(minLength: 6)
        Side(view: view, stale: stale, sign: 32)
      }
      Headline(view: view, stale: stale)
    }
    .padding(8)
  }
}

struct LockScreenCard: View {
  let view: TempoCarView
  let stale: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let name = view.sectionName {
        HStack {
          Text(name).lineLimit(1)
          Spacer(minLength: 8)
          if let remaining = view.remaining, !stale { Text(remaining).monospacedDigit() }
        }
        .font(.subheadline.weight(.semibold))
      }
      HStack(alignment: .center) {
        Average(view: view, stale: stale, size: 52)
        Spacer(minLength: 8)
        Side(view: view, stale: stale, sign: 46)
      }
      Headline(view: view, stale: stale)
    }
    .padding(16)
  }
}

/// The open Dynamic Island. It is always black, so the number turns red.
struct IslandMain: View {
  let view: TempoCarView
  let stale: Bool

  var body: some View {
    if let distance = view.distanceToStart(stale: stale) {
      VStack(alignment: .leading, spacing: 0) {
        Number(text: distance, size: 34, warns: false)
        Text(view.startLabel).font(.caption2).lineLimit(1).opacity(0.8)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("\(view.startLabel) \(distance)")
    } else {
      Average(view: view, stale: stale, size: 40, warns: view.averageWarns(stale: stale))
    }
  }
}

struct IslandCompact: View {
  let view: TempoCarView
  let stale: Bool

  var body: some View {
    if let distance = view.distanceToStart(stale: stale) {
      Number(text: distance, size: 14, warns: false)
        .accessibilityLabel("\(view.startLabel) \(distance)")
    } else {
      Number(text: view.average(stale: stale), size: 16, warns: view.warns(stale: stale))
        .accessibilityLabel("\(view.averageLabel) \(view.average(stale: stale)) km/h")
    }
  }
}

struct Average: View {
  let view: TempoCarView
  let stale: Bool
  let size: CGFloat
  var short = false
  var warns = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Number(text: view.average(stale: stale), size: size, warns: warns)
      Text(short ? view.shortAverageLabel : view.averageLabel)
        .font(.caption2)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .opacity(0.8)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(view.averageLabel) \(view.average(stale: stale)) km/h")
  }
}

struct Side: View {
  let view: TempoCarView
  let stale: Bool
  let sign: CGFloat

  var body: some View {
    HStack(spacing: 8) {
      // A finished section has a result, not a speed to watch.
      if !view.completed {
        VStack(alignment: .trailing, spacing: 0) {
          Number(text: view.current(stale: stale), size: sign * 0.55, warns: false)
          Text(view.currentLabel)
            .font(.caption2)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .opacity(0.8)
        }
        .accessibilityElement(children: .ignore)
        .fixedSize()
        .accessibilityLabel("\(view.currentLabel) \(view.current(stale: stale)) km/h")
      }
      if let limit = view.limitKmh {
        LimitSign(limit: limit, label: view.limitLabel, size: sign)
      }
    }
  }
}

struct Headline: View {
  let view: TempoCarView
  let stale: Bool

  var body: some View {
    HStack(spacing: 4) {
      if view.warns(stale: stale) { Image(systemName: "exclamationmark.triangle.fill") }
      Text(view.headline(stale: stale)).lineLimit(1).minimumScaleFactor(0.7)
    }
    .font(.caption.weight(.semibold))
  }
}

struct Number: View {
  let text: String
  let size: CGFloat
  let warns: Bool

  var body: some View {
    Text(text)
      .font(.system(size: size, weight: .bold, design: .rounded))
      .monospacedDigit()
      .lineLimit(1)
      .minimumScaleFactor(0.6)
      .foregroundStyle(warns ? Tone.overText : .white)
  }
}

struct LimitSign: View {
  let limit: Int
  let label: String
  let size: CGFloat

  var body: some View {
    Text("\(limit)")
      .font(.system(size: size * 0.38, weight: .bold))
      .minimumScaleFactor(0.6)
      .foregroundStyle(.black)
      .frame(width: size, height: size)
      .background(Circle().fill(.white))
      .overlay(Circle().strokeBorder(Tone.sign, lineWidth: size * 0.11))
      // Keeps the red ring visible on the red warning card.
      .padding(1.5)
      .background(Circle().fill(.white))
      .accessibilityLabel("\(label) \(limit) km/h")
  }
}

/// Brand colours from lib/core/theme/app_theme.dart.
enum Tone {
  static let sign = Color(red: 0xE1 / 255, green: 0x1D / 255, blue: 0x2E / 255)
  static let over = Color(red: 0xD7 / 255, green: 0x00 / 255, blue: 0x15 / 255)
  static let overText = Color(red: 0xFF / 255, green: 0x45 / 255, blue: 0x3A / 255)
}
