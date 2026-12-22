//! Shared persistent GPU physics slot management for Path and Connected drivers.
//! Each solver keeps a separate 32-slot GPU state bank, while this manager
//! centralizes token validation, LRU assignment and invalidation semantics.
use std::collections::HashSet;

pub(crate) const MAX_PHYSICS_SLOTS743: usize = 32;

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) enum PhysicsStateDomain743 {
    Connected,
    Path,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) struct PhysicsSlot743 {
    pub(crate) slot: usize,
    pub(crate) fresh: bool,
}

#[derive(Default)]
struct DomainSlots743 {
    tokens: [Option<u32>; MAX_PHYSICS_SLOTS743],
    last_used: [u64; MAX_PHYSICS_SLOTS743],
    clock: u64,
}

impl DomainSlots743 {
    fn assign(&mut self, tokens: &[u32]) -> Result<Vec<PhysicsSlot743>, String> {
        if tokens.is_empty() || tokens.len() > MAX_PHYSICS_SLOTS743 {
            return Err("GPU physics state slot batch size".into());
        }
        let mut active = HashSet::with_capacity(tokens.len());
        for token in tokens {
            if *token == 0 || !active.insert(*token) {
                return Err("GPU physics state token is zero or duplicated".into());
            }
        }
        let mut result = Vec::with_capacity(tokens.len());
        for token in tokens {
            self.clock = self.clock.saturating_add(1);
            let existing = self.tokens.iter().position(|value| *value == Some(*token));
            let (slot, fresh) = if let Some(slot) = existing {
                (slot, false)
            } else {
                let slot = self.tokens.iter().position(Option::is_none).or_else(|| {
                    (0..MAX_PHYSICS_SLOTS743)
                        .filter(|index| self.tokens[*index].is_some_and(|old| !active.contains(&old)))
                        .min_by_key(|index| self.last_used[*index])
                }).ok_or("GPU physics state slots exhausted")?;
                self.tokens[slot] = Some(*token);
                (slot, true)
            };
            self.last_used[slot] = self.clock;
            result.push(PhysicsSlot743 { slot, fresh });
        }
        Ok(result)
    }

    fn invalidate(&mut self, token: u32) {
        if let Some(slot) = self.tokens.iter().position(|value| *value == Some(token)) {
            self.tokens[slot] = None;
            self.last_used[slot] = 0;
        }
    }

    fn invalidate_all(&mut self) {
        self.tokens = [None; MAX_PHYSICS_SLOTS743];
        self.last_used = [0; MAX_PHYSICS_SLOTS743];
    }

    fn contains(&self, token: u32) -> bool {
        self.tokens.iter().any(|value| *value == Some(token))
    }
}

/// One manager shared by both GPU solvers. Domain-specific banks prevent a
/// Path batch from evicting Connected Physics state (and vice versa), while
/// keeping token allocation and lifecycle rules identical.
#[derive(Default)]
pub(crate) struct PersistentPhysicsState743 {
    connected: DomainSlots743,
    path: DomainSlots743,
}

impl PersistentPhysicsState743 {
    fn bank_mut(&mut self, domain: PhysicsStateDomain743) -> &mut DomainSlots743 {
        match domain {
            PhysicsStateDomain743::Connected => &mut self.connected,
            PhysicsStateDomain743::Path => &mut self.path,
        }
    }

    #[cfg(test)]
    fn bank(&self, domain: PhysicsStateDomain743) -> &DomainSlots743 {
        match domain {
            PhysicsStateDomain743::Connected => &self.connected,
            PhysicsStateDomain743::Path => &self.path,
        }
    }

    pub(crate) fn assign(
        &mut self,
        domain: PhysicsStateDomain743,
        tokens: &[u32],
    ) -> Result<Vec<PhysicsSlot743>, String> {
        self.bank_mut(domain).assign(tokens)
    }

    pub(crate) fn invalidate(&mut self, domain: PhysicsStateDomain743, token: u32) {
        self.bank_mut(domain).invalidate(token);
    }

