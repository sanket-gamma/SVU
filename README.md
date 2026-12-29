import { createClient } from '@supabase/supabase-js';

const supabase = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false }
});
const modules = ['chatbot','academic','performance','attendance','feedback','events','career','resources','content','responsible-ai'];
const headers = { 'content-type':'application/json; charset=utf-8', 'cache-control':'no-store' };
const json = (statusCode, body) => ({ statusCode, headers, body: JSON.stringify(body) });
const clean = (v, max=4000) => String(v ?? '').trim().slice(0,max);

async function identity(event) {
  const auth = event.headers.authorization || event.headers.Authorization || '';
  const token = auth.startsWith('Bearer ') ? auth.slice(7) : '';
  if (!token) throw Object.assign(new Error('Please sign in.'), {status:401});
  const {data,error} = await supabase.auth.getUser(token);
  if (error || !data.user) throw Object.assign(new Error('Session expired. Please sign in again.'), {status:401});
  const {data:profile,error:pe} = await supabase.from('profiles').select('id,full_name,email,role').eq('id',data.user.id).single();
  if (pe || !profile) throw Object.assign(new Error('User profile is unavailable.'), {status:403});
  return {...profile,name:profile.full_name};
}
const allowed = (u,...roles) => { if (!roles.includes(u.role)) throw Object.assign(new Error('Your role does not have permission for this action.'),{status:403}); };
async function ai(task, body) {
  const subject=clean(body.subject,180), topic=clean(body.topic,250), prompt=clean(body.prompt,5000);
  if (!['chat','notes','content','career'].includes(task)) throw Object.assign(new Error('Unknown AI task.'),{status:404});
  if (task==='notes' && (!subject||!topic)) throw Object.assign(new Error('Subject and topic are required.'),{status:400});
  if (task!=='notes' && !prompt) throw Object.assign(new Error('Enter your instructions or question.'),{status:400});
  if (!process.env.OPENAI_API_KEY) return {answer: task==='notes' ? `Study outline for ${topic} (${subject}): introduction, definitions, principles, explanation, applications and revision questions. Configure the AI provider for detailed notes.` : 'AI is not configured yet. Add OPENAI_API_KEY to Netlify environment variables to enable generated answers.', source:'Demo fallback — AI not configured'};
  const systems={chat:'You are the SV University Dharwad campus assistant. Never invent official policies, deadlines, fees, results or events. Mark uncertain details and direct users to verify official information.',notes:'Create accurate, well-structured university subject notes. Do not invent syllabus-specific facts; flag uncertainty.',content:'Draft professional university material. Mark unverified details as placeholders; do not invent policy.',career:'Give balanced career exploration based on stated interests and skills. Do not guarantee outcomes.'};
  const userPrompt=task==='notes'?`Create ${clean(body.format,80)||'detailed study'} notes for ${subject}, topic ${topic}, level ${clean(body.level,100)||'undergraduate'}. Include definitions, explanation, key points, examples and revision questions.`:prompt;
  const base=(process.env.OPENAI_BASE_URL||'https://api.openai.com/v1').replace(/\/$/,'');
  const r=await fetch(base+'/chat/completions',{method:'POST',headers:{'Content-Type':'application/json','Authorization':`Bearer ${process.env.OPENAI_API_KEY}`},body:JSON.stringify({model:process.env.OPENAI_MODEL||'gpt-4o-mini',temperature:0.3,messages:[{role:'system',content:systems[task]},{role:'user',content:userPrompt}]})});
  if(!r.ok) throw Object.assign(new Error('AI provider request failed. Check Netlify environment variables.'),{status:502});
  const d=await r.json(); return {answer:d.choices?.[0]?.message?.content||'No response returned.',source:'AI provider'};
}

