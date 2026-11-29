"""Normalize the nine long float/feeder visual lengths, preserving every other byte of the engine."""
from pathlib import Path
def patch(s):
    a=s.index('/* Approved tackle_smooth.html 3D model and materials; game integration. */')
    b=s.index('const Tackle3D=(()=>{',a)
    old=s[a:b].rstrip()
    changes=[["['Flagman Start','5c5b48',3.1,.012,1]","['Flagman Start','5c5b48',2.45,.012,1]"],["['Salmo Classic','2c7354',3.3,.013,1]","['Salmo Classic','2c7354',2.58,.013,1]"],["['Mikado River','8c282d',3.6,.014,1]","['Mikado River','8c282d',2.78,.014,1]"],["['Shimano Carp','78602e',3.7,.015,1]","['Shimano Carp','78602e',2.85,.015,1]"],["['Daiwa Sea','164d86',3.8,.018,2]","['Daiwa Sea','164d86',2.92,.018,2]"],["['Picker 2,7 м','455442',2.7,.012,1]","['Picker 2,7 м','455442',2.50,.012,1]"],["['Medium Feeder 3,6 м','2c424f',3.6,.014,1]","['Medium Feeder 3,6 м','2c424f',2.95,.014,1]"],["['Heavy Feeder 3,9 м','47484c',3.9,.016,2]","['Heavy Feeder 3,9 м','47484c',3.15,.016,2]"],["['Extra Heavy 4,2 м','344557',4.2,.019,2]","['Extra Heavy 4,2 м','344557',3.35,.019,2]"]]
    for anchor,target in changes:
        assert old.count(anchor)==1, anchor
        old=old.replace(anchor,target)
    engine=(Path(__file__).parent/'tackle_3d_engine.js').read_text()
    assert old==engine.rstrip(), 'Unexpected changes outside approved model lengths'
    return s[:a]+engine.rstrip()+'\n\n'+s[b:]
