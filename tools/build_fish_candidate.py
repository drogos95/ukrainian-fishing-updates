import base64,hashlib,json,re,subprocess,tempfile,io
from pathlib import Path
from PIL import Image
envelope=json.loads(Path('update.json').read_text())
payload=base64.b64decode(envelope['payload'],validate=True)
m=json.loads(payload)
base=m['version']
assert re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+',base)
public=Path('tools/update-public-key.b64').read_text().strip()
with tempfile.TemporaryDirectory() as d:
    p=Path(d)
    (p/'pub').write_bytes(base64.b64decode(public,validate=True))
    (p/'payload').write_bytes(payload)
    (p/'sig').write_bytes(base64.b64decode(envelope['signature'],validate=True))
    subprocess.run(['openssl','dgst','-sha256','-verify',str(p/'pub'),'-keyform','DER','-signature',str(p/'sig'),str(p/'payload')],check=True)
raw=Path('game-'+base+'.html').read_bytes()
assert hashlib.sha256(raw).hexdigest()==m['sha256']
pending=[]
for f in sorted(Path('.').glob('fish-hd-*.json')):
    d=json.loads(f.read_bytes())
    if d.get('base_version')==base:
        pending.append((f,d))
for f in sorted(Path('.').glob('gameplay-*.json')):
    d=json.loads(f.read_bytes())
    if d.get('base_version')==base:
        pending.append((f,d))
assert len(pending)==1,'Expected exactly one pending package for current baseline'
f,request=pending[0]
target=request['version']
assert re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+',target)
assert tuple(map(int,target.split('.')))>tuple(map(int,base.split('.')))
gameplay=f.name=='gameplay-'+target+'.json'
assert gameplay or f.name=='fish-hd-'+target+'.json'
if gameplay:
    assert set(request) in ({'base_version','version','feature'},{'base_version','version','feature','lab_required'})
    assert type(request.get('lab_required',False)) is bool
    assert request['feature'] in ('bulk_equipment_resale','compact_resale_ui','polish_performance','clean_menu_background','unified_menu_style','equipment_cleanup','water_animation_clarity','water_animation_visible','restore_natural_animation','directional_current_foreground','continuous_river_flow','keepnet_shop_optimization','hide_starter_shop_gear','selective_starter_recovery_back','ornament_glass_menus','polished_kit_requirements','kit_cards_v2','frame_pacing_audit','dig_without_time','starter_spinning_reel','tackle_scale_clearance','tackle_right_cleanup','full_revision','tackle_proportions','reel_visual_scale','starter_reel_ratio','compact_starter_rod','unified_rod_proportions','float_visual_audit','starter_line_physics','starter_line_visibility','natural_line_dynamics','guide_line_visibility','unified_line_render','ring_line_kinematics','ring_phase_alignment','ring_gravity_clearance','taut_guide_line','all_tackle_line_physics','runtime_revision_v2','feeder_flight_visuals','ios_touch_guard','clean_grid_tackle_touch','uniform_clear_glass','clear_update_dialog','menu_readability_audit','anchor_update_title','actual_title_anchor','reel_roller_contact','cross_platform_audit','mobile_feedback','reel_overlay_cleanup','reel_line_occlusion','shore_profile_contrast','clear_glass_otter','grouped_keepnet','maintenance_041','global_hints','night_trophy_sales','float_cast_range','hide_fatigue_hint','moonlit_night','soft_moonlight','blue_night_grade','ros_night_masks','seamless_night_masks','layered_rain','fine_rain_night_tackle','rain_wind_alignment','calm_water_coverage','living_nature','terminal_models_25d','order_ready_hints','session_maintenance','lab_r247_promotion','clipboard_save_export','compact_save_recovery')
