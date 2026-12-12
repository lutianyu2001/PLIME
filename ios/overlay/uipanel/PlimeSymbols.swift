// SPDX-License-Identifier: GPL-3.0-only
// SPDX-FileCopyrightText: Copyright 2026 PLIME Contributors

// The symbols page of 仿搜狗: its categories at the left, their symbols in five columns, and a row of keys below. The
// symbols are in share/symbol/plime.tsv, a line for each: category, symbol, and "full" for a full-width one.

import SwiftUI
import SwiftUtil

private struct Symbol {
  let text: String
  let fullWidth: Bool
}

private struct Category {
  let name: String
  var symbols: [Symbol]
}

private let categories: [Category] = {
  let url = appBundleUrl.appendingPathComponent("share/symbol/plime.tsv")
  guard let content = try? String(contentsOf: url, encoding: .utf8) else {
    FCITX_ERROR("Failed to load \(url.path)")
    return []
  }
  var result = [Category]()
  for line in content.split(separator: "\n").dropFirst() {
    let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    guard fields.count == 3 else { continue }
    if result.last?.name != fields[0] {
      result.append(Category(name: fields[0], symbols: []))
    }
    result[result.count - 1].symbols.append(
      Symbol(text: fields[1], fullWidth: fields[2] == "full"))
  }
  return result
}()

/// The symbols used last, which the first category, 常用, shows before its own
private enum RecentSymbols {
  private static let key = "PlimeRecentSymbols"

  static func load() -> [String] { UserDefaults.standard.stringArray(forKey: key) ?? [] }

  static func add(_ symbol: String) {
    let others = load().filter { $0 != symbol }
    UserDefaults.standard.set(Array(([symbol] + others).prefix(20)), forKey: key)
  }
}

struct PlimeSymbolsView: View {
  @Environment(\.colorScheme) var colorScheme
  @Environment(\.totalHeight) var totalHeight
  @ObservedObject private var viewModel = vm
  let width: CGFloat

  @State private var selected = 0
  @State private var recent = [String]()
  @State private var visibleRows = Set<Int>()

  private var symbols: [Symbol] {
    guard selected < categories.count else { return [] }
    let own = categories[selected].symbols
    if selected > 0 { return own }
    let known = Dictionary(
      categories.flatMap { $0.symbols }.map { ($0.text, $0) }, uniquingKeysWith: { a, _ in a })
    return recent.map { known[$0] ?? Symbol(text: $0, fullWidth: false) }
      + own.filter { !recent.contains($0.text) }
  }

  var body: some View {
    let page = CGSize(width: width - 8, height: getSymbolsHeight(totalHeight) - 6)
    let upper = page.height * 227 / 281
    ScrollViewReader { proxy in
      VStack(spacing: 0) {
        HStack(spacing: 0) {
          categoryColumn(CGSize(width: page.width * 56 / 375, height: upper))
          grid(proxy, CGSize(width: page.width * 319 / 375, height: upper))
        }
        keyRow(proxy, CGSize(width: page.width, height: page.height - upper))
      }
    }
    .padding(.horizontal, 4).padding(.vertical, 3)
    .onAppear { recent = RecentSymbols.load() }
  }

  private func categoryColumn(_ size: CGSize) -> some View {
    let theme = PlimeTheme.of(colorScheme)
    return ScrollView(.vertical) {
      VStack(spacing: 0) {
        ForEach(categories.indices, id: \.self) { i in
          Text(categories[i].name).font(.system(size: 13))
            .foregroundColor(getNormalForeground(colorScheme))
            .frame(width: size.width, height: 40)
            .background {
              if i == selected {
                RoundedRectangle(cornerRadius: keyCornerRadius, style: .circular)
                  .fill(theme.category).padding(2)
              }
            }
            .contentShape(Rectangle())
            .onTapGesture { selected = i }
        }
      }
    }
    .scrollIndicators(.hidden)
    .frame(width: size.width, height: size.height)
    .mask(RoundedRectangle(cornerRadius: keyCornerRadius, style: .circular).padding(2))
    .background(PlimeKeyShape(fill: theme.categories, edge: theme.categoriesEdge).padding(2))
  }

