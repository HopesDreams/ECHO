# ECHO v2.1 Windows native dynamic library bundling hook (`WP-7C`).
# Copies echo_bridge.dll + 5 isolated Rust dynamic libraries alongside echo.exe
# so LoadLibraryExW(LOAD_LIBRARY_SEARCH_APPLICATION_DIR) loads verified binaries only.
set(ECHO_NATIVE_DLLS
  echo_bridge.dll
  echo_crypto.dll
  echo_storage.dll
  echo_net.dll
  echo_av.dll
  echo_wasm_runtime.dll
)

set(ECHO_RUST_TARGET_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../../target/release")
foreach(ECHO_DLL ${ECHO_NATIVE_DLLS})
  if(EXISTS "${ECHO_RUST_TARGET_DIR}/${ECHO_DLL}")
    install(FILES "${ECHO_RUST_TARGET_DIR}/${ECHO_DLL}"
      DESTINATION "${CMAKE_INSTALL_PREFIX}"
      COMPONENT Runtime)
  endif()
endforeach()
