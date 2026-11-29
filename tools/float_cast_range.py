"""Widen float fishing towards the far bank, retaining the water mask and a proportional buffer."""
def patch(s):
    old='return ny+1e-6>=far+Math.min(.14,(near-far)*.24);'
    assert s.count(old)==1
    return s.replace(old,'// Float cast range v2: half the previous far-bank reserve.\n return ny+1e-6>=far+Math.min(.07,(near-far)*.12);',1)
