#include <cstdlib>

#include "my_application.h"

int main(int argc, char** argv) {
  // Flutter 3.50+ Linux Wayland subsurface embedder has a known GTK-platform vs
  // EGL-raster deadlock on Wayland tiling compositors (e.g. Niri, Sway) where
  // windows freeze and stop responding to resize/close events.
  // Use XWayland (`GDK_BACKEND=x11`) automatically when DISPLAY is present,
  // unless the user explicitly sets GDK_BACKEND or ECHO_FORCE_WAYLAND=1.
  const char* force_wayland = std::getenv("ECHO_FORCE_WAYLAND");
  const char* existing_backend = std::getenv("GDK_BACKEND");
  const char* x11_display = std::getenv("DISPLAY");
  if ((force_wayland == nullptr || force_wayland[0] == '\0' || force_wayland[0] == '0') &&
      (existing_backend == nullptr || existing_backend[0] == '\0') &&
      x11_display != nullptr && x11_display[0] != '\0') {
    setenv("GDK_BACKEND", "x11", 1);
  }

  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
