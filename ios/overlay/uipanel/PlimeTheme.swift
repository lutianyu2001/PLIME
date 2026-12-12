// SPDX-License-Identifier: GPL-3.0-only
// SPDX-FileCopyrightText: Copyright 2026 PLIME Contributors

// PLIME's theme, light and dark: the colors, sizes and places of 仿搜狗, lutianyu2001's skin for Yuanshu (Hamster).
// PLIME for Android has the same. ui.swift takes its colors from here.

import Fcitx
import SwiftUI
import SwiftUtil
import UIPanel

private func rgb(_ value: UInt32, _ alpha: Double = 1) -> Color {
  Color(
    .sRGB, red: Double(value >> 16 & 0xff) / 255, green: Double(value >> 8 & 0xff) / 255,
    blue: Double(value & 0xff) / 255, opacity: alpha)
}

enum PlimeTheme {
  struct Palette {
    /// behind the keys; in light mode only what opaque panels are drawn on, since the system's backdrop shows
    let background: Color
    let key: Color
    let pressedKey: Color
    let functionKey: Color
    let pressedFunctionKey: Color
    /// the lower edge of a key
    let edge: Color
    let pressedEdge: Color
    /// the first candidate, popups and what is selected; text on it is white
    let accent: Color
    /// the small symbols on the keys and the schema's name on the space bar
    let symbol: Color
    let toolbarIcon: Color
    let expandArrow: Color
    /// the column of symbols on the number pad
    let symbolColumn: Color
    let symbolColumnText: Color
    /// the symbols page: the column of categories, the chosen one, and the symbols
    let categories: Color
    let categoriesEdge: Color
    let category: Color
    let grid: Color
    let gridEdge: Color
    /// Enter when the text field asks for an action (前往, 搜索, 发送, 完成)
    let action = rgb(0x1a3a8a)
    let pressedAction: Color
    let pressedActionEdge: Color
  }

  static let actionEdge = rgb(0x0f2560)

  static let light = Palette(
    background: rgb(0xd1d3d8), key: rgb(0xffffff), pressedKey: rgb(0xabb0ba),
    functionKey: rgb(0x61649f, 0.5), pressedFunctionKey: rgb(0xffffff, 0.9),
    edge: rgb(0x88898d), pressedEdge: rgb(0x89898b),
    accent: rgb(0x61649f), symbol: rgb(0x838383), toolbarIcon: rgb(0x61649f),
    expandArrow: rgb(0x61649f), symbolColumn: rgb(0x979faf, 0.5),
    symbolColumnText: rgb(0x000000),
    categories: rgb(0x979faf, 0.5), categoriesEdge: rgb(0x88898d), category: rgb(0xffffff),
    grid: rgb(0xffffff), gridEdge: rgb(0x88898d, 0.25),
    pressedAction: rgb(0x4070c0), pressedActionEdge: rgb(0x6080c0))
  static let dark = Palette(
    background: rgb(0x1a1a2e), key: rgb(0x3a3a5c, 0.5), pressedKey: rgb(0x5a5a7e, 0.376),
    functionKey: rgb(0x2a2a48, 0.314), pressedFunctionKey: rgb(0x5a5a7e, 0.627),
    edge: rgb(0x15152a), pressedEdge: rgb(0x15152a),
    accent: rgb(0x4b4f96), symbol: rgb(0xb6b7b9), toolbarIcon: rgb(0xffffff),
    expandArrow: rgb(0xe5e5e5), symbolColumn: rgb(0x2a2a48, 0.314),
    symbolColumnText: rgb(0xe4eaf0),
    categories: rgb(0x2a2a48, 0.314), categoriesEdge: rgb(0x15152a), category: rgb(0x3a3a5c, 0.5),
    grid: rgb(0x3a3a5c, 0.5), gridEdge: rgb(0x15152a),
    pressedAction: rgb(0x2a5aaa), pressedActionEdge: rgb(0x0f2560))

