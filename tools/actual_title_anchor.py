"""Measure the actual two-line home title, not the menu card underneath."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,(old,s.count(old))
        s=s.replace(old,new,1)
    old=r"""const title=[...intro.querySelectorAll('h1,h2,div,span')].find(e=>
        e.textContent.replace(/\s+/g,' ').trim()==='Українська риболовля'&&e.getBoundingClientRect().height>0);
      const fallback=intro.querySelector('.homeCard');
      const boundary=(title||fallback)?.getBoundingClientRect().top;"""
    new=r"""// The visual title contains a line break. textContent can join both words.
      // Do not fall back to the menu card: it is BELOW the two-line title.
      const normalized=t=>t.replace(/[\s\u200b\u00ad]+/gu,'').toLocaleLowerCase('uk');
      const target='українськариболовля';
      const matches=[...intro.querySelectorAll('*')].filter(e=>
        !['SCRIPT','STYLE','TEMPLATE'].includes(e.tagName)&&
        normalized(e.textContent)===target&&e.getClientRects().length&&
        getComputedStyle(e).visibility!=='hidden'&&e.getBoundingClientRect().height>0);
      const title=matches.find(e=>!matches.some(other=>other!==e&&e.contains(other)));
      let boundary;
      if(title){
        const range=document.createRange();range.selectNodeContents(title);
        const rects=[...range.getClientRects()].filter(r=>r.width>0&&r.height>0);
        if(rects.length)boundary=Math.min(...rects.map(r=>r.top));
        else boundary=title.getBoundingClientRect().top;
        title.setAttribute('data-update-title-anchor','true');
      }
      // If the title cannot be measured, retain the safe top position instead
      // of overlapping the title by anchoring against a lower element."""
    edit(old,new)
    return s
