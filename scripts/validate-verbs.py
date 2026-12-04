"""Read-only checks for the curated catalog and its project registration; not a Swift compiler."""
import json,re
from pathlib import Path
r=Path(__file__).resolve().parents[1]
data=json.loads((r/'VoiceToRead/Resources/VerbReference/verbs.json').read_text(encoding='utf-8'))
assert len(data)==130 and len({v['base'] for v in data})==len(data)
patterns={}
for v in data:
    assert set(v)==set('base past participle thirdPerson ing meaningEs meaningEn complement regular continuous translations ipaUS'.split())
    assert all(isinstance(v[k],str) and v[k].strip()==v[k] and v[k] for k in v if k not in ['regular','continuous','translations','ipaUS'])
    assert isinstance(v['regular'],bool) and isinstance(v['continuous'],bool)
    ipa_keys={'base','past','participle','third','ing'} | ({'past-was','past-were'} if v['base']=='be' else set())
    assert set(v['ipaUS'])==ipa_keys
    assert all(t.startswith('/') and t.endswith('/') and len(t)>2 and '�' not in t for t in v['ipaUS'].values())

    assert set(v['translations'])=={'en','es','fr','ko','ja','zh-Hans','de','nl','ru','it','hi'}
    for lang,glosses in v['translations'].items():
        expected={'base','past','participle','third','ing','meaning'} | ({'past-was','past-were'} if v['base']=='be' else set())
        assert set(glosses)==expected,(v['base'],lang)
        assert all(isinstance(t,str) and t.strip()==t and t and '�' not in t for t in glosses.values())

    a,b,c=v['base'],v['past'],v['participle']
    group='regular' if v['regular'] else 'AAA' if a==b==c else 'ABB' if b==c else 'ABA' if a==c else 'AAB' if a==b else 'ABC'
    patterns[group]=patterns.get(group,0)+1
assert set(patterns)=={'AAA','ABB','ABC','ABA','AAB','regular'}
by={v['base']:v for v in data}
# Guard reviewed sense/morphology regressions in the newly added glosses.
assert by['grow']['translations']['de']['base']=='anbauen'
assert by['grow']['translations']['nl']['base']=='kweken'
assert by['spread']['translations']['de']['base']=='ausbreiten'
assert by['spread']['translations']['ru']['base']=='расстилать'
assert by['shake']['translations']['ru']['third']=='трясёт'
assert by['reset']['translations']['nl']['past']=='resette'
assert by['undertake']['translations']['de']['participle']=='unternommen'
assert by['broadcast']['translations']['nl']['past']=='zond uit'
assert all(not re.search('[A-Za-z]', gloss) for v in data for gloss in v['translations']['ru'].values())
# Italian/Hindi must never be silently swapped or left in English.
assert all(not re.search('[\u0900-\u097f]', gloss) and re.search('[A-Za-zÀ-ÿ]', gloss)
           for v in data for gloss in v['translations']['it'].values())
assert all(re.search('[\u0900-\u097f]', gloss) and not re.search('[A-Za-z]', gloss)
           for v in data for gloss in v['translations']['hi'].values())
assert by['grow']['translations']['it']['base']=='coltivare'
assert by['freeze']['translations']['it']['base']=='congelare'
assert by['wear']['translations']['hi']['third']=='पहनता है'
assert by['lose']['translations']['hi']['third']=='हारता है'
assert by['know']['translations']['hi']['past']=='जानता था / जानती थी'
assert by['undertake']['translations']['hi']['base']=='ज़िम्मा लेना'
assert by['become']['ipaUS']['base']=='/bɪˈkʌm/'
assert by['do']['ipaUS']['third']=='/dʌz/'
assert by['work']['ipaUS']['past']=='/wɝːkt/'
assert by['beat']['past']=='beat' and by['beat']['participle']=='beaten'
assert by['study']['thirdPerson']=='studies' and by['run']['ing']=='running'
assert not any(by[w]['continuous'] for w in ['be','know','see'])
coverage=json.loads((r/'docs/verb-workbook-coverage.json').read_text(encoding='utf-8'))
assert len(coverage['source_bases'])==125 and len(coverage['new_bases'])==102
assert set(coverage['source_bases'])<=by.keys()
assert set(coverage['previous_bases']) | set(coverage['new_bases'])==by.keys()
assert by['crow']['past']==by['crow']['participle']=='crowed' and by['crow']['regular']
assert by['snow']['past']==by['snow']['participle']=='snowed' and by['snow']['regular']
assert by['bid']['past']==by['bid']['participle']=='bid'
assert by['get']['participle']=='gotten'
assert (by['lie']['past'],by['lie']['participle'],by['lie']['ing'])==('lay','lain','lying')
assert by['read']['ipaUS']['base']=='/riːd/' and by['read']['ipaUS']['past']==by['read']['ipaUS']['participle']=='/rɛd/'
assert by['say']['ipaUS']['third']=='/sɛz/' and by['rise']['ipaUS']['third']=='/raɪzɪz/'
assert by['fit']['translations']['es']['past']=='cupo'
assert by['burn']['translations']['es']['third']=='quema'
assert by['reset']['ipaUS']['base']=='/ˌriːˈsɛt/'
assert all('snown' not in (v['past'],v['participle']) and 'crown' not in (v['past'],v['participle']) for v in data)
project=(r/'VoiceToRead.xcodeproj/project.pbxproj').read_text(encoding='utf-8')
for path in ['Models/VerbConjugation.swift','UI/VerbReferenceView.swift','Resources/VerbReference','VerbConjugationTests.swift']:
    assert f'path = "{path}";' in project
for path in ['VoiceToRead/Models/VerbConjugation.swift','VoiceToRead/UI/VerbReferenceView.swift','VoiceToReadUnitTests/VerbConjugationTests.swift']:
    source=(r/path).read_text(encoding='utf-8')
    masked=re.sub(r'"(?:\\.|[^"\\])*"|//[^\n]*','',source)
    stack=[]
    for c in masked:
        if c in '({[': stack.append(c)
        elif c in ')}]': assert stack and '({['.index(stack.pop())==')}]'.index(c),path
    assert not stack,path
    assert not re.search(r'\b(URLSession|AVAudioRecorder|SFSpeechRecognizer)\b',source)
hub=(r/'VoiceToRead/UI/EnglishTrainingView.swift').read_text(encoding='utf-8')
assert hub.index('trainingVerbsEntry')>hub.index('trainingPodcastsEntry')
print('PASS: 130 complete unique verbs, all 125 distinct workbook verbs covered; eleven translation languages and IPA for every displayed form; pattern coverage',patterns)
print('PASS: catalog registration, Training entry order, Swift delimiters and no recording/network APIs.')
print('Native Swift compilation and XCTest remain pending on macOS.')