  private func grid(_ proxy: ScrollViewProxy, _ size: CGSize) -> some View {
    let theme = PlimeTheme.of(colorScheme)
    let symbols = symbols
    // Emoticons are too wide for five columns.
    let columns = symbols.contains { $0.text.count > 8 } ? 3 : 5
    let cellWidth = (size.width - 8) / CGFloat(columns)
    let rows = (symbols.count + columns - 1) / columns
    return ScrollView(.vertical) {
      LazyVStack(spacing: 0) {
        ForEach(0..<rows, id: \.self) { row in
          HStack(spacing: 0) {
            ForEach(row * columns..<min((row + 1) * columns, symbols.count), id: \.self) { i in
              PlimeSymbolCell(symbol: symbols[i].text, fullWidth: symbols[i].fullWidth) {
                use(symbols[i].text)
              }.frame(width: cellWidth, height: 48)
            }
            Spacer(minLength: 0)
          }
          .overlay(alignment: .bottom) {
            Color(uiColor: .systemGray3).frame(height: 1 / UIScreen.main.scale)
          }
          .id("\(selected)-\(row)")
          .onAppear { visibleRows.insert(row) }
          .onDisappear { visibleRows.remove(row) }
        }
      }
    }
    .id(selected)  // each category starts at its top
    .scrollIndicators(.hidden)
    .padding(4)
    .frame(width: size.width, height: size.height)
    .background(PlimeKeyShape(fill: theme.grid, edge: theme.gridEdge).padding(2))
    .onChange(of: selected) { _ in visibleRows = [] }
  }

  private func use(_ symbol: String) {
    plimeCommit(symbol)
    RecentSymbols.add(symbol)
    if !viewModel.symbolLocked {
      vm.popDisplayMode()
    }
  }

  private func scroll(_ proxy: ScrollViewProxy, _ rows: Int) {
    guard let first = visibleRows.min() else { return }
    withAnimation { proxy.scrollTo("\(selected)-\(max(0, first + rows))", anchor: .top) }
  }

  private func keyRow(_ proxy: ScrollViewProxy, _ size: CGSize) -> some View {
    let middle = size.width * 87 / 375
    let last = size.width * 60 / 375
    let first = size.width - middle * 3 - last
    return ZStack {
      PlimeTextKeyView(x: 0, y: 0, width: first, height: size.height, label: "返回") {
        vm.popDisplayMode()
      }
      PlimeIconKeyView(
        x: first, y: 0, width: middle, height: size.height, icon: "chevron.up", fontSize: 15
      ) { scroll(proxy, -4) }
      PlimeIconKeyView(
        x: first + middle, y: 0, width: middle, height: size.height, icon: "chevron.down",
        fontSize: 15
      ) { scroll(proxy, 4) }
      PlimeIconKeyView(
        x: first + middle * 2, y: 0, width: middle, height: size.height,
        icon: viewModel.symbolLocked ? "lock" : "lock.open", fontSize: 15
      ) { viewModel.symbolLocked.toggle() }
      BackspaceView(
        x: first + middle * 3, y: 0, width: last, height: size.height, fontSize: 17, centerY: 0.53)
    }.frame(width: size.width, height: size.height)
  }
}

private struct PlimeSymbolCell: View {
  @Environment(\.colorScheme) var colorScheme
  let symbol: String
  let fullWidth: Bool
  let action: () -> Void
  @State private var isPressed = false

  var body: some View {
    Text(symbol).font(.system(size: 16))
      .lineLimit(1).minimumScaleFactor(0.5)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .overlay {
        if fullWidth {
          Text("全").font(.system(size: 12)).offset(x: 12, y: -12.7).accessibilityHidden(true)
        }
      }
      .foregroundColor(getNormalForeground(colorScheme))
      .background(isPressed ? getFunctionBackground(colorScheme) : .clear)
      .contentShape(Rectangle())
      .onTapGesture { action() }
      .onLongPressGesture(
        minimumDuration: .infinity, pressing: { isPressed = $0 }, perform: {})
  }
}
