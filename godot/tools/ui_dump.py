import json,sys
for f in sys.argv[1:]:
    print('==',f)
    for e in json.load(open(f'screenshots/parity/ui/ref/{f}.json')):
        sh=e['shadow']; sh=sh[:60] if sh!='none' else ''
        print(e['sel'][:28],'|',e['text'][:24],'|',e['x'],e['y'],e['w'],e['h'],'|',e['font'][:6],e['size'],e['weight'],'ls',e['ls'],'lh',e['lh'],e['color'].replace('rgb',''),'|',sh,'|',e['bg'].replace('rgba',''),e['bgi'][:40],'|pad',e['pad'],'br',e['br'],'op',e['op'])
