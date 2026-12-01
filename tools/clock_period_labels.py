"""Separate the civil clock label from physical lighting and fishing phases."""
def patch(s):
    anchor='function applyLighting(){'
    assert s.count(anchor)==1
    s=s.replace(anchor,"""// Clock period labels: conventional in-game display, independent of sun and fish.
function clockPeriod(min){
  const t=((min%1440)+1440)%1440;
  return t<240?'Ніч':t<360?'Світанок':t<720?'Ранок':t<1080?'День':'Вечір';
}
"""+anchor,1)
    d=chr(36)
    old=d+'{applyLighting()} · '+d+'{applyWeather()}'
    new=d+'{(applyLighting(),clockPeriod(s.minutes))} · '+d+'{applyWeather()}'
    assert s.count(old)==1
    s=s.replace(old,new,1)
    print('CLOCK_PERIOD_LABELS: civil labels only, lightState and its achievement consumers unchanged')
    return s
