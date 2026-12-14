//! Dedicated bounded `CryptoComputePool` isolating heavy CPU-bound operations
//! (`Argon2id`, `ML-KEM`, `ML-DSA`, bulk `BLAKE3` Merkle hashing) from async I/O threads.

use std::fmt;
use std::sync::{mpsc, Arc, Mutex};
use std::thread;

use crate::error::CryptoError;

type Job = Box<dyn FnOnce() + Send + 'static>;

/// Fixed-size bounded worker pool for cryptographic computations.
pub struct CryptoComputePool {
    sender: mpsc::SyncSender<Job>,
    worker_count: usize,
}

impl fmt::Debug for CryptoComputePool {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("CryptoComputePool")
            .field("worker_count", &self.worker_count)
            .finish()
    }
}

impl CryptoComputePool {
    /// Creates a bounded compute pool with `worker_count` OS threads and queue capacity `queue_cap`.
    pub fn new(worker_count: usize, queue_cap: usize) -> Result<Self, CryptoError> {
        let workers = worker_count.max(1);
        let cap = queue_cap.max(workers * 4);
        let (tx, rx) = mpsc::sync_channel::<Job>(cap);
        let shared_rx = Arc::new(Mutex::new(rx));

        for idx in 0..workers {
            let rx_clone = Arc::clone(&shared_rx);
            thread::Builder::new()
                .name(format!("echo-crypto-worker-{idx}"))
                .spawn(move || loop {
                    let job = {
                        let Ok(guard) = rx_clone.lock() else {
                            break;
                        };
                        guard.recv()
                    };
                    match job {
                        Ok(task) => task(),
                        Err(_) => break,
                    }
                })
                .map_err(|e| CryptoError::InvalidArg(format!("failed to spawn crypto worker: {e}")))?;
        }

        Ok(Self {
            sender: tx,
            worker_count: workers,
        })
    }

    /// Executes `f` on the dedicated compute pool and blocks the calling handle until completion.
    pub fn execute<R, F>(&self, f: F) -> Result<R, CryptoError>
    where
        R: Send + 'static,
        F: FnOnce() -> R + Send + 'static,
    {
        let (res_tx, res_rx) = mpsc::sync_channel(1);
        self.sender
            .send(Box::new(move || {
                let _ = res_tx.send(f());
            }))
            .map_err(|_| CryptoError::InvalidArg("crypto compute pool shut down".into()))?;
        res_rx
            .recv()
            .map_err(|_| CryptoError::InvalidArg("crypto compute job aborted".into()))
    }
}
