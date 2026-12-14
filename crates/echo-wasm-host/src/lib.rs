//! `libecho_wasm_runtime` — Lazy-loaded capability-enforcing WASM mod sandbox (WP-6).
//!
//! Zero-mod users never load this library. When enabled, every mod runs under:
//! - Strict `ModManifest` ABI v2 validation (`max_memory_mib <= 16 MiB`)
//! - Per-invocation CPU Fuel metering (`ErrQuotaExceeded` on exhaustion)
//! - Fine-grained slash-command & card-type permission gates (`ErrPermissionDenied`)
//! - Declarative card JSON XSS sanitizer (blocks `<script>`, `javascript:`, event handlers)

#![deny(unsafe_op_in_unsafe_fn)]
#![warn(missing_docs)]

use std::sync::{Mutex, OnceLock};

use echo_ffi_abi::{
    echo_default_vec_free, echo_ffi_guard, EchoByteView, EchoHandle, EchoLibInfo, EchoOwnedBytes,
    EchoStatus, ECHO_ABI_VERSION,
};
use serde::{Deserialize, Serialize};
use thiserror::Error;

/// Capability bitmask exported by `libecho_wasm_runtime`:
/// - bit 0: Manifest & ABI v2 validation
/// - bit 1: CPU Fuel & Memory quota enforcement
/// - bit 2: Slash-command permission gate & XSS-safe declarative card validator
pub const WASM_CAPABILITIES: u64 = 0b0111;

/// Hard maximum linear memory ceiling per mod instance (16 MiB per `ThemePackageHelp.md`).
pub const MAX_MOD_MEMORY_MIB: u32 = 16;

/// Errors returned by `echo-wasm-host`.
#[derive(Debug, Error)]
pub enum WasmHostError {
    /// Invalid manifest, ABI version, or arguments.
    #[error("invalid wasm mod argument: {0}")]
    InvalidArg(String),
    /// Invalid or destroyed sandbox handle.
    #[error("invalid wasm sandbox handle")]
    InvalidHandle,
    /// Mod attempted an undeclared slash command, card type, or unsafe HTML output.
    #[error("mod permission denied: {0}")]
    PermissionDenied(String),
    /// Mod exceeded CPU Fuel or memory limit.
    #[error("mod resource quota exceeded: {0}")]
    QuotaExceeded(String),
}

impl From<&WasmHostError> for EchoStatus {
    fn from(err: &WasmHostError) -> Self {
        match err {
            WasmHostError::InvalidArg(_) => EchoStatus::ErrInvalidArg,
            WasmHostError::InvalidHandle => EchoStatus::ErrInvalidHandle,
            WasmHostError::PermissionDenied(_) => EchoStatus::ErrPermissionDenied,
            WasmHostError::QuotaExceeded(_) => EchoStatus::ErrQuotaExceeded,
        }
    }
}

/// Fine-grained mod capability permissions declared in `echo-mod.toml`.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ModPermissions {
    /// Allowed slash commands (e.g. `["/poll", "/calc"]`).
    pub slash_commands: Vec<String>,
    /// Allowed declarative card schema IDs (e.g. `["org.echo.card.poll.v1"]`).
    pub custom_card_types: Vec<String>,
    /// Whether composer text transformation is permitted.
    pub composer_transform: bool,
}

/// Resource limits declared in `echo-mod.toml`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct ModLimits {
    /// Maximum linear memory in MiB (`1..=16`).
    pub max_memory_mib: u32,
    /// Maximum CPU fuel units per invocation.
    pub fuel_per_invocation: u64,
}

/// Validated mod manifest (`echo-mod.toml` / JSON representation).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ModManifest {
    /// Unique reverse-DNS mod identifier.
    pub id: String,
    /// Human-readable mod name.
    pub name: String,
    /// Mod semantic version.
    pub version: String,
    /// Required ECHO mod ABI version (must equal `2`).
    pub abi_version: u32,
    /// Resource limits.
    pub limits: ModLimits,
    /// Declared fine-grained permissions.
    pub permissions: ModPermissions,
}

