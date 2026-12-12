# Themes

- `weasel/plime_weasel.yaml`: Windows 11 style for Weasel, taken from Weasel's wiki
  (<https://github.com/rime/weasel/wiki/示例#windows-11-风格>). It goes into Weasel's shared data directory beside
  rime-ice's `weasel.yaml`, which takes it with `__patch` before the user's `weasel.custom.yaml`.
- `fcitx5-linux/win11-light`, `fcitx5-linux/win11-dark`: themes for fcitx5's classic UI on Linux, from
  [fcitx5-win11-themes](https://github.com/lutianyu2001/fcitx5-win11-themes) at commit b31a7be (Apache-2.0). They go
  into `~/.local/share/fcitx5/themes/`.
- `fcitx5-macos/win11.conf`: the Windows 11 theme of Fcitx5 for macOS's panel, from
  [fcitx5-theme-collection](https://github.com/fcitx-contrib/fcitx5-theme-collection/blob/master/theme/win11.conf)
  (CC BY 4.0, by the fcitx-contrib contributors).
- Android: the PLIME theme, the app's own, in a light and a dark version (PlimeLight, PlimeDark) that follow the
  system. Its colors come from 仿搜狗, a skin lutianyu2001 made for 元书 (Hamster). They are part of the app's sources
  (`android/overlay/`); `android/README.md` says how they are built.
- iOS: the same skin's colors, in the keyboard's sources (`ios/overlay/`), light or dark as the system is;
  `ios/README.md` says how they are built.
