// enable_im: enables Fcitx5's input source and its Simplified Chinese mode for the user running it (run it in that
// user's login session). The package installs it as bin/PLIME: from macOS 15, enabling a third-party input source
// asks the user, in a dialog that names the program asking ("Allow “PLIME” to enable “小企鹅”?"), once for the source
// and once for the mode. A source already enabled is left alone, so installing again asks nothing.
import Carbon

let bundle = "org.fcitx.inputmethod.Fcitx5"
// Fcitx5 has a parent source, whose id is the bundle id, and three modes under it (.fcitx5, .zhHans, .zhHant); the
// input menu offers Fcitx5 once the parent and one mode are enabled.
for id in [bundle, bundle + ".zhHans"] {
  let query = [kTISPropertyBundleID as String: bundle, kTISPropertyInputSourceID as String: id] as CFDictionary
  guard let sources = TISCreateInputSourceList(query, true)?.takeRetainedValue() as? [TISInputSource] else { continue }
  for source in sources {
    let enabled = Unmanaged<CFBoolean>.fromOpaque(TISGetInputSourceProperty(source, kTISPropertyInputSourceIsEnabled))
      .takeUnretainedValue()
    if !CFBooleanGetValue(enabled) { TISEnableInputSource(source) }
  }
}
