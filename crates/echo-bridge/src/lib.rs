//! `libecho_bridge` — Sole native entry point for ECHO v2.1 Flutter clients (`WP-7A`).
//!
//! - Statically links `echo-core` and exposes safe, zero-secret APIs in [`api`] & [`production`].
//! - Provides an in-process `127.0.0.1` HTTP Range media streamer protected by 256-bit single-use
//!   session tokens in [`loopback_media`] (PLAN §3.5).
//! - Exports panic-guarded C-ABI entry points for direct `dart:ffi` invocation in [`ffi`].

#![deny(unsafe_op_in_unsafe_fn)]
#![warn(missing_docs)]

pub mod api;
pub mod ffi;
pub mod loopback_media;
pub mod node_client;
pub mod production;

pub use api::{BridgeError, EchoBridgeRuntime};
pub use ffi::BRIDGE_CAPABILITIES;
pub use loopback_media::{LoopbackMediaServer, MediaStreamGrant};
pub use production::ProductionEngine;