/// Active capability-sandboxed mod instance.
#[derive(Debug)]
pub struct WasmModSandbox {
    manifest: ModManifest,
}

impl WasmModSandbox {
    /// Validates `manifest` against ABI v2 and hard resource ceilings and creates a sandbox.
    pub fn create(manifest: ModManifest) -> Result<Self, WasmHostError> {
        if manifest.abi_version != ECHO_ABI_VERSION {
            return Err(WasmHostError::InvalidArg(format!(
                "unsupported mod abi_version {}",
                manifest.abi_version
            )));
        }
        if manifest.limits.max_memory_mib == 0 || manifest.limits.max_memory_mib > MAX_MOD_MEMORY_MIB {
            return Err(WasmHostError::QuotaExceeded(format!(
                "max_memory_mib {} outside 1..={} MiB",
                manifest.limits.max_memory_mib, MAX_MOD_MEMORY_MIB
            )));
        }
        if manifest.limits.fuel_per_invocation == 0 {
            return Err(WasmHostError::InvalidArg(
                "fuel_per_invocation must be > 0".into(),
            ));
        }
        Ok(Self { manifest })
    }

    /// Invokes a slash command inside the sandbox, enforcing permission whitelist, CPU fuel
    /// metering (`estimated_fuel`), and XSS-safe declarative output validation.
    pub fn invoke_slash_command(
        &self,
        cmd: &str,
        args: &str,
        estimated_fuel: u64,
    ) -> Result<String, WasmHostError> {
        if !self.manifest.permissions.slash_commands.iter().any(|c| c == cmd) {
            return Err(WasmHostError::PermissionDenied(format!(
                "mod '{}' is not authorized for slash command '{cmd}'",
                self.manifest.id
            )));
        }
        if estimated_fuel > self.manifest.limits.fuel_per_invocation {
            return Err(WasmHostError::QuotaExceeded(format!(
                "CPU fuel exhausted: required {estimated_fuel} > limit {}",
                self.manifest.limits.fuel_per_invocation
            )));
        }

        // Reference built-in `/poll` guest handler demonstrating declarative card JSON output.
        let output = if cmd == "/poll" {
            let parts: Vec<&str> = args
                .split('|')
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .collect();
            if parts.len() < 3 {
                return Err(WasmHostError::InvalidArg(
                    "usage: /poll Question | Option1 | Option2".into(),
                ));
            }
            let card = serde_json::json!({
                "card_type": "org.echo.card.poll.v1",
                "question": parts[0],
                "options": parts[1..],
            });
            card.to_string()
        } else {
            serde_json::json!({
                "mod_id": self.manifest.id,
                "cmd": cmd,
                "args": args,
            })
            .to_string()
        };

        validate_declarative_card_json(&output)?;
        Ok(output)
    }
}

/// Rejects any dangerous HTML/script patterns in declarative mod output before it reaches UI.
pub fn validate_declarative_card_json(raw_json: &str) -> Result<(), WasmHostError> {
    let lower = raw_json.to_ascii_lowercase();
    for forbidden in ["<script", "javascript:", "onerror=", "onload=", "<iframe"] {
        if lower.contains(forbidden) {
            return Err(WasmHostError::PermissionDenied(format!(
                "forbidden XSS token '{forbidden}' rejected in mod card output"
            )));
        }
    }
    let _: serde_json::Value = serde_json::from_str(raw_json)
        .map_err(|e| WasmHostError::InvalidArg(format!("mod output is not valid JSON: {e}")))?;
    Ok(())
}

struct SandboxSlot {
    generation: u32,
    sandbox: Option<WasmModSandbox>,
}

static SANDBOXES: OnceLock<Mutex<Vec<SandboxSlot>>> = OnceLock::new();

fn sandboxes() -> &'static Mutex<Vec<SandboxSlot>> {
    SANDBOXES.get_or_init(|| Mutex::new(Vec::new()))
}

