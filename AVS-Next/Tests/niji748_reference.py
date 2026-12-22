#!/usr/bin/env python3
"""Independent reference checks for Niji 00.748 simultaneous multi-edge subdivision."""
from collections import Counter
from itertools import combinations


def edge_key(a, b):
    return (a, b) if a < b else (b, a)


def selected_edges(indices, selected):
    edges = set()
    for i in range(0, len(indices), 3):
        a, b, c = indices[i:i + 3]
        if len({a, b, c}) != 3:
            continue
        for u, v in ((a, b), (b, c), (c, a)):
            if u in selected and v in selected:
                edges.add(edge_key(u, v))
    return sorted(edges)


def subdivide(vertices, uvs, indices, chosen_edges):
    chosen = set(chosen_edges)
    midpoint = {}
    out_vertices = list(vertices)
    out_uvs = list(uvs)
    for u, v in sorted(chosen):
        midpoint[(u, v)] = len(out_vertices) // 2
        out_vertices.extend(((vertices[2*u] + vertices[2*v]) * .5,
                             (vertices[2*u+1] + vertices[2*v+1]) * .5))
        out_uvs.extend(((uvs[2*u] + uvs[2*v]) * .5,
                        (uvs[2*u+1] + uvs[2*v+1]) * .5))

    def mid(a, b):
        return midpoint.get(edge_key(a, b))

    out = []
    added = 0
    for i in range(0, len(indices), 3):
        a, b, c = indices[i:i+3]
        ab, bc, ca = mid(a,b), mid(b,c), mid(c,a)
        count = sum(x is not None for x in (ab,bc,ca))
        added += count
        if count == 0:
            out.extend((a,b,c))
        elif count == 1:
            if ab is not None:
                out.extend((a,ab,c, ab,b,c))
            elif bc is not None:
                out.extend((b,bc,a, bc,c,a))
            else:
                out.extend((c,ca,b, ca,a,b))
        elif count == 2:
            if ab is not None and bc is not None:
                out.extend((a,ab,c, ab,b,bc, ab,bc,c))
            elif bc is not None and ca is not None:
                out.extend((b,bc,a, bc,c,ca, bc,ca,a))
            else:
                out.extend((c,ca,b, ca,a,ab, ca,ab,b))
        else:
            out.extend((a,ab,ca, ab,b,bc, ca,bc,c, ab,bc,ca))
    return out_vertices, out_uvs, out, midpoint, added


def signed_area(vertices, tri):
    a, b, c = tri
    return ((vertices[2*b] - vertices[2*a]) * (vertices[2*c+1] - vertices[2*a+1]) -
            (vertices[2*b+1] - vertices[2*a+1]) * (vertices[2*c] - vertices[2*a])) * .5


def area_sum(vertices, indices):
    return sum(signed_area(vertices, indices[i:i+3]) for i in range(0, len(indices), 3))


def main():
    # Exercise every non-empty edge mask on a positively wound triangle.
    base_v = [0., 0., 10., 0., 0., 10.]
    base_uv = [0., 0., 1., 0., 0., 1.]
    base_i = [0, 1, 2]
    triangle_edges = {(0,1), (1,2), (0,2)}
    for count in (1, 2, 3):
        for chosen in combinations(sorted(triangle_edges), count):
            v, uv, idx, mids, added = subdivide(base_v, base_uv, base_i, chosen)
            assert len(mids) == count and added == count
            assert len(idx) // 3 == 1 + count
            assert abs(area_sum(v, idx) - 50.) < 1e-8
            assert all(signed_area(v, idx[i:i+3]) > 0 for i in range(0, len(idx), 3))
            assert len(uv) == len(v)

    # Three edges in a triangle: shared midpoints, no duplicated edge vertices.
    v, uv, idx, mids, added = subdivide(base_v, base_uv, base_i, triangle_edges)
    assert sorted(mids.values()) == [3, 4, 5]
    assert len(idx) // 3 == 4 and added == 3

    # Two disconnected selected edges in one transaction.
    v = [0.,0.,10.,0.,0.,10.,20.,0.,30.,0.,20.,10.]
    uv = [0.,0.,1.,0.,0.,1.,2.,0.,3.,0.,2.,1.]
    idx = [0,1,2,3,4,5]
    edges = selected_edges(idx, {0,1,3,4})
    assert edges == [(0,1),(3,4)]
    v, uv, idx, mids, added = subdivide(v, uv, idx, edges)
    assert len(mids) == 2 and len(idx) // 3 == 4 and added == 2

    # The same shared edge is represented once even though two faces use it.
    idx = [0,1,2,2,1,3]
    edges = selected_edges(idx, {0,1,2})
    assert Counter(edges)[(1,2)] == 1
    v = [0.,0.,10.,0.,0.,10.,10.,10.]
    uv = [0.,0.,1.,0.,0.,1.,1.,1.]
    v, uv, out, mids, added = subdivide(v, uv, idx, edges)
    shared = mids[(1,2)]
    assert out.count(shared) >= 4 and len(out) // 3 == 6 and added == 4
    print('[PASS] Niji 00.748 selected-edge batching, shared midpoint identity, all edge masks, winding, area and UV count')


if __name__ == '__main__':
    main()
