//! NAT keepalive `HeartbeatScheduler` with adaptive/manual intervals and baseband-aligned
//! batch coalescing (`±500ms` deterministic jitter) to sustain UDP hole-punched mappings across
//! carrier CGNAT (`20~30s` timeout) while minimizing mobile radio tail power.

use std::collections::HashMap;
use std::time::Duration;

use serde::{Deserialize, Serialize};

/// Conservative default keepalive interval on cellular CGNAT (15 seconds).
pub const DEFAULT_CELLULAR_INTERVAL_SECS: u64 = 15;

/// Conservative default keepalive interval on Wi-Fi / home routers (25 seconds).
pub const DEFAULT_WIFI_INTERVAL_SECS: u64 = 25;

/// Maximum coalescing jitter magnitude in milliseconds (`±500ms`).
pub const COALESCING_JITTER_MAX_MS: i64 = 500;

/// Consecutive missed heartbeat ACKs before declaring a NAT hole broken and triggering re-punch.
pub const MAX_MISSED_ACKS: u8 = 2;

/// User-configurable heartbeat interval strategy.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum HeartbeatIntervalMode {
    /// Automatically chooses 15s (cellular) or 25s (Wi-Fi) and probes longer intervals safely.
    Adaptive {
        /// Whether current link is Wi-Fi/Ethernet (`true`) or cellular (`false`).
        on_wifi: bool,
        /// Probed safe interval in seconds (starts at conservative default).
        probed_secs: u64,
    },
    /// User-forced manual interval in seconds (e.g. 10s, 15s, 25s, 45s, or custom).
    ManualForced {
        /// Exact forced interval in seconds (clamped to `>= 5s`).
        interval_secs: u64,
    },
}

impl HeartbeatIntervalMode {
    /// Returns the effective heartbeat period.
    #[inline]
    pub const fn period(&self) -> Duration {
        match *self {
            Self::Adaptive { on_wifi, probed_secs } => {
                let default_s = if on_wifi {
                    DEFAULT_WIFI_INTERVAL_SECS
                } else {
                    DEFAULT_CELLULAR_INTERVAL_SECS
                };
                let secs = if probed_secs >= 5 { probed_secs } else { default_s };
                Duration::from_secs(secs)
            }
            Self::ManualForced { interval_secs } => {
                let secs = if interval_secs >= 5 { interval_secs } else { 5 };
                Duration::from_secs(secs)
            }
        }
    }
}

/// Tracked active P2P NAT hole state.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PeerHoleState {
    /// Remote peer identifier (`uid@node:device_id`).
    pub peer_id: String,
    /// Last monotonic tick (ms) when a `PING + PADDING` frame was sent.
    pub last_sent_ms: u64,
    /// Consecutive unacknowledged heartbeat ticks.
    pub missed_acks: u8,
}

/// Coalesced batch of peers whose keepalive `PING + PADDING` frames should be transmitted
/// in a single aligned baseband radio burst.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CoalescedHeartbeatBatch {
    /// Aligned slot timestamp in milliseconds (including `±500ms` jitter).
    pub fire_at_ms: u64,
    /// All peer IDs coalesced into this single radio wakeup burst.
    pub peer_ids: Vec<String>,
}

/// Manages NAT keepalive timing and baseband slot coalescing across all active P2P holes.
#[derive(Debug, Clone)]
pub struct HeartbeatScheduler {
    mode: HeartbeatIntervalMode,
    peers: HashMap<String, PeerHoleState>,
    next_slot_ms: u64,
}

impl HeartbeatScheduler {
    /// Creates a new scheduler starting at monotonic clock `now_ms`.
    pub fn new(mode: HeartbeatIntervalMode, now_ms: u64) -> Self {
        let period_ms = mode.period().as_millis() as u64;
        Self {
            mode,
            peers: HashMap::new(),
            next_slot_ms: now_ms.saturating_add(period_ms),
        }
    }

    /// Updates interval mode (e.g., on Wi-Fi <-> 5G handover or user settings change).
    pub fn set_mode(&mut self, mode: HeartbeatIntervalMode, now_ms: u64) {
        self.mode = mode;
        let period_ms = mode.period().as_millis() as u64;
        self.next_slot_ms = now_ms.saturating_add(period_ms);
    }

    /// Registers an active P2P NAT hole into the coalesced heartbeat group.
    pub fn register_hole(&mut self, peer_id: impl Into<String>, now_ms: u64) {
        let id = peer_id.into();
        self.peers.insert(
            id.clone(),
            PeerHoleState {
                peer_id: id,
                last_sent_ms: now_ms,
                missed_acks: 0,
            },
        );
    }

    /// Removes a closed P2P hole.
    pub fn unregister_hole(&mut self, peer_id: &str) {
        self.peers.remove(peer_id);
    }

    /// Records a received `ACK` from `peer_id`, resetting its missed-ACK counter.
    pub fn record_ack(&mut self, peer_id: &str) {
        if let Some(st) = self.peers.get_mut(peer_id) {
            st.missed_acks = 0;
        }
    }

    /// Evaluates whether the coalesced baseband wakeup slot has arrived at `now_ms`.
    ///
    /// Returns `(optional_batch_to_send, peers_requiring_immediate_repunch)`.
    pub fn poll_slot(
        &mut self,
        now_ms: u64,
        jitter_ms: i64,
    ) -> (Option<CoalescedHeartbeatBatch>, Vec<String>) {
        if self.peers.is_empty() || now_ms < self.next_slot_ms {
            return (None, Vec::new());
        }

        let clamped_jitter = jitter_ms.clamp(-COALESCING_JITTER_MAX_MS, COALESCING_JITTER_MAX_MS);
        let period_ms = self.mode.period().as_millis() as i64;
        let next = (now_ms as i64 + period_ms + clamped_jitter).max(now_ms as i64 + 1000) as u64;
        self.next_slot_ms = next;

        let mut to_send = Vec::with_capacity(self.peers.len());
        let mut needs_repunch = Vec::new();

        for st in self.peers.values_mut() {
            if st.missed_acks >= MAX_MISSED_ACKS {
                needs_repunch.push(st.peer_id.clone());
                st.missed_acks = 0;
            } else {
                st.missed_acks = st.missed_acks.saturating_add(1);
                st.last_sent_ms = now_ms;
                to_send.push(st.peer_id.clone());
            }
        }
        to_send.sort();
        needs_repunch.sort();

        let batch = if to_send.is_empty() {
            None
        } else {
            Some(CoalescedHeartbeatBatch {
                fire_at_ms: now_ms,
                peer_ids: to_send,
            })
        };

        (batch, needs_repunch)
    }
}
