const campuses=['KU','MUET','NED','NUST','QAU'], years=[2021,2022,2023,2024]
const labels=['Overview','Employers','ETL demo','Validation']
const n=x=>Math.round(x).toLocaleString('en-US'), pct=x=>(100*x).toFixed(2)+'%'
const sum=(a,k)=>a.reduce((s,r)=>s+r[k],0)
const escapeHTML=x=>String(x).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
const table=(heads,rows)=>`<div class="scroll"><table><thead><tr>${heads.map(h=>'<th>'+h+'</th>').join('')}</tr></thead><tbody>${rows.map(r=>'<tr>'+r.map(c=>'<td>'+escapeHTML(c)+'</td>').join('')+'</tr>').join('')}</tbody></table></div>`
let tab=0, year=0, campus='', metric=0, step=0, clock=null, exportData=[]
function go(i){clearInterval(clock);clock=null;tab=i;render();scrollTo(0,0)}
function render(){
 tabs.innerHTML=labels.map((v,i)=>`<button class="${tab===i?'on':''}" onclick="go(${i})">${v}</button>`).join('')
 app.innerHTML=[overview,employers,flow,validation][tab]()
}
function select(items,value,handler,label){
 return `<select aria-label="${label}" onchange="${handler};render()">${items.map(([v,s])=>`<option value="${v}" ${v===value?'selected':''}>${s}</option>`).join('')}</select>`
}
function filters(){
 return '<div class="buttons">'+select([[0,'All years'],...years.map(y=>[y,y])],year,'year=+this.value','Graduation year')+
 select([['','All universities'],...campuses.map(u=>[u,u])],campus,'campus=this.value','University')+
 '<button onclick="campus=\'\';year=0;render()">Reset</button></div>'
}
function stats(u,y){
 const rows=report.outcomes.filter(r=>(!u||r.uni_code===u)&&(!y||y===r.graduation_year))
 const g=sum(rows,'graduates'), e=sum(rows,'employed')
 const avg=k=>rows.reduce((a,r)=>a+r[k]*r.employed,0)/e
 return {g,e,rate:e/g,salary:avg('avg_salary_pkr'),months:avg('avg_months')}
}
function overview(){
 const s=stats(campus,year)
 const data=campuses.map(u=>({u,...stats(u,year)}))
 const key=['rate','salary','months'][metric]
 data.sort((a,b)=>metric===2?a[key]-b[key]:b[key]-a[key])
 const max=[1,Math.max(...data.map(r=>r.salary)),Math.max(...data.map(r=>r.months))][metric]
 const cards=[['Employment rate',pct(s.rate),n(s.e)+' employed'],['Graduates',n(s.g),n(s.g-s.e)+' not employed'],['Avg. starting salary',n(s.salary),'PKR · employed only'],['Time to first job',s.months.toFixed(2),'Months · employed only']]
 exportData=[['University','Cohort','Graduates','Employed','Not employed','Employment rate','Mean salary PKR','Mean months'],...data.map(r=>[r.u,year||'All',r.g,r.e,r.g-r.e,pct(r.rate),Math.round(r.salary),r.months.toFixed(2)])]
 return `<div class=row><div><h1>Graduate outcomes</h1><p>${campus||'All universities'} · ${year||'2021–2024'} · Based on graduation year</p></div>${filters()}</div>
 <div class=cards>${cards.map(([a,b,c])=>`<div class=card>${a}<strong>${b}</strong><small>${c}</small></div>`).join('')}</div>
 <div class=split><section><div class=row><h2>University comparison</h2>${select([[0,'Employment rate'],[1,'Salary · PKR'],[2,'Months to job']],metric,'metric=+this.value','Ranking measure')}</div>
 <p>All five campuses · ${year||'All years'} · Select a campus to explore</p><div class=bars>${data.map(r=>`<button class=bar onclick="campus=campus==='${r.u}'?'':'${r.u}';render()"><span>${r.u}</span><i><em style="width:${100*r[key]/max}%;background:${campus&&campus!==r.u?'#b8cece':'#098779'}"></em></i><b>${[pct(r.rate),n(r.salary),r.months.toFixed(2)][metric]}</b></button>`).join('')}</div></section>
 <section><h2>Employment by graduation year</h2><p>${campus||'All universities'} · Select a year to filter the comparison</p><div class=trend>${years.map(y=>{let v=stats(campus,y).rate;return `<button class="${year===y?'picked':''}" onclick="year=year===${y}?0:${y};render()"><b>${pct(v)}</b><i style="height:${v*76}%"></i>${y}</button>`}).join('')}</div></section></div>
 <section><div class=row><h2>Campus results · ${year||'All years'}</h2><div class=buttons><button onclick="download()">Export CSV</button><button class=primary onclick="go(2)">Walk through ETL →</button></div></div>${table(exportData[0],exportData.slice(1))}</section>`
}
function download(){
 const url=URL.createObjectURL(new Blob([exportData.map(row=>row.map(x=>'"'+String(x).replaceAll('"','""')+'"').join(',')).join('\r\n')],{type:'text/csv'}))
 let a=document.createElement('a');a.href=url;a.download='Team10-results.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),2000)
}
function employers(){
 const groups=new Map()
 for(const r of report.hires){
  if((campus&&r.uni_code!==campus)||(year&&r.graduation_year!==year))continue
  if(!groups.has(r.employer_id))groups.set(r.employer_id,{...r,hires:0,total_salary:0,total_months:0})
  const g=groups.get(r.employer_id)
  for(const k of ['hires','total_salary','total_months'])g[k]+=r[k]
 }
 const rows=[...groups.values()].sort((a,b)=>b.hires-a.hires)
 exportData=[['Employer','Industry','City','Hires','Avg. salary PKR','Avg. months'],...rows.map(r=>[r.employer_name,r.industry,r.city,r.hires,Math.round(r.total_salary/r.hires),(r.total_months/r.hires).toFixed(2)])]
 return `<div class=row><div><h1>Hiring employers</h1><p>${rows.length} employers · ${sum(rows,'hires')} employed graduates · E000 excluded</p></div>${filters()}</div>
 <section><div class=row><h2>Placements by employer</h2><button onclick="download()">Export CSV</button></div>${table(exportData[0],exportData.slice(1))}</section>`
}
const stages=['Sources','Staging','Cleaning','Modeling','Testing']
function jump(i){clearInterval(clock);clock=null;step=Math.max(0,Math.min(i,4));render()}
function play(){
 if(clock)return jump(step)
 if(step===4)step=0
 clock=setInterval(()=>{step++;if(step===4)jump(4);else render()},7000)
 render()
}
document.onkeydown=e=>{if(tab===2&&['ArrowLeft','ArrowRight'].includes(e.key))jump(step+(e.key==='ArrowLeft'?-1:1))}
function sql(i){return '<details><summary>View SQL</summary><pre>'+escapeHTML(i===2?report.sql.slice(2,4).join('\n'):report.sql[i])+'</pre></details>'}
function flow(){
 const r=report.sample,f=report.fact
 const title=['Collect three files per campus','Keep raw values intact','Standardize status, salary and date','Join graduate and employer records','Check totals and relationships']
 const desc=['Five universities supplied 15 CSVs. Follow KU placement PL-KU-0001 through the pipeline.','The loader adds uni_code from the source folder and keeps every original field as text.','Normalize five labels into two outcomes. For E000, leave date, salary and time to job empty in the fact.','Each fact row represents one graduate survey. Join on university and student ID, then look up the employer by ID.','The final model keeps every graduate. Only employed graduates contribute to average salary and time to job.']
 const example=[table(['CSV','Per university','Total'],[['employers.csv',11,55],['graduates.csv',240,1200],['employment_survey.csv',240,1200]]),
 table(['Field','Raw survey value'],Object.entries(r)),table(['Field','Before','After'],[['Status',r.status,f.status],['Salary',r.start_salary,f.start_salary_pkr],['Start date',r.job_start_date,f.job_start_date],['Months',r.months_to_job,f.months_to_job]])+table(['Original survey label','Rows'],report.profile.map(x=>[x.status,x.n])),
 table(['Model','Key or grain','Example'],[['clean_graduates','Student',f.student_id],['dim_employer',f.employer_id,report.hires.find(x=>x.employer_id===f.employer_id).employer_name],['fact_alumni_placement',f.placement_id,'CGPA '+f.final_cgpa],['Date key','YYYYMMDD',f.date_key]]),
 table(['Graduates','Employed','Not employed','Checks passed'],[[stats('',0).g,stats('',0).e,stats('',0).g-stats('',0).e,report.checks.length]])][step]
 return `<div class=row><div><h1>From survey to dashboard</h1><p>Guided replay of saved results · 7 seconds per step</p></div><span class=tag>Step ${step+1} / 5</span></div>
 <div class="rail ${clock?'':'paused'}">${stages.map((x,i)=>`<button class="${step===i?'on':''}" onclick="jump(${i})">${x}<small>${['15 CSVs','2,455 rows','3 tables','1,200 facts','16 checks'][i]}</small></button>`+(i===4?'':`<span class="wire ${step>i?'done':''}">${step===i?'<i></i>':''}</span>`)).join('')}</div>
 <section><div class=row><h2>${title[step]}</h2><div class=buttons><button class=primary onclick="play()">${clock?'Pause':step===4?'Replay':'Play'}</button><button onclick="jump(step-1)" ${step===0?'disabled':''}>Back</button><button onclick="jump(step+1)" ${step===4?'disabled':''}>Next</button><button onclick="jump(0)">Reset</button></div></div>
 <p class=lead>${desc[step]}</p>${example}</section>${step?'<section>'+sql([0,0,1,2,4][step])+'</section>':''}${step===4?'<button class=primary onclick="go(3)">See validation report →</button>':''}`
}
function validation(){
 return `<div class=row><h1>Data quality</h1><span class=tag>${report.checks.length} checks passed locally</span></div><p>Saved SQLite rehearsal · Run python run.py to regenerate. Native BigQuery execution is separate.</p>
 <section><h2>Try a survey rule</h2><p class=lead>Change the sample to see whether the status and employer agree. This browser example leaves the source untouched.</p>
 <div class=buttons><select id=scenario aria-label="Example record" onchange="rule.textContent=this.value==='ok'?'Pass · Employer E002 matches employed status.':'Fail · E000 means no job. Check the employer or status.'"><option value=ok>Employed · E002</option><option value=bad>Employed · E000</option></select><b id=rule>Pass · Employer E002 matches employed status.</b></div></section>
 <div class=split>${[report.checks.slice(0,6),report.checks.slice(6)].map((checks,i)=>`<section><h2>${i?'Warehouse':'Cleaning'} · ${checks.length}</h2>${checks.map(x=>'<div class=check><b>✓</b>'+escapeHTML(x)+'</div>').join('')}</section>`).join('')}</div>`
}
render()