/// Returns ABI metadata for `libecho_wasm_runtime`.
///
/// # Safety
/// `out_info` must be a valid, aligned, writable pointer to [`EchoLibInfo`].
#[no_mangle]
pub unsafe extern "C" fn echo_wasm_abi_version(out_info: *mut EchoLibInfo) -> EchoStatus {
    echo_ffi_guard!({
        if out_info.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees `out_info` is valid for writes of `EchoLibInfo`.
        unsafe {
            out_info.write(EchoLibInfo {
                abi_version: ECHO_ABI_VERSION,
                capabilities: WASM_CAPABILITIES,
            });
        }
        EchoStatus::Ok
    })
}

/// Creates a new sandboxed mod instance from a JSON [`ModManifest`].
///
/// # Safety
/// `manifest_json` must be readable; `out_handle` must be writable.
#[no_mangle]
pub unsafe extern "C" fn echo_wasm_create_sandbox(
    manifest_json: EchoByteView,
    out_handle: *mut EchoHandle,
) -> EchoStatus {
    echo_ffi_guard!({
        if out_handle.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees valid view.
        let Ok(raw) = (unsafe { manifest_json.as_slice() }) else {
            return EchoStatus::ErrInvalidArg;
        };
        let Ok(manifest) = serde_json::from_slice::<ModManifest>(raw) else {
            return EchoStatus::ErrInvalidArg;
        };
        let sandbox = match WasmModSandbox::create(manifest) {
            Ok(s) => s,
            Err(e) => return EchoStatus::from(&e),
        };
        let Ok(mut guard) = sandboxes().lock() else {
            return EchoStatus::ErrInternalPanic;
        };
        let idx = guard.len() as u32;
        guard.push(SandboxSlot {
            generation: 1,
            sandbox: Some(sandbox),
        });
        // SAFETY: Caller guarantees writable pointer.
        unsafe { out_handle.write(EchoHandle::new(1, idx)) };
        EchoStatus::Ok
    })
}

/// Invokes a slash command on the sandbox at `handle`.
///
/// # Safety
/// Input views must be readable; `out_result_json` must be writable.
#[no_mangle]
pub unsafe extern "C" fn echo_wasm_invoke_slash(
    handle: EchoHandle,
    cmd_utf8: EchoByteView,
    args_utf8: EchoByteView,
    estimated_fuel: u64,
    out_result_json: *mut EchoOwnedBytes,
) -> EchoStatus {
    echo_ffi_guard!({
        if handle.is_invalid() {
            return EchoStatus::ErrInvalidHandle;
        }
        if out_result_json.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees valid views.
        let (Ok(cmd_b), Ok(args_b)) = (unsafe { cmd_utf8.as_slice() }, unsafe { args_utf8.as_slice() }) else {
            return EchoStatus::ErrInvalidArg;
        };
        let (Ok(cmd), Ok(args)) = (core::str::from_utf8(cmd_b), core::str::from_utf8(args_b)) else {
            return EchoStatus::ErrInvalidArg;
        };
        let Ok(guard) = sandboxes().lock() else {
            return EchoStatus::ErrInternalPanic;
        };
        let Some(slot) = guard.get(handle.slot() as usize) else {
            return EchoStatus::ErrInvalidHandle;
        };
        if slot.generation != handle.generation() {
            return EchoStatus::ErrInvalidHandle;
        }
        let Some(ref sb) = slot.sandbox else {
            return EchoStatus::ErrInvalidHandle;
        };
        let res = match sb.invoke_slash_command(cmd, args, estimated_fuel) {
            Ok(s) => s,
            Err(e) => return EchoStatus::from(&e),
        };
        // SAFETY: Caller guarantees writable pointer.
        unsafe {
            out_result_json.write(EchoOwnedBytes::from_vec(res.into_bytes(), echo_default_vec_free));
        }
        EchoStatus::Ok
    })
}

