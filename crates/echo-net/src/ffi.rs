//! C-ABI exports for `libecho_net` (guarded by [`echo_ffi_guard!`]).

use echo_ffi_abi::{
    echo_default_vec_free, echo_ffi_guard, EchoByteView, EchoLibInfo, EchoOwnedBytes, EchoStatus,
    ECHO_ABI_VERSION,
};

use crate::mesh::{plan_connection_route, RoutePlanInput};
use crate::policy::{MobilePowerMeshPolicy, PowerRuntimeState};

/// Capability bitmask exported by `libecho_net`:
/// - bit 0: QUIC 4-level priority framing
/// - bit 1: NAT HeartbeatScheduler with baseband coalescing
/// - bit 2: 4-level adaptive route planner + DCUtR + Circuit Relay v2
/// - bit 3: 4-tier MobilePowerMeshPolicy + NatTableGuard override
pub const NET_CAPABILITIES: u64 = 0b1111;

/// Returns ABI metadata for `libecho_net`.
///
/// # Safety
/// `out_info` must be a valid, aligned, writable pointer to [`EchoLibInfo`].
#[no_mangle]
pub unsafe extern "C" fn echo_net_abi_version(out_info: *mut EchoLibInfo) -> EchoStatus {
    echo_ffi_guard!({
        if out_info.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees `out_info` is valid for writes of `EchoLibInfo`.
        unsafe {
            out_info.write(EchoLibInfo {
                abi_version: ECHO_ABI_VERSION,
                capabilities: NET_CAPABILITIES,
            });
        }
        EchoStatus::Ok
    })
}

/// Evaluates [`plan_connection_route`] from a JSON [`RoutePlanInput`] and returns JSON [`PlannedRoute`].
///
/// # Safety
/// `input_json` must be readable; `out_route_json` must be writable.
#[no_mangle]
pub unsafe extern "C" fn echo_net_plan_route(
    input_json: EchoByteView,
    out_route_json: *mut EchoOwnedBytes,
) -> EchoStatus {
    echo_ffi_guard!({
        if out_route_json.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees valid view.
        let Ok(raw) = (unsafe { input_json.as_slice() }) else {
            return EchoStatus::ErrInvalidArg;
        };
        let Ok(input) = serde_json::from_slice::<RoutePlanInput>(raw) else {
            return EchoStatus::ErrInvalidArg;
        };
        let route = plan_connection_route(input);
        let Ok(json) = serde_json::to_vec(&route) else {
            return EchoStatus::ErrInternalPanic;
        };
        // SAFETY: Caller guarantees writable pointer.
        unsafe {
            out_route_json.write(EchoOwnedBytes::from_vec(json, echo_default_vec_free));
        }
        EchoStatus::Ok
    })
}

/// Evaluates [`MobilePowerMeshPolicy`] capabilities for a given [`PowerRuntimeState`] JSON.
///
/// # Safety
/// `state_json` must be readable; `out_caps_json` must be writable.
#[no_mangle]
pub unsafe extern "C" fn echo_net_eval_power_policy(
    policy_tier: u8,
    state_json: EchoByteView,
    mobile_charging_relay_opt_in: bool,
    allow_cellular_relay: bool,
    out_caps_json: *mut EchoOwnedBytes,
) -> EchoStatus {
    echo_ffi_guard!({
        if out_caps_json.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        let policy = match policy_tier {
            0 => MobilePowerMeshPolicy::Eco,
            1 => MobilePowerMeshPolicy::Smart,
            2 => MobilePowerMeshPolicy::AlwaysOnDirect,
            3 => MobilePowerMeshPolicy::FullMeshNode,
            _ => return EchoStatus::ErrInvalidArg,
        };
        // SAFETY: Caller guarantees valid view.
        let Ok(raw) = (unsafe { state_json.as_slice() }) else {
            return EchoStatus::ErrInvalidArg;
        };
        let Ok(state) = serde_json::from_slice::<PowerRuntimeState>(raw) else {
            return EchoStatus::ErrInvalidArg;
        };
        let caps = policy.evaluate(state, mobile_charging_relay_opt_in, allow_cellular_relay);
        let Ok(json) = serde_json::to_vec(&caps) else {
            return EchoStatus::ErrInternalPanic;
        };
        // SAFETY: Caller guarantees writable pointer.
        unsafe {
            out_caps_json.write(EchoOwnedBytes::from_vec(json, echo_default_vec_free));
        }
        EchoStatus::Ok
    })
}
