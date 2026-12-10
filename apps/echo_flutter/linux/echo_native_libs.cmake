# ECHO v2.1 Linux native dynamic library bundling hook (`WP-7C`).
# Copies libecho_bridge + 5 isolated Rust dynamic libraries into `bundle/lib/`.
set(ECHO_NATIVE_LIBS
  libecho_bridge.so
  libecho_crypto.so
  libecho_storage.so
  libecho_net.so
  libecho_av.so
  libecho_wasm_runtime.so
)

set(ECHO_RUST_TARGET_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../../target/release")
foreach(ECHO_LIB ${ECHO_NATIVE_LIBS})
  if(EXISTS "${ECHO_RUST_TARGET_DIR}/${ECHO_LIB}")
    install(FILES "${ECHO_RUST_TARGET_DIR}/${ECHO_LIB}"
      DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
      COMPONENT Runtime)
  endif()
endforeach()