  static func of(_ colorScheme: ColorScheme) -> Palette { colorScheme == .dark ? dark : light }
}

/// 仿搜狗's sizes are for phones, in points whatever the phone. Where a row is taller than its 53.75 (an iPad), what is
/// on the keys grows with it.
func plimeScale(_ rowHeight: CGFloat) -> CGFloat { max(1, rowHeight / 53.75) }

/// Enter's labels, which follow the language being typed
enum PlimeEnterLabels {
  typealias Labels = (chinese: String, latin: String)
  static let confirm: Labels = ("确认", "Enter")
  static let go: Labels = ("前往", "Go")
  static let search: Labels = ("搜索", "Search")
  static let send: Labels = ("发送", "Send")
  static let done: Labels = ("完成", "Done")
}

/// Where the small symbol of a letter key stands, as a share of the key's width
func plimeSymbolX(_ key: String, latin: Bool) -> CGFloat {
  switch key.lowercased() {
  case "v", "b": return latin ? 0.4 : 0.35
  case "z", "x", "c", "n", "m": return 0.35
  case "a": return latin ? 0.35 : 0.25
  default: return 0.25
  }
}

/// A key or a panel with its lower edge, which shows under it and not through it
struct PlimeKeyShape: View {
  let fill: Color
  let edge: Color
  var radius = keyCornerRadius

  var body: some View {
    RoundedRectangle(cornerRadius: radius, style: .circular).fill(fill)
      .overlay(alignment: .bottom) {
        ShadowShape(r: radius).fill(edge).frame(height: radius + 1).offset(y: 1)
      }
      .padding(.bottom, 0.5)
  }
}

private let isChinese = getLocale().hasPrefix("zh")

/// The names on the page of switches, in the system's language: Chinese or English
func plimeText(_ zh: String, _ en: String) -> String { isChinese ? zh : en }

/// fcitx5-rime's menu of schemas, the status area's first entry for Rime
private func rimeMenu(_ actions: [StatusAreaAction]) -> StatusAreaAction? {
  actions.first { $0.icon == "fcitx_rime_im" }
}

/// Whether Rime's Latin mode is on, for which its menu shows A
func plimeIsLatin(_ actions: [StatusAreaAction]) -> Bool { rimeMenu(actions)?.desc == "A" }

/// Ends what is being composed as 元书 does before a symbol: the highlighted candidate goes into the text, and pinyin it
/// does not cover is dropped
@MainActor
func plimeFinishComposition() {
  if vm.hasPreedit {
    // With pinyin left after the caret, selecting would leave the candidate uncommitted, waiting for the rest.
    let rest = vm.preedit.utf8.dropFirst(vm.caret).filter { $0 != UInt8(ascii: " ") }
    for _ in rest {
      client.keyPressed("", "Delete")
    }
    selectCandidate(vm.inputContext, Int32(max(0, vm.highlighted)))
  }
  client.resetInput()
}

/// Puts a symbol into the text as it is, after the candidate of what was being composed
@MainActor
func plimeCommit(_ text: String) {
  let composing = vm.hasPreedit
  plimeFinishComposition()
  guard composing else {
    client.commitString(text)
    return
  }
  // Any question to fcitx waits until it is done with the candidate, whose text is then next on the main queue.
  _ = isClipboardReturnAfterPasteEnabled()
  DispatchQueue.main.async { client.commitString(text) }
}

/// What the space bar shows: the name of the schema in use. Rime's menu has it only outside Latin mode; in Latin mode
/// it is the last one shown, or the first schema of the menu. nil without Rime's menu
func plimeSchemaName(_ actions: [StatusAreaAction], last: String?) -> String? {
  guard let menu = rimeMenu(actions) else { return nil }
  if !plimeIsLatin(actions) { return menu.desc }
  return last ?? menu.children.filter { !$0.separator }.dropFirst().first?.desc
}

