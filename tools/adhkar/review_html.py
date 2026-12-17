#!/usr/bin/env python3
"""Generates docs/adhkar_review/review.html: an offline, single-file review tool for a shar'i reviewer.
Open it in any browser (no server, nothing uploaded). Per item: text, transmitted source/takhrij/grades, automatic status,
verdict (approved / corrected / rejected), corrected text, note. Reviewer name + date are filled once.
'Download CSV' produces the file that tools/adhkar/apply_review.py consumes. Progress is kept in the browser (localStorage)."""
import json, pathlib, html
root = pathlib.Path(__file__).resolve().parents[2]
d = json.loads((root / 'apps/mishkat/assets/data/adhkar.json').read_text(encoding='utf-8'))
data = []
for ch in d['chapters']:
    for it in ch['items']:
        data.append({'id': it['id'], 'chapter': ch['title'], 'text': it['text'], 'count': it.get('count'),
                     'source': it.get('source', ''), 'takhrij': it.get('takhrij', ''), 'grade': it.get('grade', ''),
                     'status': it.get('status', 'pending'), 'match': it.get('matchScore'), 'tashkeel': it.get('tashkeel')})
page = '''<!doctype html><html lang="ar" dir="rtl"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>مراجعة الأذكار</title>
<style>
body{font-family:system-ui,"Segoe UI",Tahoma,sans-serif;margin:0;background:#f6f3ec;color:#1f1b16}
header{position:sticky;top:0;background:#fff;border-bottom:1px solid #ddd;padding:10px 14px;z-index:2}
header input,header select,header button{font:inherit;padding:6px 8px;margin:2px}
.card{background:#fff;margin:12px auto;max-width:900px;border:1px solid #ddd;border-radius:12px;padding:14px}
.txt{font-size:22px;line-height:2.1;margin:8px 0;font-family:"Amiri","Traditional Arabic",serif}
.meta{font-size:13px;color:#444;line-height:1.7;white-space:pre-wrap}
.meta b{color:#000}.ltr{direction:ltr;text-align:left;unicode-bidi:plaintext}
.tag{display:inline-block;padding:1px 8px;border-radius:10px;font-size:12px;background:#eee}
.tag.verified{background:#d8f0d8}.tag.auto{background:#fff0c9}.tag.pending{background:#f3d6d6}
textarea{width:100%;box-sizing:border-box;font-size:18px;min-height:70px}
.row label{margin-inline-end:14px}.done{border-color:#4a9a4a}
</style>
<header><b>مراجعة الأذكار</b> — <span id="prog"></span><br>
المراجع: <input id="rev" placeholder="الاسم (مطلوب)"> التاريخ: <input id="dt" type="date">
<select id="flt"><option value="">كل الحالات</option><option value="todo">لم يُحكم عليها</option><option value="pending">pending</option><option value="auto">auto</option><option value="verified">verified</option></select>
<input id="q" placeholder="بحث في النص أو الرقم">
<button onclick="dl()">تنزيل reviews.csv</button></header>
<div id="list"></div>
<script>
const DATA=__DATA__;
const K='adhkar-review-v1';let S={};try{S=JSON.parse(localStorage.getItem(K)||'{}')}catch(e){}
const save=()=>{try{localStorage.setItem(K,JSON.stringify(S))}catch(e){}};
const $=id=>document.getElementById(id);
S._dt=S._dt||new Date().toISOString().slice(0,10);$('rev').value=S._rev||'';$('dt').value=S._dt;
$('rev').oninput=()=>{S._rev=$('rev').value;save()};$('dt').onchange=()=>{S._dt=$('dt').value;save()};
function esc(s){return (s||'').replace(/[&<>]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;'}[c]))}
function render(){
 const f=$('flt').value,q=$('q').value.trim();let n=0,done=0;
 const out=DATA.filter(x=>{const r=S[x.id]||{};if(r.v)done++;
  if(f==='todo'&&r.v)return false;if(f&&f!=='todo'&&x.status!==f)return false;
  if(q&&!(x.id.includes(q)||x.text.includes(q)))return false;n++;return true}).slice(0,80).map(x=>{
  const r=S[x.id]||{};
  return `<div class="card ${r.v?'done':''}"><span class="tag ${x.status}">${x.status}</span> <b>${x.id}</b> — ${esc(x.chapter)} — العدد: ${x.count}
  <div class="txt">${esc(x.text)}</div>
  <div class="meta"><b>المصدر المنقول:</b> <span class="ltr">${esc(x.source)}</span>\\n<b>التخريج الآلي:</b> ${esc(x.takhrij)||'—'}\\n<b>الدرجات المنقولة:</b> ${esc(x.grade)||'—'}\\n<b>المطابقة الآلية:</b> ${x.match??'—'} · التشكيل ${x.tashkeel??'—'}</div>
  <div class="row">${[['approved','معتمد (مطابق)'],['corrected','يحتاج تصحيح'],['rejected','مرفوض']].map(([v,l])=>`<label><input type="radio" name="v-${x.id}" ${r.v===v?'checked':''} onchange="setv('${x.id}','${v}')"> ${l}</label>`).join('')}</div>
  <textarea placeholder="النص الصحيح (عند «يحتاج تصحيح»)" oninput="setf('${x.id}','c',this.value)">${esc(r.c||'')}</textarea>
  <input style="width:100%;box-sizing:border-box" placeholder="ملاحظة" value="${esc(r.n||'')}" oninput="setf('${x.id}','n',this.value)"></div>`}).join('');
 $('list').innerHTML=out+(n>80?`<p style="text-align:center">يعرض أول 80 من ${n} — استخدم التصفية/البحث</p>`:'');
 $('prog').textContent=`تم الحكم على ${done} من ${DATA.length}`;}
function setv(id,v){(S[id]=S[id]||{}).v=v;save();render()}
function setf(id,k,v){(S[id]=S[id]||{})[k]=v;save()}
$('flt').onchange=render;$('q').oninput=render;
function dl(){if(!(S._rev||'').trim()){alert('اكتب اسم المراجع أولاً');return}
 const q=s=>'"'+(s||'').replace(/"/g,'""')+'"';
 const bad=DATA.filter(x=>(S[x.id]||{}).v==='corrected'&&!(S[x.id].c||'').trim());
 if(bad.length){alert('نص التصحيح مطلوب لـ '+bad[0].id);return}
 let c='\\ufeffid,verdict,reviewer,date,note,corrected_text\\n';
 DATA.forEach(x=>{const r=S[x.id]||{};c+=[x.id,r.v||'',r.v?S._rev:'',r.v?S._dt:'',q(r.n),q(r.c)].join(',')+'\\n'});
 const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([c],{type:'text/csv'}));a.download='reviews.csv';a.click()}
render();
</script></html>'''
out = root / 'docs/adhkar_review/review.html'
out.write_text(page.replace('__DATA__', json.dumps(data, ensure_ascii=False)), encoding='utf-8')
print('items', len(data), 'bytes', out.stat().st_size)
