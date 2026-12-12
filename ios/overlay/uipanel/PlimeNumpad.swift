// SPDX-License-Identifier: GPL-3.0-only
// SPDX-FileCopyrightText: Copyright 2026 PLIME Contributors

// The number pad of 仿搜狗: a column of symbols that scrolls, the digits, and the function keys around them.

import SwiftUI

private let rows = [
  ["", "1", "2", "3", "="],
  ["", "4", "5", "6", "."],
  ["", "7", "8", "9", "backspace"],
  ["back", "symbol", "0", "space", "enter"],
]

struct PlimeNumpadView: View {
  @Environment(\.totalHeight) var totalHeight
  @ObservedObject private var viewModel = vm
  let width: CGFloat

  var body: some View {
    let keyboardHeight = getKeyboardHeight(totalHeight)
    let pad = CGSize(width: width - 8, height: keyboardHeight - 6)
    let keyHeight = pad.height / 4
    let side = pad.width * 29 / 183
    let middle = pad.width * 125 / 549
    let widths = [side, middle, middle, middle, side]
    let xs = widths.partialSums()

    VStack(spacing: 0) {
      ToolbarView(width: width)
      ZStack {
        PlimeSymbolColumnView(width: side, height: keyHeight * 3)
          .position(x: 4 + side / 2, y: 3 + keyHeight * 1.5)
        ForEach(Array(rows.joined().enumerated()), id: \.offset) { index, key in
          keyView(
            key,
            CGRect(
              x: 4 + xs[index % 5], y: 3 + CGFloat(index / 5) * keyHeight, width: widths[index % 5],
              height: keyHeight))
        }
        if viewModel.bubbleLabel != nil || !viewModel.bubbleItems.isEmpty {
          BubbleView(
            x: viewModel.bubbleX, y: viewModel.bubbleY, width: viewModel.bubbleWidth,
            height: viewModel.bubbleHeight, keyboardWidth: width,
            background: viewModel.bubbleBackground, shadow: viewModel.bubbleShadow,
            label: viewModel.bubbleLabel, items: viewModel.bubbleItems,
            index: viewModel.bubbleIndex, highlight: viewModel.bubbleHighlight,
            fontSize: viewModel.bubbleFontSize)
        }
      }.frame(width: width, height: keyboardHeight)
    }
  }

  @ViewBuilder
  private func keyView(_ key: String, _ frame: CGRect) -> some View {
    switch key {
    case "":
      EmptyView()  // the column of symbols
    case "backspace":
      BackspaceView(
        x: frame.minX, y: frame.minY, width: frame.width, height: frame.height, fontSize: 17,
        centerY: 0.53)
    case "back":
      textKey("返回", frame) { vm.popDisplayMode() }
    case "symbol":
      textKey("#+=", frame) { vm.setDisplayMode(.symbol) }
    case "space":
      textKey("空格", frame) {
        plimeCommit(" ")
      }
    case "enter":
      textKey("换行", frame) { client.keyPressed("\r", "Enter") }
    case "=", ".":
      textKey(key, frame, fontSize: key == "=" ? 18 : 20) {
        plimeCommit(key)
      }
    default:
      KeyView(
        x: frame.minX, y: frame.minY, width: frame.width, height: frame.height, label: key,
        key: key, code: "Numpad\(key)", forward: true, subLabel: nil, swipeUp: nil, longPress: nil,
        fontSize: 20, margin: 4)
    }
  }

  private func textKey(
    _ label: String, _ frame: CGRect, fontSize: CGFloat = 15, action: @escaping () -> Void
  ) -> some View {
    PlimeTextKeyView(
      x: frame.minX, y: frame.minY, width: frame.width, height: frame.height, label: label,
      fontSize: fontSize, action: action)
  }
}

private struct PlimeSymbolColumnView: View {
  @Environment(\.colorScheme) var colorScheme
  let width: CGFloat
  let height: CGFloat

  private let symbols = ["%", "-", "+", "×", "/", ",", "#", "?", ":", "_", "*"]

  var body: some View {
    let theme = PlimeTheme.of(colorScheme)
    ScrollView(.vertical) {
      VStack(spacing: 0) {
        ForEach(symbols, id: \.self) { symbol in
          Button {
            plimeCommit(symbol)
          } label: {
            Text(symbol).font(.system(size: 18))
              .foregroundColor(theme.symbolColumnText)
              .frame(width: width, height: height / 4)
              .contentShape(Rectangle())
          }
        }
      }
    }
    .scrollIndicators(.hidden)
    .frame(width: width, height: height)
    .mask(RoundedRectangle(cornerRadius: keyCornerRadius, style: .circular).padding(2))
    .background(PlimeKeyShape(fill: theme.symbolColumn, edge: theme.edge).padding(2))
  }
}
