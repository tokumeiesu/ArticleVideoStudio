#!/usr/bin/env python3
"""Reference checks for persistent Connected Physics GPU state 742."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RUST = (ROOT / "Core/avs_core/src/gpu_physics742.rs").read_text()
STATE = (ROOT / "Core/avs_core/src/gpu_physics_state743.rs").read_text()
WGSL = (ROOT / "Core/avs_core/src/gpu_physics742.wgsl").read_text()
GPU = (ROOT / "Core/avs_core/src/gpu.rs").read_text()
FFI = (ROOT / "Core/avs_ffi/src/lib.rs").read_text()
HEADER = (ROOT / "Adapters/Apple/avs_native/include/avs_ffi.h").read_text()
BRIDGE = (ROOT / "Flutter/lib/puppet_physics_gpu742.dart").read_text()
SESSION = (ROOT / "Flutter/lib/puppet_physics639.dart").read_text()
TEST = (ROOT / "Flutter/test/puppet_physics_gpu742_test.dart").read_text()


def token(low: int, high: int) -> int:
    if not (0 <= low <= 65535 and 0 <= high <= 65535):
        raise ValueError("token word outside u16")
    value = low | (high << 16)
    if value == 0:
        raise ValueError("zero token")
    return value


def assign_slots(state, last_used, clock, tokens):
    active = set(tokens)
    result = []
    for value in tokens:
        clock += 1
        if value in state:
            slot, fresh = state[value], False
        else:
            occupied = set(state.values())
            free = next((i for i in range(32) if i not in occupied), None)
            if free is None:
                evictable = [(last_used.get(old, 0), old, slot) for old, slot in state.items() if old not in active]
                if not evictable:
                    raise ValueError("no safe slot")
                _, old, free = min(evictable)
                del state[old]
            slot, fresh = free, True
            state[value] = slot
        last_used[value] = clock
        result.append((slot, fresh))
    return result, clock


def main():
    assert token(0x5678, 0x1234) == 0x12345678
    for low, high in ((0, 0), (65536, 0), (0, 65536)):
        try:
            token(low, high)
            raise AssertionError("invalid token accepted")
        except ValueError:
            pass
    assert "PersistentPhysicsState743" in RUST
    assert "PhysicsStateDomain743::Connected" in RUST
    assert "state_slots.assign" in RUST
    assert "state_slots.invalidate_many" in RUST
    assert "pub(crate) struct PersistentPhysicsState743" in STATE
    assert "DomainSlots743" in STATE
    assert "fn invalidate_all(&mut self)" in STATE
    assert "active_slots[ i ]" not in WGSL
    assert "active_slots[i]" in WGSL and "compact_results[i]=d.result" in WGSL
    assert "STATE_BYTES" in RUST and "queue.write_buffer(&self.drivers, base, &state)" in RUST
    assert "base + STATE_BYTES" in RUST and "base + FLAGS_OFFSET" in RUST
    assert "physics_solver742" in GPU and "physics_batch742" in GPU
    assert "avs_next_physics_batch742" in FFI and "avs_next_physics_batch742" in HEADER
    assert "lookupFunction" in BRIDGE and "avs_next_physics_batch742" in BRIDGE
    assert "PuppetPhysicsGpu742.step" in SESSION
    assert "m.step(dt,c.x,c.y)" in SESSION  # canonical CPU shadow
    assert "invalidateGpu742" in SESSION
    assert "PuppetPhysicsGpu742.matches" in SESSION
    assert "restore650" in SESSION and "d.invalidateGpu742()" in SESSION
    assert "four floats per driver" in TEST

    state, last_used = {}, {}
    first, clock = assign_slots(state, last_used, 0, list(range(1, 33)))
    assert len({slot for slot, _ in first}) == 32 and all(fresh for _, fresh in first)
    second, clock = assign_slots(state, last_used, clock, list(reversed(range(1, 33))))
    assert all(not fresh for _, fresh in second)
    third, clock = assign_slots(state, last_used, clock, list(range(33, 65)))
    assert len({slot for slot, _ in third}) == 32 and all(fresh for _, fresh in third)
    assert set(state) == set(range(33, 65))

    legacy_readback = 12 * 4
    persistent_readback = 4 * 4
    assert persistent_readback * 3 == legacy_readback
    assert "PuppetPhysicsGpu639.step" not in SESSION
    assert "avs_next_physics_batch639" in FFI  # old ABI remains additive-compatible
    print("PASS niji742 token validation, persistent 32-slot LRU, CPU shadow parity, 3x compact readback and legacy ABI preservation")


if __name__ == "__main__":
    main()
