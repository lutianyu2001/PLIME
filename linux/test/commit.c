// usage: commit USER_DIR SCHEMA   stdin: one key sequence a line, in librime's notation ("meizuodao{Control+Return}")
// Types each sequence into a fresh composition and prints "keys<TAB>committed text" (empty when nothing was
// committed). Build it against the distribution's librime with PinyinLM's rime_api.h, as driver.c is.
#include <stdio.h>
#include <string.h>
#include "rime_api.h"

int main(int argc, char** argv) {
  if (argc < 3) { fprintf(stderr, "usage: commit USER_DIR SCHEMA\n"); return 2; }
  RimeApi* api = rime_get_api();
  RIME_STRUCT(RimeTraits, traits);
  traits.shared_data_dir = "/usr/share/rime-data";
  traits.user_data_dir = argv[1];
  traits.app_name = "rime.plimetest";
  traits.min_log_level = 2;
  api->setup(&traits);
  api->initialize(&traits);
  if (api->start_maintenance(False)) api->join_maintenance_thread();
  RimeSessionId s = api->create_session();
  if (!api->select_schema(s, argv[2])) { fprintf(stderr, "no schema %s\n", argv[2]); return 1; }
  char line[4096];
  while (fgets(line, sizeof line, stdin)) {
    line[strcspn(line, "\n")] = 0;
    if (!*line) continue;
    api->clear_composition(s);
    api->simulate_key_sequence(s, line);
    RIME_STRUCT(RimeCommit, c);
    if (api->get_commit(s, &c)) {
      printf("%s\t%s\n", line, c.text ? c.text : "");
      api->free_commit(&c);
    } else {
      printf("%s\t\n", line);
    }
  }
  api->destroy_session(s);
  api->finalize();
  return 0;
}
