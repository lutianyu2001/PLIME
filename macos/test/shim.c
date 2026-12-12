// shim.c: gives PinyinLM's timing driver (driver.c) the librime inside a Fcitx5 for macOS Rime plugin.
// The plugin (lib/fcitx5/librime.so) is a bundle that carries librime and its merged plugins and exports
// rime_get_api, so the driver times the very code the package installs. PLIME_LIBRIME names the plugin.
#include <dlfcn.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include "rime_api.h"

// The plugin's librime reads these from Fcitx5's candidate panel; the driver has none. Rime's defaults.
bool f5m_is_linear_layout = true;
bool f5m_is_vertical_rl = false;
bool f5m_is_vertical_lr = false;

RimeApi* rime_get_api(void) {
  static RimeApi* (*get)(void);
  if (!get) {
    const char* path = getenv("PLIME_LIBRIME");
    void* h = path ? dlopen(path, RTLD_NOW | RTLD_GLOBAL) : NULL;
    if (!h) { fprintf(stderr, "shim: cannot load PLIME_LIBRIME=%s: %s\n", path ? path : "", dlerror()); exit(1); }
    get = (RimeApi* (*)(void))dlsym(h, "rime_get_api");
    if (!get) { fprintf(stderr, "shim: no rime_get_api in %s\n", path); exit(1); }
  }
  return get();
}