s=raw.decode()
source_version=base
anchor='const embeddedPhotoPack='
assert s.count(anchor+'{')==1
start=s.index(anchor+'{')+len(anchor)
pack,used=json.JSONDecoder().raw_decode(s[start:])
keys={k for k in pack if re.fullmatch(r'f\d+',k)}
assert keys=={f'f{i}' for i in range(103)}
expected=set()
for a in request.get('assets',[]):
    k=a['key']
    assert k in keys and k not in expected
    expected.add(k)
    assert (a['w'],a['h'])==(1280,960)
    for field,size in [('src',(1280,960)),('thumb',(240,180))]:
        prefix='data:image/webp;base64,'
        assert a[field].startswith(prefix)
        im=Image.open(io.BytesIO(base64.b64decode(a[field][len(prefix):],validate=True)))
        assert im.format=='WEBP' and im.mode=='RGBA' and im.size==size,k
        alpha=im.getchannel('A')
        assert alpha.getextrema()==(0,255),k
        box=alpha.getbbox()
        assert box[0]>0 and box[1]>0 and box[2]<im.width and box[3]<im.height,k
        assert alpha.histogram()[0]>.25*im.width*im.height,k
    pack[k]={field:a[field] for field in ('key','src','thumb','w','h','credit')}
assert expected or gameplay
assert len({pack[k]['src'] for k in keys})==103
assert len({pack[k]['thumb'] for k in keys})==103
hd=sum(Image.open(io.BytesIO(base64.b64decode(pack[k]['src'].split(',',1)[1]))).size==(1280,960) for k in keys)
if expected:
    s=s[:start]+json.dumps(pack,ensure_ascii=False,separators=(',',':'))+s[start+used:]
s,n=re.subn(r'(?<![A-Za-z0-9.])'+re.escape(source_version)+r'(?![A-Za-z0-9.])',target,s)
assert n>0
from add_equipment_resale import patch
s=patch(s) if 'function resaleEntry(' not in s else s
if gameplay and request['feature']=='bulk_equipment_resale':
    from add_bulk_resale import patch as bulk_patch
    s=bulk_patch(s)
if gameplay and request['feature']=='compact_resale_ui':
    from compact_resale_ui import patch as ui_patch
    s=ui_patch(s)
if gameplay and request['feature']=='polish_performance':
    from polish_performance import patch as perf_patch
    s=perf_patch(s)
if gameplay and request['feature']=='clean_menu_background':
    from clean_menu_background import patch as menu_patch
    s=menu_patch(s)
if gameplay and request['feature']=='unified_menu_style':
    from unified_menu_style import patch as unified_patch
    s=unified_patch(s)
if gameplay and request['feature']=='equipment_cleanup':
    from equipment_cleanup import patch as cleanup_patch
    s=cleanup_patch(s)
if gameplay and request['feature']=='water_animation_clarity':
    from water_animation_clarity import patch as water_patch
    s=water_patch(s)
if gameplay and request['feature']=='water_animation_visible':
    from water_animation_visible import patch as visible_patch
    s=visible_patch(s)
if gameplay and request['feature']=='restore_natural_animation':
    from restore_natural_animation import patch as natural_patch
    s=natural_patch(s)
if gameplay and request['feature']=='directional_current_foreground':
    from directional_current_foreground import patch as current_patch
    s=current_patch(s)
if gameplay and request['feature']=='continuous_river_flow':
    from continuous_river_flow import patch as continuous_patch
    s=continuous_patch(s)
if gameplay and request['feature']=='keepnet_shop_optimization':
    from keepnet_shop_optimization import patch as keepnet_patch
    s=keepnet_patch(s)
if gameplay and request['feature']=='hide_starter_shop_gear':
    from hide_starter_shop_gear import patch as starter_patch
    s=starter_patch(s)
if gameplay and request['feature']=='selective_starter_recovery_back':
    from selective_starter_recovery_back import patch as recovery_patch
    s=recovery_patch(s)
if gameplay and request['feature']=='ornament_glass_menus':
    from ornament_glass_menus import patch as ornament_patch
    s=ornament_patch(s)
if gameplay and request['feature']=='polished_kit_requirements':
    from polished_kit_requirements import patch as kit_patch
    s=kit_patch(s)
if gameplay and request['feature']=='kit_cards_v2':
    from kit_cards_v2 import patch as kit_v2_patch
    s=kit_v2_patch(s)
if gameplay and request['feature']=='frame_pacing_audit':
    from frame_pacing_audit import patch as frame_patch
    s=frame_patch(s)
if gameplay and request['feature']=='dig_without_time':
    from dig_without_time import patch as dig_patch
    s=dig_patch(s)
if gameplay and request['feature']=='starter_spinning_reel':
    from starter_spinning_reel import patch as reel_patch
    s=reel_patch(s)
    from integrate_tackle_3d import patch as tackle_patch
    s=tackle_patch(s)
