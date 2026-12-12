// register_im: registers /Library/Input Methods/Fcitx5.app as an input source, so macOS lists it at once.
import Carbon

TISRegisterInputSource(URL(fileURLWithPath: "/Library/Input Methods/Fcitx5.app") as CFURL)
