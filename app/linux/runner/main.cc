#include <X11/Xlib.h>

#include "my_application.h"

int main(int argc, char** argv) {
  // libmpv renders video from its own thread; without this Xlib aborts with
  // "XInitThreads has not been called" while video plays.
  XInitThreads();
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