if gameplay and request['feature']=='tackle_scale_clearance':
    from tackle_scale_clearance import patch as tackle_clearance_patch
    s=tackle_clearance_patch(s)
if gameplay and request['feature']=='tackle_right_cleanup':
    from tackle_scale_clearance import patch as tackle_patch
    from tackle_right_cleanup import patch as cleanup_patch
    s=cleanup_patch(tackle_patch(s))
if gameplay and request['feature']=='full_revision':
    from full_revision import patch as revision_patch
    s=revision_patch(s)
if gameplay and request['feature']=='tackle_proportions':
    from tackle_proportions import patch as proportions_patch
    s=proportions_patch(s)
if gameplay and request['feature']=='reel_visual_scale':
    from reel_visual_scale import patch as reel_scale_patch
    s=reel_scale_patch(s)
if gameplay and request['feature']=='starter_reel_ratio':
    from starter_reel_ratio import patch as starter_ratio_patch
    s=starter_ratio_patch(s)
if gameplay and request['feature']=='compact_starter_rod':
    from compact_starter_rod import patch as compact_rod_patch
    s=compact_rod_patch(s)
if gameplay and request['feature']=='unified_rod_proportions':
    from unified_rod_proportions import patch as unified_rod_patch
    s=unified_rod_patch(s)
if gameplay and request['feature']=='float_visual_audit':
    from float_visual_audit import patch as float_patch
    s=float_patch(s)
if gameplay and request['feature']=='starter_line_physics':
    from starter_line_physics import patch as starter_physics_patch
    s=starter_physics_patch(s)
if gameplay and request['feature']=='starter_line_visibility':
    from starter_line_visibility import patch as line_visibility_patch
    s=line_visibility_patch(s)
if gameplay and request['feature']=='natural_line_dynamics':
    from natural_line_dynamics import patch as natural_line_patch
    s=natural_line_patch(s)
if gameplay and request['feature']=='guide_line_visibility':
    from guide_line_visibility import patch as guide_line_patch
    s=guide_line_patch(s)
if gameplay and request['feature']=='unified_line_render':
    from unified_line_render import patch as unified_line_patch
    s=unified_line_patch(s)
if gameplay and request['feature']=='ring_line_kinematics':
    from ring_line_kinematics import patch as ring_line_patch
    s=ring_line_patch(s)
if gameplay and request['feature']=='ring_phase_alignment':
    from ring_phase_alignment import patch as ring_phase_patch
    s=ring_phase_patch(s)
if gameplay and request['feature']=='ring_gravity_clearance':
    from ring_gravity_clearance import patch as ring_gravity_patch
    s=ring_gravity_patch(s)
if gameplay and request['feature']=='taut_guide_line':
    from taut_guide_line import patch as taut_guide_patch
    s=taut_guide_patch(s)
if gameplay and request['feature']=='all_tackle_line_physics':
    from all_tackle_line_physics import patch as all_tackle_patch
    s=all_tackle_patch(s)
if gameplay and request['feature']=='runtime_revision_v2':
    from runtime_revision_v2 import patch as runtime_patch
    s=runtime_patch(s)
if gameplay and request['feature']=='feeder_flight_visuals':
    from feeder_flight_visuals import patch as feeder_flight_patch
    s=feeder_flight_patch(s)
if gameplay and request['feature']=='ios_touch_guard':
    from ios_touch_guard import patch as ios_touch_patch
    s=ios_touch_patch(s)
if gameplay and request['feature']=='clean_grid_tackle_touch':
    from clean_grid_tackle_touch import patch as clean_grid_tackle_patch
    s=clean_grid_tackle_patch(s)
if gameplay and request['feature']=='uniform_clear_glass':
    from uniform_clear_glass import patch as glass_patch
    s=glass_patch(s)
if gameplay and request['feature']=='clear_update_dialog':
    from clear_update_dialog import patch as update_glass_patch
    s=update_glass_patch(s)
if gameplay and request['feature']=='menu_readability_audit':
    from menu_readability_audit import patch as readability_patch
    s=readability_patch(s)
if gameplay and request['feature']=='anchor_update_title':
    from anchor_update_title import patch as anchor_patch
    s=anchor_patch(s)
if gameplay and request['feature']=='actual_title_anchor':
    from actual_title_anchor import patch as actual_title_patch
    s=actual_title_patch(s)
