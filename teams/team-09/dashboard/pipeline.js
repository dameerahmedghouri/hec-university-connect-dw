// Presentation only. SQL runs in run.py, browser examples read the saved snapshot.
let position = 0, playing = false, timer = null, remaining = 7000, began = 0
function stopFlow(){
  clearTimeout(timer)
  playing = false
  remaining = 7000
}
function startFlow(){
  position = 0
  go(6)
}
function schedule(){
  began = performance.now()
  timer = setTimeout(()=>{
    if (!playing || page!==6) return
    jump(position+1, true)
  }, remaining)
}
function jump(index, auto=false){
  stopFlow()
  position = Math.max(0,Math.min(index,4))
  playing = auto && position<4
  render()
  if(playing) schedule()
}
function toggleFlow(){
  if(position===4) return jump(0,true)
  if(playing){
    clearTimeout(timer)
    remaining = Math.max(1,remaining-(performance.now()-began))
  } else schedule()
  playing = !playing
  document.querySelector('.flow').classList.toggle('paused',!playing)
  document.querySelector('#play').textContent = playing?'Ⅱ Pause':'▶ Resume'
}
document.addEventListener('keydown', e=>{
  if(page!==6 || e.altKey || e.ctrlKey || e.metaKey || e.target.matches('input,select,textarea')) return
  if(e.key==='ArrowLeft') jump(position-1)
  else if(e.key==='ArrowRight') jump(position+1)
  else if(e.code==='Space' && !e.target.matches('button,summary')) toggleFlow()
  else return
  e.preventDefault()
})
function flowView(){
  const snapshot='FS-KU-0001'
  const find=rows=>rows.find(r=>r.snapshot_id===snapshot)
  const rawRow=find(raw(1)), cleaned=find(cl(1)), fact=find(D.dev_fact_facility_snapshot), view=find(D.dev_v_facility_ratios)
  const n=raw(0).length+raw(1).length+raw(2).length
  const phases=['Source',...steps]
  const counters=['15 files',n+' rows',n+' retained','2 facts','16 checks']
  const titles=['Start with the CSV files','Keep the original values','Convert text into numbers','Join a fact to its dimension','Check the final result']
  const notes=[
    'Five universities provide three CSVs each. Follow one computer lab record from the University of Karachi through all five steps.',
    'The loader reads the CSV without changing its values. It adds KU from the folder name so each record can be traced to its source.',
    'The SQL trims text and converts year, capacity and occupied to integers. It checks the facility ID and rejects impossible counts. All 260 rows passed.',
    'The snapshot holds the numbers. The type ID links it to the shared facility catalog. Hostel detail stays in a separate fact table to prevent double counting.',
    'The ratio view divides occupied by capacity. The local SQL run passed all 16 checks. Open Testing to simulate bad data and see which checks fail.'
  ]
  const samples=[
    [['Folder','data/universities/KU'],['File','facilities.csv'],['Snapshot',snapshot],['Facility type',rawRow.facility_type_id]],
    [['Table','t09_stg.facilities'],['University',rawRow.uni_code],['Capacity',JSON.stringify(rawRow.capacity)+' · STRING'],['Occupied',JSON.stringify(rawRow.occupied)+' · STRING']],
    [['Year','"'+rawRow.year+'" → '+cleaned.year],['Capacity','"'+rawRow.capacity+'" → '+cleaned.capacity],['Occupied','"'+rawRow.occupied+'" → '+cleaned.occupied],['Output type','INT64']],
    [['Fact','fact_facility_snapshot'],['Dimension','dim_facility_type'],['Join',fact.facility_type_id+' → '+view.facility_type_name],['Annual date key',fact.date_key]],
    [['Utilization',view.occupied+' ÷ '+view.capacity+' = '+pct(view.utilization_ratio)],['Unused capacity',view.unused_capacity],['Cleaning','7 / 7 passed'],['Warehouse','9 / 9 passed']]
  ]
  const rail=phases.map((name,j)=>{
    let link=j===4?'':`<span class="wire ${j<position?'done':j===position?'live':''}"><i></i><i></i><i></i></span>`
    return `<button class="station ${j<position?'done':''}" aria-current="${position===j?'step':'false'}" onclick="jump(${j})"><span class=glyph>${icon([1,2,3,4,5][j],27)}</span>${name}<small>${counters[j]}</small></button>`+link
  }).join('')
  return `<div class=row><div><h1>ETL walkthrough</h1><p>Trace one record from source to report.</p></div><button onclick="go(0)">View dashboard →</button></div>
  <div class="flow ${playing?'':'paused'}">
    <div class=row><span class=eyebrow>TEAM 09 &nbsp; / &nbsp; DATA PIPELINE</span><small>Step ${position+1} of 5</small></div>
    <div class=rail>${rail}</div><div class=clock>${position===4?'<div style="height:100%;background:#51e4cb"></div>':'<i class=elapsed></i>'}</div>
    <div class=row><div class=controls><button id=play class=primary onclick="toggleFlow()">${playing?'Ⅱ Pause':position===4?'↻ Replay':'▶ Play'}</button>
    <button onclick="jump(position-1)" ${position===0?'disabled':''}>← Back</button><button onclick="jump(position+1)" ${position===4?'disabled':''}>Next →</button><button onclick="jump(0)">Reset</button></div>
    <small class=desktop>← → Step through &nbsp; · &nbsp; Space to play or pause</small></div>
  </div>
  <div class="box explain" aria-live="polite"><div><span class=badge>0${position+1} &nbsp; ${phases[position]}</span><h2 style="margin-top:12px">${titles[position]}</h2><p>${notes[position]}</p>
  <button class=primary onclick="inspectStep()">${position===0?'Explore raw records':'Open '+phases[position]} →</button></div>
  <div class=record><small>KU &nbsp; / &nbsp; ${snapshot}</small>${samples[position].map(([k,v])=>'<div>'+k+'<code>'+esc(v)+'</code></div>').join('')}</div></div>
  <p class=space>Offline demonstration using saved results. Play advances every 7 seconds. Select any stage to pause there.</p>`
}
function inspectStep(){
  source=1
  campus='KU'
  model=1
  fault=0
  go(Math.max(2,position+1))
}