    pub(crate) fn invalidate_many(&mut self, domain: PhysicsStateDomain743, tokens: &[u32]) {
        let bank = self.bank_mut(domain);
        for token in tokens {
            bank.invalidate(*token);
        }
    }

    pub(crate) fn invalidate_all(&mut self, domain: PhysicsStateDomain743) {
        self.bank_mut(domain).invalidate_all();
    }

    #[cfg(test)]
    fn contains(&self, domain: PhysicsStateDomain743, token: u32) -> bool {
        self.bank(domain).contains(token)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn path_and_connected_domains_are_isolated() {
        let mut manager = PersistentPhysicsState743::default();
        let connected = manager.assign(PhysicsStateDomain743::Connected, &[7]).unwrap();
        let path = manager.assign(PhysicsStateDomain743::Path, &[7]).unwrap();
        assert_eq!(connected[0].slot, path[0].slot);
        assert!(connected[0].fresh && path[0].fresh);
        assert!(manager.contains(PhysicsStateDomain743::Connected, 7));
        assert!(manager.contains(PhysicsStateDomain743::Path, 7));
        manager.invalidate(PhysicsStateDomain743::Path, 7);
        assert!(manager.contains(PhysicsStateDomain743::Connected, 7));
        assert!(!manager.contains(PhysicsStateDomain743::Path, 7));
    }

    #[test]
    fn stable_tokens_reuse_slots_and_reset_as_fresh() {
        let mut manager = PersistentPhysicsState743::default();
        let first = manager.assign(PhysicsStateDomain743::Connected, &[10, 20]).unwrap();
        let second = manager.assign(PhysicsStateDomain743::Connected, &[20, 10]).unwrap();
        assert_eq!(second[0].slot, first[1].slot);
        assert_eq!(second[1].slot, first[0].slot);
        assert!(second.iter().all(|slot| !slot.fresh));
        manager.invalidate(PhysicsStateDomain743::Connected, 10);
        let reset = manager.assign(PhysicsStateDomain743::Connected, &[10]).unwrap();
        assert!(reset[0].fresh);
    }

    #[test]
    fn lru_never_evicts_a_token_active_in_the_same_batch() {
        let mut manager = PersistentPhysicsState743::default();
        let all: Vec<u32> = (1..=MAX_PHYSICS_SLOTS743 as u32).collect();
        manager.assign(PhysicsStateDomain743::Path, &all).unwrap();
        let replacement = manager.assign(PhysicsStateDomain743::Path, &[1000]).unwrap();
        assert!(replacement[0].fresh);
        let active: Vec<u32> = (2..=32).collect();
        let retained = manager.assign(PhysicsStateDomain743::Path, &active).unwrap();
        assert!(retained.iter().all(|slot| !slot.fresh));
        assert!(manager.contains(PhysicsStateDomain743::Path, 1) == false);
    }

    #[test]
    fn rejects_zero_duplicate_and_oversized_batches() {
        let mut manager = PersistentPhysicsState743::default();
        assert!(manager.assign(PhysicsStateDomain743::Path, &[0]).is_err());
        assert!(manager.assign(PhysicsStateDomain743::Path, &[4, 4]).is_err());
        let too_many: Vec<u32> = (1..=33).collect();
        assert!(manager.assign(PhysicsStateDomain743::Path, &too_many).is_err());
    }

    #[test]
    fn invalidate_all_is_domain_scoped() {
        let mut manager = PersistentPhysicsState743::default();
        manager.assign(PhysicsStateDomain743::Connected, &[1, 2]).unwrap();
        manager.assign(PhysicsStateDomain743::Path, &[1, 2]).unwrap();
        manager.invalidate_all(PhysicsStateDomain743::Connected);
        assert!(!manager.contains(PhysicsStateDomain743::Connected, 1));
        assert!(manager.contains(PhysicsStateDomain743::Path, 1));
    }
}