if gameplay and request['feature']=='reel_roller_contact':
    from reel_roller_contact import patch as roller_patch
    s=roller_patch(s)
if gameplay and request['feature']=='cross_platform_audit':
    from cross_platform_audit import patch as audit_patch
    s=audit_patch(s)
if gameplay and request['feature']=='mobile_feedback':
    from mobile_feedback import patch as feedback_patch
    s=feedback_patch(s)
if gameplay and request['feature']=='reel_overlay_cleanup':
    from reel_overlay_cleanup import patch as cleanup_patch
    s=cleanup_patch(s)
if gameplay and request['feature']=='reel_line_occlusion':
    from reel_line_occlusion import patch as occlusion_patch
    s=occlusion_patch(s)
if gameplay and request['feature']=='shore_profile_contrast':
    from shore_profile_contrast import patch as shore_patch
    s=shore_patch(s)
if gameplay and request['feature']=='clear_glass_otter':
    from clear_glass_otter import patch as glass_otter_patch
    s=glass_otter_patch(s)
if gameplay and request['feature']=='grouped_keepnet':
    from grouped_keepnet import patch as keepnet_group_patch
    s=keepnet_group_patch(s)
if gameplay and request['feature']=='maintenance_041':
    from maintenance_041 import patch as maintenance_patch
    s=maintenance_patch(s)
if gameplay and request['feature']=='global_hints':
    from global_hints import patch as hints_patch
    s=hints_patch(s)
if gameplay and request['feature']=='night_trophy_sales':
    from night_trophy_sales import patch as night_trophy_patch
    s=night_trophy_patch(s)
if gameplay and request['feature']=='float_cast_range':
    from float_cast_range import patch as cast_range_patch
    s=cast_range_patch(s)
if gameplay and request['feature']=='hide_fatigue_hint':
    from hide_fatigue_hint import patch as fatigue_patch
    s=fatigue_patch(s)
if gameplay and request['feature']=='moonlit_night':
    from moonlit_night import patch as moonlit_patch
    s=moonlit_patch(s,pack)
if gameplay and request['feature']=='soft_moonlight':
    from soft_moonlight import patch as soft_moonlight_patch
    s=soft_moonlight_patch(s,pack)
if gameplay and request['feature']=='blue_night_grade':
    from blue_night_grade import patch as blue_night_patch
    s=blue_night_patch(s)
if gameplay and request['feature']=='ros_night_masks':
    from ros_night_masks import patch as ros_night_patch
    s=ros_night_patch(s,pack)
if gameplay and request['feature']=='seamless_night_masks':
    from seamless_night_masks import patch as seamless_night_patch
    s=seamless_night_patch(s,pack)
if gameplay and request['feature']=='layered_rain':
    from layered_rain import patch as rain_patch
    s=rain_patch(s)
if gameplay and request['feature']=='fine_rain_night_tackle':
    from fine_rain_night_tackle import patch as fine_rain_patch
    s=fine_rain_patch(s)
if gameplay and request['feature']=='rain_wind_alignment':
    from rain_wind_alignment import patch as wind_patch
    s=wind_patch(s)
if gameplay and request['feature']=='calm_water_coverage':
    from calm_water_coverage import patch as calm_patch
    s=calm_patch(s)
if gameplay and request['feature']=='living_nature':
    from living_nature import patch as nature_patch
    s=nature_patch(s)
if gameplay and request['feature']=='terminal_models_25d':
    from terminal_models_25d import patch as terminal_patch
    s=terminal_patch(s,pack)
if gameplay and request['feature']=='order_ready_hints':
    from order_ready_hints import patch as orders_patch
    from tracked_order_hud import patch as track_patch
    s=track_patch(orders_patch(s))
if gameplay and request['feature']=='session_maintenance':
    from session_maintenance import patch as session_patch
    s=session_patch(s)