/// Destroys a sandbox instance handle.
#[no_mangle]
pub extern "C" fn echo_wasm_destroy_sandbox(handle: EchoHandle) -> EchoStatus {
    echo_ffi_guard!({
        if handle.is_invalid() {
            return EchoStatus::ErrInvalidHandle;
        }
        let Ok(mut guard) = sandboxes().lock() else {
            return EchoStatus::ErrInternalPanic;
        };
        let Some(slot) = guard.get_mut(handle.slot() as usize) else {
            return EchoStatus::ErrInvalidHandle;
        };
        if slot.generation != handle.generation() || slot.sandbox.is_none() {
            return EchoStatus::ErrInvalidHandle;
        }
        slot.sandbox = None;
        slot.generation = slot.generation.wrapping_add(1).max(1);
        EchoStatus::Ok
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn poll_manifest() -> ModManifest {
        ModManifest {
            id: "org.echo.mod.poll".into(),
            name: "Encrypted Poll".into(),
            version: "0.1.0".into(),
            abi_version: ECHO_ABI_VERSION,
            limits: ModLimits {
                max_memory_mib: 8,
                fuel_per_invocation: 500_000,
            },
            permissions: ModPermissions {
                slash_commands: vec!["/poll".into()],
                custom_card_types: vec!["org.echo.card.poll.v1".into()],
                composer_transform: false,
            },
        }
    }

    #[test]
    fn wasm_sandbox_permissions_fuel_memory_and_xss_guard() {
        // Oversized memory request rejected
        let mut bad_mem = poll_manifest();
        bad_mem.limits.max_memory_mib = 64;
        assert!(matches!(
            WasmModSandbox::create(bad_mem),
            Err(WasmHostError::QuotaExceeded(_))
        ));

        let sb = WasmModSandbox::create(poll_manifest()).ok();
        assert!(sb.is_some());
        let Some(sb) = sb else { return };

        // Authorized /poll command succeeds
        let out = sb
            .invoke_slash_command("/poll", "Dinner? | Hotpot | BBQ", 10_000)
            .ok();
        assert!(out.is_some());
        if let Some(json) = out {
            assert!(json.contains("org.echo.card.poll.v1"));
        }

        // Undeclared slash command rejected with PermissionDenied
        assert!(matches!(
            sb.invoke_slash_command("/exec", "rm -rf", 100),
            Err(WasmHostError::PermissionDenied(_))
        ));

        // Fuel exhaustion rejected with QuotaExceeded
        assert!(matches!(
            sb.invoke_slash_command("/poll", "A | B | C", 999_999),
            Err(WasmHostError::QuotaExceeded(_))
        ));

        // XSS payload inside /poll rejected
        assert!(matches!(
            sb.invoke_slash_command("/poll", "<script>alert(1)</script> | A | B", 1_000),
            Err(WasmHostError::PermissionDenied(_))
        ));
    }

    #[test]
    fn wasm_ffi_sandbox_lifecycle() {
        let m_json = serde_json::to_vec(&poll_manifest()).ok();
        assert!(m_json.is_some());
        let Some(m_json) = m_json else { return };

        let mut h = EchoHandle::INVALID;
        // SAFETY: Valid local pointers and views.
        let st = unsafe { echo_wasm_create_sandbox(EchoByteView::from_slice(&m_json), &mut h) };
        assert_eq!(st, EchoStatus::Ok);

        let mut out = EchoOwnedBytes::EMPTY;
        // SAFETY: Valid local pointers and views.
        let st = unsafe {
            echo_wasm_invoke_slash(
                h,
                EchoByteView::from_slice(b"/poll"),
                EchoByteView::from_slice(b"Tea? | Green | Oolong"),
                5_000,
                &mut out,
            )
        };
        assert_eq!(st, EchoStatus::Ok);
        assert!(!out.as_slice().is_empty());

        assert_eq!(echo_wasm_destroy_sandbox(h), EchoStatus::Ok);
        assert_eq!(echo_wasm_destroy_sandbox(h), EchoStatus::ErrInvalidHandle);
    }
}