/// The entry that turns Rime's Latin mode on and off, the first of its menu. The 中/英 key uses it, since fcitx5-ios has
/// no English input method to switch to.
func plimeLatinMode(_ actions: [StatusAreaAction]) -> Int32? {
  rimeMenu(actions)?.children.first { !$0.separator }?.id
}

/// 中 and 英 on the key that switches between them: the one in use large at the top left, the other small at the bottom
/// right. They change places when it switches.
struct PlimeLanguageLabel: View {
  @Environment(\.colorScheme) var colorScheme
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  let latin: Bool
  /// the key's size
  let width: CGFloat
  let height: CGFloat

  var body: some View {
    ZStack {
      label("中", active: !latin)
      label("英", active: latin)
    }
    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: latin)
  }

  private func label(_ text: String, active: Bool) -> some View {
    Text(text)
      .font(.system(size: 18 * plimeScale(height)))
      .foregroundColor(
        active
          ? getNormalForeground(colorScheme)
          : colorScheme == .dark ? PlimeTheme.dark.symbol : Color.black.opacity(0.6)
      )
      .scaleEffect(active ? 1 : 10.0 / 18)
      .position(x: width * (active ? 0.38 : 0.7), y: height * (active ? 0.38 : 0.7))
  }
}

/// Rime's switches named as PLIME Web names them, with their state ("简 → 繁" is the state 简). `name` is the action's
/// name in fcitx5-rime, fcitx-rime-<schema>-<option>; nil for anything else.
func plimeSwitch(_ name: String, _ desc: String) -> (title: String, state: String)? {
  let titles = [
    "ascii_punct": plimeText("中英文标点", "Punctuation"),
    "traditionalization": plimeText("简繁切换", "Characters"),
    "emoji": plimeText("emoji 候选", "Emoji"),
    "full_shape": plimeText("全半角", "Width"),
  ]
  guard name.hasPrefix("fcitx-rime-"), let arrow = desc.range(of: " → "),
    let title = titles.first(where: { name.hasSuffix("-" + $0.key) })?.value
  else { return nil }
  return (title, String(desc[..<arrow.lowerBound]))
}

/// A function key with a label
struct PlimeTextKeyView: View {
  @Environment(\.colorScheme) var colorScheme
  let x: CGFloat
  let y: CGFloat
  let width: CGFloat
  let height: CGFloat
  let label: String
  var fontSize: CGFloat = 15
  var centerY: CGFloat = 0.5
  var margin: CGFloat = columnGap
  let action: () -> Void

  var body: some View {
    Text(label).font(.system(size: fontSize * plimeScale(height)))
      .position(x: width / 2, y: height * centerY)
      .keyProperties(
        x: x, y: y, width: width, height: height, hMargin: margin, vMargin: margin,
        background: getFunctionBackground(colorScheme),
        pressedBackground: getPressedFunctionBackground(colorScheme),
        foreground: getNormalForeground(colorScheme),
        shadow: getShadow(colorScheme),
        action: GestureAction(onTap: action))
  }
}

/// A function key with an icon
struct PlimeIconKeyView: View {
  @Environment(\.colorScheme) var colorScheme
  let x: CGFloat
  let y: CGFloat
  let width: CGFloat
  let height: CGFloat
  let icon: String
  let fontSize: CGFloat
  var margin: CGFloat = columnGap
  var disable = false
  let action: () -> Void

  var body: some View {
    Image(systemName: icon).font(.system(size: fontSize * plimeScale(height)))
      .position(x: width / 2, y: height * 0.53)
      .keyProperties(
        x: x, y: y, width: width, height: height, hMargin: margin, vMargin: margin,
        background: getFunctionBackground(colorScheme),
        pressedBackground: getPressedFunctionBackground(colorScheme),
        foreground: disable ? disabledForeground : getNormalForeground(colorScheme),
        shadow: getShadow(colorScheme),
        action: GestureAction(onTap: action), disable: disable)
  }
}