if gameplay and request['feature']=='lab_r247_promotion':
    lab=Path('/tmp/lab-r247.html').read_bytes()
    assert hashlib.sha256(lab).hexdigest()=='b5d7235bc8f5105328a31f135effe91bad9ea1bf290703676dc0f22a9ff4ec21'
    candidate=lab.decode()
    # r237 replaced the full beach photo but retained old metadata.
    # Correct only the actual dimensions, not pixels or cast polygons.
    pos=candidate.index('const embeddedPhotoPack=')+len('const embeddedPhotoPack=')
    lab_pack,used=json.JSONDecoder().raw_decode(candidate[pos:])
    entry=lab_pack['l4']
    with Image.open(io.BytesIO(base64.b64decode(entry['src'].split(',',1)[1],validate=True))) as im:
        actual=im.size
    old=(entry['w'],entry['h'])
    assert abs(actual[0]/actual[1]-old[0]/old[1])<.012,(old,actual)
    entry['w'],entry['h']=actual
    candidate=candidate[:pos]+json.dumps(lab_pack,ensure_ascii=False,separators=(',',':'))+candidate[pos+used:]
    print('Beach metadata corrected:',old,actual)
    # Preserve production storage identifiers; no lab isolation flag is enabled.
    for key in ('SAVE_KEY','MANUAL_SAVE_KEY','LEGACY_SAVE_KEYS'):
        pattern=r'\b'+key+r'\s*=\s*([^;\n]+)'
        before=re.search(pattern,raw.decode())
        after=re.search(pattern,candidate)
        assert before and after and before.group(1)==after.group(1),key
    assert not re.search(r'(?:window\.)?__fishingLabIsolated\s*=\s*true\b',candidate)
    s=re.sub(r'(?<![A-Za-z0-9.])'+re.escape(base)+r'(?![A-Za-z0-9.])',target,candidate)
    s,n=re.subn(r'<title>[^<]*</title>', '<title>Українська риболовля — '+target+'</title>',s,count=1)
    assert n==1
    print('Pinned laboratory promotion; production storage identifiers retained')
if gameplay and request['feature']=='clipboard_save_export':
    anchor=r"b\(\s*['\"]Завантажити['\"]\s*,\s*['\"]manualAutoLoad\(\)['\"]\s*,\s*manualSaveBusy\s*\)"
    s,n=re.subn(anchor,lambda m:m.group(0)+"}"+chr(36)+"{b('Копіювати збереження','showClipboardSaveExport()',manualSaveBusy)",s)
    assert n==1, 'Expected exactly one original save menu anchor'
    script=r"""<script>
function showClipboardSaveExport(){
    if(document.getElementById('clipboardSaveExport'))return;
    let raw;
    try{raw=JSON.stringify(s);const v=JSON.parse(raw);if(!v||typeof v.money!=='number'||!v.items||!v.owned)throw Error('Неповний прогрес');}
    catch(e){alert('Не вдалося підготувати прогрес: '+e.message);return;}
    const box=document.createElement('div');box.id='clipboardSaveExport';
    box.style.cssText='position:fixed;inset:0;z-index:2147483647;display:flex;align-items:center;justify-content:center;padding:16px;background:rgba(0,0,0,.75);box-sizing:border-box';
    const inner=document.createElement('div');inner.style.cssText='width:100%;max-width:480px;background:#294c38;color:white;padding:16px;border:1px solid #b9aa71;border-radius:16px;box-sizing:border-box';
    const label=document.createElement('p');label.textContent='Збереження для перенесення у Godot. Скопіюй увесь JSON.';
    const field=document.createElement('textarea');field.id='clipboardSaveText';field.value=raw;field.readOnly=true;field.style.cssText='width:100%;height:140px;font-size:16px;box-sizing:border-box';
    const status=document.createElement('p');status.setAttribute('role','status');
    const copy=document.createElement('button');copy.type='button';copy.textContent='Копіювати JSON';
    const close=document.createElement('button');close.type='button';close.id='clipboardSaveClose';close.textContent='Закрити';
    copy.onclick=async()=>{try{if(navigator.clipboard&&navigator.clipboard.writeText){await navigator.clipboard.writeText(raw);status.textContent='JSON скопійовано.';return;}}catch(e){}
        field.focus();field.select();field.setSelectionRange(0,raw.length);
        let ok=false;try{ok=document.execCommand('copy')}catch(e){}
        status.textContent=ok?'JSON скопійовано.':'Натисни й утримуй текст, обери «Виділити все» та «Копіювати».';
    };
    close.onclick=()=>box.remove();
    for(const el of [label,field,copy,close,status])inner.appendChild(el);
    box.appendChild(inner);document.body.appendChild(box);
}
</script>"""
    assert s.count('</body>')==1
    s=s.replace('</body>',script+'</body>')
