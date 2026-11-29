"""Conservative cleanup: preserve assets, save formats and fallback renderer."""
def patch(s):
    # Only deduplicate exact repeated 3D guide style blocks introduced by older patches.
    rules=[
        '#tackleGuideLayer{position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:1}',
        '#app:not(.tackle3dActive) #tackleGuideLayer,#app.magnetMode #tackleGuideLayer,#app.homeLandscape #tackleGuideLayer{visibility:hidden!important}',
        '#app:has(#intro:not([style*="display: none"])) #tackleGuideLayer,#app:has(#intro:not([style*="display: none"])) #tackle3dCanvas{visibility:hidden!important}'
    ]
    # Identical rules in the same final style block have the same effect when retaining the last.
    a=s.rfind('<style');b=s.rfind('</style>')
    if a>=0 and b>a:
        block=s[a:b]
        for rule in rules:
            while block.count(rule)>1:
                block=block.replace(rule,'',1)
        s=s[:a]+block+s[b:]
    return s
