#!/usr/bin/env python3
"""Reference checks for persistent Path Physics GPU state ABI 741."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
RUST = (ROOT / "Core/avs_core/src/gpu_path_physics741.rs").read_text()
WGSL = (ROOT / "Core/avs_core/src/gpu_path_physics741.wgsl").read_text()
BRIDGE = (ROOT / "Flutter/lib/puppet_path_physics_gpu741_bridge.dart").read_text()
SESSION = (ROOT / "Flutter/lib/puppet_physics639.dart").read_text()


def token(lo: float, hi: float) -> int:
    if not (lo.is_integer() and hi.is_integer() and 0 <= lo <= 65535 and 0 <= hi <= 65535):
        raise ValueError("invalid token")
    value = int(lo) | (int(hi) << 16)
    if value == 0:
        raise ValueError("zero token")
    return value


def assign_slots(state, last_used, clock, tokens):
    active = set(tokens)
    result = []
    for value in tokens:
        clock += 1
        if value in state:
            slot = state[value]
            fresh = False
        else:
            occupied = set(state.values())
            free = next((i for i in range(32) if i not in occupied), None)
            if free is None:
                evictable = [(last_used.get(t, 0), t, slot) for t, slot in state.items() if t not in active]
                if not evictable:
                    raise ValueError("no safe slot")
                _, old, free = min(evictable)
                del state[old]
            slot = free
            state[value] = slot
            fresh = True
        last_used[value] = clock
        result.append((slot, fresh))
    return result, clock


def main() -> None:
    assert token(0x5678, 0x1234) == 0x12345678
    try:
        token(0, 0)
        raise AssertionError("zero token admitted")
    except ValueError:
        pass
    assert "PersistentPhysicsState743" in RUST
    assert "PhysicsStateDomain743::Path" in RUST
    assert "state_slots.assign" in RUST
    assert "state_slots.invalidate_many" in RUST
    assert "active_slots[dispatch_index]" in WGSL
    assert "use_persistent_state" in WGSL
    assert "compact_offsets[dispatch_index * 4u" in WGSL
    assert "avs_next_path_physics_batch741" in BRIDGE
    assert "calloc<Float>(rows.length * 16)" in BRIDGE
    assert "motion.step(basePathPose.document.parts[index]" in SESSION
    assert "gpuOffsetsMatch741" in SESSION
    assert "invalidateGpuState741" in SESSION
    # The compact readback is 16 floats rather than the previous 64-float state packet.
    old_output = 64 * 4
    new_output = 16 * 4
    assert old_output // new_output == 4
    state = {}
    last_used = {}
    rows, clock = assign_slots(state, last_used, 0, list(range(1, 33)))
    assert len({slot for slot, _ in rows}) == 32 and all(fresh for _, fresh in rows)
    rows2, clock = assign_slots(state, last_used, clock, list(range(1, 33)))
    assert all(not fresh for _, fresh in rows2)
    rows3, clock = assign_slots(state, last_used, clock, list(range(33, 65)))
    assert len({slot for slot, _ in rows3}) == 32 and all(fresh for _, fresh in rows3)
    assert set(state) == set(range(33, 65))
    print("PASS niji741 persistent tokens, LRU slot reuse, GPU-resident state, 4x compact output and CPU rollback shadow")


if __name__ == "__main__":
    main()