if gameplay and request['feature']=='compact_save_recovery':
    # Keep all 0.42.9 game logic, save keys, masks and dimensions. Reduce only
    # embedded photographic asset encoding sizes to fit the old Android shell.
    s=re.sub(r'BETA\s+0\.42\.\d+',target,s)
    ceiling=49*1024*1024
    original=s
    pattern=re.compile(r'data:image/(webp|jpeg);base64,([A-Za-z0-9+/=]{12000,})')
    matches=sorted(pattern.finditer(original),key=lambda m:len(m.group(0)),reverse=True)
    replacements={}
    size=len(original.encode())
    for quality in (76,68,60,52,44,36):
        for m in matches:
            if size<=ceiling:break
            old=m.group(0)
            current=replacements.get(old,old)
            with Image.open(io.BytesIO(base64.b64decode(m.group(2),validate=True))) as im:
                im.load()
                if im.width<160 or im.height<120:continue
                # Preserve transparent artwork alpha exactly, and do not
                # modify grayscale masks or indexed images.
                if im.mode not in ('RGB','RGBA'):continue
                buffer=io.BytesIO()
                if m.group(1)=='webp':
                    im.save(buffer,format='WEBP',quality=quality,method=4,exact=True,alpha_quality=100)
                else:
                    if im.mode!='RGB':continue
                    im.save(buffer,format='JPEG',quality=quality,optimize=True)
                encoded=buffer.getvalue()
                with Image.open(io.BytesIO(encoded)) as check:
                    assert check.size==im.size
                    if im.mode=='RGBA':
                        assert check.convert('RGBA').getchannel('A').tobytes()==im.getchannel('A').tobytes()
            new='data:image/'+m.group(1)+';base64,'+base64.b64encode(encoded).decode('ascii')
            if len(new)<len(current):
                size-= (len(current)-len(new))*original.count(old)
                replacements[old]=new
        print('Compression pass',quality,'estimated bytes',size,'images',len(replacements),flush=True)
        if size<=ceiling:break
    s=pattern.sub(lambda m:replacements.get(m.group(0),m.group(0)),original)
    assert 'function showClipboardSaveExport()' in s
    print('Android update payload bytes:',len(s.encode()),'optimized images:',len(replacements),flush=True)
    assert len(s.encode())<=ceiling,'Android legacy updater limit exceeded'
out=Path('/tmp/fish-candidate');out.mkdir()
(out/'game.html').write_bytes(s.encode())
(out/'report.json').write_text(json.dumps(dict(base=base,target=target,hd=hd,ids=sorted(int(k[1:]) for k in expected),package=f.name,lab_required=request.get('lab_required',False),sha256=hashlib.sha256(s.encode()).hexdigest()),indent=2))
for i,j in enumerate(re.findall(r'<script\b[^>]*>([\s\S]*?)</script\s*>',s,re.I)):
    p=Path('/tmp/fish-script-'+str(i)+'.js');p.write_text(j);subprocess.run(['node','--check',str(p)],check=True)
from audit_candidate_assets import run as asset_audit
asset_audit(out/'game.html')
if gameplay and request['feature']=='full_revision':
    from full_revision import audit
    audit_dir=Path('/tmp/keepnet-performance');audit_dir.mkdir(parents=True,exist_ok=True)
    audit(raw.decode(),s,audit_dir/'revision-audit.json')
if gameplay and request['feature']=='runtime_revision_v2':
    from runtime_revision_v2 import audit
    audit_dir=Path('/tmp/keepnet-performance');audit_dir.mkdir(parents=True,exist_ok=True)
    audit(raw.decode(),s,audit_dir/'runtime-revision.json')
if gameplay and request['feature']=='cross_platform_audit':
    from cross_platform_audit import audit
    audit_dir=Path('/tmp/maintenance-audit');audit_dir.mkdir(parents=True,exist_ok=True)
    audit(raw.decode(),s,audit_dir/'report.json')
if gameplay and request['feature']=='maintenance_041':
    from maintenance_041 import audit
    audit_dir=Path('/tmp/maintenance-audit');audit_dir.mkdir(parents=True,exist_ok=True)
    audit(raw.decode(),s,audit_dir/'report.json')
print((out/'report.json').read_text())
