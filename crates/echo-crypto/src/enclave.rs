//! Isolated private key memory enclave:
//! - Disables core dumps via `prctl(PR_SET_DUMPABLE, 0)` on Linux/Android.
//! - Locks sensitive key material pages with `mlock` (best-effort under rlimit) and zeroes on drop.
//! - Issues generational [`EchoHandle`]s so raw key bytes never leave `libecho_crypto`.

use std::fmt;
use std::sync::Mutex;

use echo_ffi_abi::EchoHandle;
use zeroize::{Zeroize, ZeroizeOnDrop};

use crate::error::CryptoError;

/// Fills `dest` with cryptographically secure random bytes from the OS CSPRNG.
pub fn csprng_fill(dest: &mut [u8]) -> Result<(), CryptoError> {
    getrandom::getrandom(dest).map_err(|e| CryptoError::RngFailed(e.to_string()))
}

/// Returns a fresh 32-byte secret key from the OS CSPRNG.
pub fn csprng_bytes_32() -> Result<SecretBytes32, CryptoError> {
    let mut raw = [0u8; 32];
    csprng_fill(&mut raw)?;
    Ok(SecretBytes32(raw))
}

/// 32-byte secret key wrapper that zeroes on drop and redacts all `Debug` output.
#[derive(Clone, Zeroize, ZeroizeOnDrop)]
pub struct SecretBytes32(pub [u8; 32]);

impl fmt::Debug for SecretBytes32 {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("[REDACTED-32B]")
    }
}

impl SecretBytes32 {
    /// Borrows the underlying 32 bytes.
    #[inline]
    pub fn as_bytes(&self) -> &[u8; 32] {
        &self.0
    }
}

/// Variable-length secret buffer that attempts `mlock` on Unix, zeroes on drop, and redacts `Debug`.
pub struct LockedSecretBuf {
    data: Vec<u8>,
    #[cfg(unix)]
    locked: bool,
}

impl fmt::Debug for LockedSecretBuf {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "[REDACTED-{}B]", self.data.len())
    }
}

impl LockedSecretBuf {
    /// Creates a new locked secret buffer from `bytes`.
    pub fn new(bytes: Vec<u8>) -> Self {
        #[cfg(unix)]
        let locked = if !bytes.is_empty() {
            // SAFETY: `bytes.as_ptr()` is valid for `bytes.len()` bytes; best-effort mlock.
            unsafe { libc::mlock(bytes.as_ptr().cast(), bytes.len()) == 0 }
        } else {
            false
        };

        Self {
            data: bytes,
            #[cfg(unix)]
            locked,
        }
    }

    /// Borrows the secret bytes.
    #[inline]
    pub fn as_slice(&self) -> &[u8] {
        &self.data
    }
}

impl Drop for LockedSecretBuf {
    fn drop(&mut self) {
        self.data.zeroize();
        #[cfg(unix)]
        if self.locked && !self.data.is_empty() {
            // SAFETY: Matching `munlock` for the exact buffer locked in `new`.
            unsafe {
                libc::munlock(self.data.as_ptr().cast(), self.data.len());
            }
        }
    }
}

/// Hardens process memory against core dumps on Linux/Android (`PR_SET_DUMPABLE = 0`).
pub fn harden_process_memory() {
    #[cfg(any(target_os = "linux", target_os = "android"))]
    {
        // SAFETY: `prctl(PR_SET_DUMPABLE, 0, 0, 0, 0)` is a safe process-level security hardening syscall.
        unsafe {
            let _ = libc::prctl(libc::PR_SET_DUMPABLE, 0, 0, 0, 0);
        }
    }
}

struct Slot<T> {
    generation: u32,
    value: Option<T>,
}

/// Thread-safe generational handle table preventing ABA and Use-After-Free across C-ABI.
pub struct EnclaveTable<T> {
    slots: Mutex<Vec<Slot<T>>>,
}

impl<T> fmt::Debug for EnclaveTable<T> {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("EnclaveTable([REDACTED])")
    }
}

impl<T> Default for EnclaveTable<T> {
    fn default() -> Self {
        Self {
            slots: Mutex::new(Vec::new()),
        }
    }
}

impl<T> EnclaveTable<T> {
    /// Inserts `value` and returns a unique generational [`EchoHandle`].
    pub fn insert(&self, value: T) -> Result<EchoHandle, CryptoError> {
        let mut guard = self
            .slots
            .lock()
            .map_err(|_| CryptoError::InvalidHandle)?;

        for (idx, slot) in guard.iter_mut().enumerate() {
            if slot.value.is_none() {
                slot.generation = slot.generation.wrapping_add(1).max(1);
                slot.value = Some(value);
                return Ok(EchoHandle::new(slot.generation, idx as u32));
            }
        }

        let idx = guard.len() as u32;
        guard.push(Slot {
            generation: 1,
            value: Some(value),
        });
        Ok(EchoHandle::new(1, idx))
    }

    /// Executes `f` with a shared reference to the item at `handle`.
    pub fn with_ref<R>(&self, handle: EchoHandle, f: impl FnOnce(&T) -> Result<R, CryptoError>) -> Result<R, CryptoError> {
        if handle.is_invalid() {
            return Err(CryptoError::InvalidHandle);
        }
        let guard = self
            .slots
            .lock()
            .map_err(|_| CryptoError::InvalidHandle)?;
        let slot = guard
            .get(handle.slot() as usize)
            .ok_or(CryptoError::InvalidHandle)?;
        if slot.generation != handle.generation() {
            return Err(CryptoError::InvalidHandle);
        }
        let val = slot.value.as_ref().ok_or(CryptoError::InvalidHandle)?;
        f(val)
    }

    /// Executes `f` with a mutable reference to the item at `handle`.
    pub fn with_mut<R>(
        &self,
        handle: EchoHandle,
        f: impl FnOnce(&mut T) -> Result<R, CryptoError>,
    ) -> Result<R, CryptoError> {
        if handle.is_invalid() {
            return Err(CryptoError::InvalidHandle);
        }
        let mut guard = self
            .slots
            .lock()
            .map_err(|_| CryptoError::InvalidHandle)?;
        let slot = guard
            .get_mut(handle.slot() as usize)
            .ok_or(CryptoError::InvalidHandle)?;
        if slot.generation != handle.generation() {
            return Err(CryptoError::InvalidHandle);
        }
        let val = slot.value.as_mut().ok_or(CryptoError::InvalidHandle)?;
        f(val)
    }

    /// Removes and drops (zeroizing) the item at `handle`, bumping its generation.
    pub fn remove(&self, handle: EchoHandle) -> Result<(), CryptoError> {
        if handle.is_invalid() {
            return Err(CryptoError::InvalidHandle);
        }
        let mut guard = self
            .slots
            .lock()
            .map_err(|_| CryptoError::InvalidHandle)?;
        let slot = guard
            .get_mut(handle.slot() as usize)
            .ok_or(CryptoError::InvalidHandle)?;
        if slot.generation != handle.generation() || slot.value.is_none() {
            return Err(CryptoError::InvalidHandle);
        }
        slot.value = None;
        slot.generation = slot.generation.wrapping_add(1).max(1);
        Ok(())
    }

    /// Wipes all items in the enclave (used on logout or remote device revocation).
    pub fn clear_all(&self) {
        if let Ok(mut guard) = self.slots.lock() {
            for slot in guard.iter_mut() {
                slot.value = None;
                slot.generation = slot.generation.wrapping_add(1).max(1);
            }
        }
    }
}