export default async (event) => {
  if (event.httpMethod==='OPTIONS') return {statusCode:204,headers:{'access-control-allow-origin':'*','access-control-allow-headers':'authorization,content-type','access-control-allow-methods':'GET,POST,PATCH,OPTIONS'}};
  try {
    const path=event.path.replace(/^.*?\.functions\/api\/?/,'').replace(/^api\/?/,'').split('?')[0];
    const method=event.httpMethod; const body=event.body?JSON.parse(event.body):{};
    if (path==='health' && method==='GET') return json(200,{status:'ok',university:'SV University',location:'Dharwad',aiConfigured:Boolean(process.env.OPENAI_API_KEY),modules:modules.length});
    const user=await identity(event);
    if(path==='me' && method==='GET') return json(200,{user});
    if(path==='dashboard' && method==='GET') {
      const [users,events,resources,attendance]=await Promise.all([supabase.from('profiles').select('*',{count:'exact',head:true}),supabase.from('events').select('*',{count:'exact',head:true}),supabase.from('resources').select('*',{count:'exact',head:true}),supabase.from('attendance').select('*',{count:'exact',head:true})]);
      return json(200,{role:user.role,users:user.role==='Administrator'?users.count:null,events:events.count,resources:resources.count,attendanceRecords:user.role==='Student'?null:attendance.count,modules:modules.length});
    }
    if(path.startsWith('ai/') && method==='POST') return json(200,await ai(path.split('/')[1],body));
    if(path==='events' && method==='GET') {const {data,error}=await supabase.from('events').select('*').order('event_date');if(error)throw error;return json(200,data);}
    if(path==='events' && method==='POST') {allowed(user,'Faculty','Administrator');const {data,error}=await supabase.from('events').insert({title:clean(body.title,160),description:clean(body.description,2000),event_date:body.event_date||null,created_by:user.id}).select().single();if(error)throw error;return json(201,data);}
    if(/^events\/\d+\/register$/.test(path)&&method==='POST'){const id=Number(path.split('/')[1]);const {error}=await supabase.from('event_registrations').insert({event_id:id,user_id:user.id});if(error)throw Object.assign(new Error('You may already be registered, or the event does not exist.'),{status:409});return json(201,{message:'Registration saved.'});}
    if(path==='resources'&&method==='GET'){const {data,error}=await supabase.from('resources').select('*').order('name');if(error)throw error;return json(200,data);}
    if(path==='resources'&&method==='POST'){allowed(user,'Faculty','Administrator');const {data,error}=await supabase.from('resources').insert({name:clean(body.name,160),type:clean(body.type,80),status:clean(body.status,50)||'Available'}).select().single();if(error)throw error;return json(201,data);}
    if(/^resources\/\d+$/.test(path)&&method==='PATCH'){allowed(user,'Faculty','Administrator');const {error}=await supabase.from('resources').update({status:clean(body.status,50)}).eq('id',Number(path.split('/')[1]));if(error)throw error;return json(200,{message:'Resource updated.'});}
    if(/^records\/(marks|attendance|feedback)$/.test(path)&&method==='GET'){const kind=path.split('/')[1];let q=supabase.from(kind).select('*').order('created_at',{ascending:false});if(user.role==='Student')q=q.eq('student_id',user.id);const {data,error}=await q;if(error)throw error;return json(200,data);}
    if(/^records\/(marks|attendance|feedback)$/.test(path)&&method==='POST'){allowed(user,'Faculty','Administrator');const kind=path.split('/')[1];const {data,error}=await supabase.from(kind).insert({student_id:body.student_id,subject:clean(body.subject,120),value:clean(body.value,500),created_by:user.id}).select().single();if(error)throw error;return json(201,data);}
    if(path==='users'&&method==='GET'){allowed(user,'Administrator');const {data,error}=await supabase.from('profiles').select('id,full_name,email,role,created_at').order('full_name');if(error)throw error;return json(200,data.map(x=>({...x,name:x.full_name})));}
    return json(404,{error:'API endpoint not found.'});
  } catch(e) { return json(e.status||500,{error:e.message||'Unexpected server error.'}); }
};
