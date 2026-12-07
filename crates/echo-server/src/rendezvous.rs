//! Stateless `--public-rendezvous` community hole-punching coordinator (`PLAN.md` §4.2).
//!
//! Forwards tiny (`<= 2 KiB`) encrypted hole-punching coordinate packets without persisting
//! any user metadata or chat data to disk.

use std::collections::HashMap;

use crate::auth::ServerError;

/// Hard size cap on stateless rendezvous coordinate packets (2 KiB).
pub const RENDEZVOUS_MAX_COORD_BYTES: usize = 2048;

/// Stateless in-memory coordinate relay for `--public-rendezvous` mode.
#[derive(Debug, Default)]
pub struct PublicRendezvousRelay {
    /// Ephemeral RAM-only mailboxes keyed by one-time rendezvous pair token.
    ephemeral_slots: HashMap<[u8; 32], Vec<Vec<u8>>>,
}

impl PublicRendezvousRelay {
    /// Posts an encrypted hole-punching coordinate packet into an ephemeral RAM slot.
    pub fn post_coordinate(
        &mut self,
        pair_token: [u8; 32],
        encrypted_coord: Vec<u8>,
    ) -> Result<(), ServerError> {
        if encrypted_coord.len() > RENDEZVOUS_MAX_COORD_BYTES {
            return Err(ServerError::QuotaExceeded(format!(
                "rendezvous coordinate {}B exceeds {}B limit",
                encrypted_coord.len(),
                RENDEZVOUS_MAX_COORD_BYTES
            )));
        }
        let slot = self.ephemeral_slots.entry(pair_token).or_default();
        if slot.len() >= 4 {
            return Err(ServerError::QuotaExceeded(
                "ephemeral rendezvous slot full".into(),
            ));
        }
        slot.push(encrypted_coord);
        Ok(())
    }

    /// Consumes and immediately destroys the ephemeral coordinates for `pair_token`.
    pub fn take_coordinates(&mut self, pair_token: &[u8; 32]) -> Vec<Vec<u8>> {
        self.ephemeral_slots.remove(pair_token).unwrap_or_default()
    }
}
