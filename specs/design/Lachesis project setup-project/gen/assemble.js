// assemble(K, boards, meta) -> body html
const {F}=K;
const L=K.PAL.indigo.L,D=K.PAL.indigo.D;
const board=(b)=>`<section id="s${b.id}" data-screen-label="${b.id} ${b.title}" style="margin:0 0 56px;padding:32px;background:#F6F6F9;border-radius:28px;border:1px solid #DCDCE2;width:max-content">
<div style="display:flex;align-items:baseline;gap:12px;margin-bottom:6px"><a href="#s${b.id}" style="font:700 12px/16px 'JetBrains Mono',monospace;color:#262C78;text-decoration:none;padding:2px 8px;border-radius:6px;background:#E0E0FF">${b.id}</a><h2 style="margin:0;${F(700,24,32,'#1A1B20','letter-spacing:-.3px;white-space:nowrap')}">${b.title}</h2></div>
<p style="margin:0 0 24px;max-width:900px;${F(400,14,22,'#44474F','text-wrap:pretty')}">${b.cap}</p>
<div style="display:flex;gap:40px;align-items:flex-start">${b.frames.map(([label,fn,once])=>`<div style="display:flex;flex-direction:column;gap:10px">${label?`<div style="${F(600,13,18,'#1A1B20')}">${label}</div>`:''}<div style="display:flex;gap:16px;align-items:flex-start">${once==='once'?fn():[L,D].map(t=>`<div style="display:flex;flex-direction:column;gap:8px;align-items:center">${fn(t)}<div style="${F(500,12,16,'#5B5E66')}">${t.name}</div></div>`).join('')}</div></div>`).join('')}</div></section>`;
const helmet=`<helmet><meta name="design_doc_mode" content="canvas"><link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&family=JetBrains+Mono:wght@400;500;600;700&display=swap" rel="stylesheet"><link href="https://fonts.googleapis.com/css2?family=Material+Symbols+Rounded:opsz,wght,FILL,GRAD@20..48,400,0..1,0&display=block" rel="stylesheet"><style>body{margin:0;background:#ECECF1;font-family:Inter,sans-serif;-webkit-font-smoothing:antialiased}a{color:#3A4196}a:hover{color:#262C78}</style></helmet>`;
return (boards,meta)=>`${helmet}
<div style="padding:48px 56px 80px">
<header style="margin:0 0 40px;max-width:940px"><div style="font:600 12px/16px 'JetBrains Mono',monospace;letter-spacing:.8px;color:#5B5E66;text-transform:uppercase">Lachesis · Round 2 · ${meta.range}</div><h1 style="margin:8px 0;${F(700,36,44,'#1A1B20','letter-spacing:-.5px')}">${meta.title}</h1><p style="margin:0;${F(400,15,24,'#44474F','text-wrap:pretty')}">${meta.intro}</p></header>
${meta.pre||''}
${boards.map(board).join('\n')}
</div>`;
