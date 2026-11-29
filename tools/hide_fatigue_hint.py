"""Hide fish fatigue guidance in both notice and bite HUD when hints are disabled."""
def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1, ('fatigue hint anchor',a,s.count(a))
        s=s.replace(a,b,1)
    edit("['Риба втомилась. Підтягуй до берега!','Риба втомилась.'],","['Риба втомилась. Підтягуй до берега!',''],\n ['Риба втомилась.',''],\n ['Риба втомилася.',''],\n ['Риба втомилася. Підтягуй до берега!',''],")
    edit(":(biting?(spinning()?'УДАР!':'КЛЮЄ!'):fighting&&energy<=0?'Риба втомилась.':'');",":(biting?(spinning()?'УДАР!':'КЛЮЄ!'):'');")
    return s
