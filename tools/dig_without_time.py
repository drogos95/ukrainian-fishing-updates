"""Digging worms no longer skips game time or consumes permit validity."""
def patch(s):
    old="achAdd('worms',5);advanceGameTime(15);notice='Накопано хробаків:"
    new="achAdd('worms',5);notice='Накопано хробаків:"
    assert s.count(old)==1
    s=s.replace(old,new,1)
    old='Накопати хробаків: 5 штук, 15 ігрових хвилин'
    assert s.count(old)==1
    return s.replace(old,'Накопати хробаків: 5 штук',1)
