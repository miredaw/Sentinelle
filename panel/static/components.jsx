// Shared components: charts, badges, useful primitives

// ------- Number ticker (counts up to value) -------
const Ticker = ({ value, decimals = 0, suffix = '', duration = 900 }) => {
  const [v, setV] = React.useState(0);
  React.useEffect(() => {
    let raf, start;
    const from = 0;
    const to = value;
    const step = (t) => {
      if (!start) start = t;
      const k = Math.min(1, (t - start) / duration);
      const eased = 1 - Math.pow(1 - k, 3);
      setV(from + (to - from) * eased);
      if (k < 1) raf = requestAnimationFrame(step);
    };
    raf = requestAnimationFrame(step);
    return () => cancelAnimationFrame(raf);
  }, [value, duration]);
  const display = decimals > 0 ? v.toFixed(decimals) : Math.round(v).toLocaleString();
  return <span>{display}{suffix}</span>;
};

// ------- Data sizes: GB in, the most readable unit out -------
const splitGB = (gb) => gb >= 1000 ? [+(gb / 1000).toFixed(gb >= 10000 ? 0 : 1), 'TB']
  : gb >= 100 ? [Math.round(gb), 'GB'] : gb >= 1 ? [+gb.toFixed(1), 'GB']
  : gb > 0 ? [Math.max(1, Math.round(gb * 1024)), 'MB'] : [0, 'GB'];
const fmtGB = (gb) => splitGB(gb).join(' ');

// ------- Traffic over time: two series on one scale, with a readout -------
const AreaChart = ({ ts, down, up, range = '24h', h = 230 }) => {
  const [at, setAt] = React.useState(null);
  const n = down.length, W = 640, H = 230;
  // Leaves room under the lowest point, and a flat line sits on the floor.
  const peak = Math.max(...down, ...up, 0);
  // Round steps in the unit the labels use: MB below one GB
  const per = peak < 1 ? 1024 : 1, quarter = peak * per / 4;
  const mag = Math.pow(10, Math.floor(Math.log10(quarter || 1)));
  const tick = peak > 0 ? [1, 2, 2.5, 5, 10].map(s => s * mag).find(s => s >= quarter * 0.999) / per : 0.25;
  const max = tick * 4;
  const X = (i) => i * W / (n - 1), Y = (v) => H - (v / max) * (H - 6) - 2;
  const line = (arr) => arr.reduce((d, v, i) => {
    if (!i) return `M0 ${Y(v).toFixed(1)}`;
    const m = ((X(i - 1) + X(i)) / 2).toFixed(1);
    return `${d}C${m} ${Y(arr[i - 1]).toFixed(1)} ${m} ${Y(v).toFixed(1)} ${X(i).toFixed(1)} ${Y(v).toFixed(1)}`;
  }, '');
  const area = (arr) => `${line(arr)}L${W} ${H}L0 ${H}Z`;
  const when = (i, long) => new Date(ts[i] * 1000).toLocaleString('en-GB', range === '24h'
    ? { hour:'2-digit', minute:'2-digit' }
    : { day:'numeric', month:'short', ...(long ? { hour:'2-digit', minute:'2-digit' } : {}) });
  const move = (e) => {
    const box = e.currentTarget.getBoundingClientRect();
    setAt(Math.min(n - 1, Math.max(0, Math.round((e.clientX - box.left) / box.width * (n - 1)))));
  };
  const key = (e) => {
    const d = { ArrowLeft:-1, ArrowRight:1 }[e.key];
    if (d) { e.preventDefault(); setAt(Math.min(n - 1, Math.max(0, (at ?? n - 1) + d))); }
  };
  const marks = [0, 1, 2, 3, 4].map(i => Math.round(i * (n - 1) / 4));
  return (
    <div>
      <div style={{position:'relative', touchAction:'pan-y'}} tabIndex={0} onKeyDown={key} onBlur={() => setAt(null)}
        onPointerMove={move} onPointerLeave={() => setAt(null)}
        role="img" aria-label={`Traffic: ${fmtGB(down.reduce((a, b) => a + b, 0))} down, ${fmtGB(up.reduce((a, b) => a + b, 0))} up`}>
        <svg viewBox={`0 0 ${W} ${H}`} preserveAspectRatio="none" style={{display:'block', width:'100%', height:h}} aria-hidden="true">
          {[1, 2, 3, 4].map(i => <path key={i} d={`M0 ${Y(tick * i)}H${W}`} stroke="var(--border)" vectorEffect="non-scaling-stroke"/>)}
          <path d={area(down)} fill="var(--fill)" fillOpacity=".34"/>
          <path d={line(down)} fill="none" stroke="var(--fill)" strokeWidth="3.5" strokeLinejoin="round" vectorEffect="non-scaling-stroke"/>
          <path d={area(up)} fill="var(--btn)" fillOpacity=".26"/>
          <path d={line(up)} fill="none" stroke="var(--btn)" strokeWidth="2.5" strokeLinejoin="round" vectorEffect="non-scaling-stroke"/>
          {at != null && <path d={`M${X(at)} 0V${H}`} stroke="var(--text)" strokeWidth="1.5" vectorEffect="non-scaling-stroke"/>}
        </svg>
        {[2, 4].map(i => <span key={i} aria-hidden="true" style={{position:'absolute', left:0, top:Y(tick * i) / H * h + 3, padding:'0 5px', marginLeft:-5, borderRadius:5, background:'var(--surface)', fontSize:12, color:'var(--muted)', pointerEvents:'none'}}>{fmtGB(tick * i)}</span>)}
        {at != null && (
          <div style={{position:'absolute', top:6, [at > n / 2 ? 'right' : 'left']:`calc(${(at > n / 2 ? n - 1 - at : at) / (n - 1) * 100}% + 12px)`,
            padding:'10px 14px', borderRadius:14, background:'var(--elevated)', border:'1px solid var(--border)', whiteSpace:'nowrap', pointerEvents:'none'}}>
            <div style={{color:'var(--muted)'}}>{when(at, true)}</div>
            <div><b>{fmtGB(down[at])}</b> down</div>
            <div><b>{fmtGB(up[at])}</b> up</div>
          </div>
        )}
      </div>
      <div aria-hidden="true" style={{display:'flex', justifyContent:'space-between', marginTop:10, fontSize:13, color:'var(--muted)'}}>
        {marks.map((m, i) => <span key={i}>{i === 4 ? 'Now' : when(m)}</span>)}
      </div>
    </div>
  );
};

// ------- Traffic card: range buttons that really load that range -------
const TrafficCard = ({ h, style, onData }) => {
  const [range, setRange] = React.useState('24h');
  const [data, setData]   = React.useState(null);
  const [failed, setFailed] = React.useState(false);
  React.useEffect(() => {
    let live = true;
    const load = () => fetch(`/api/traffic?range=${range}`).then(r => { if (!r.ok) throw 0; return r.json(); })
      .then(d => { if (live) { setData(d); setFailed(false); if (onData) onData(d); } })
      .catch(() => { if (live) setFailed(true); });
    load();
    const t = setInterval(load, 60000);
    return () => { live = false; clearInterval(t); };
  }, [range]);
  const dot = (c) => <span style={{width:12, height:12, borderRadius:6, background:c}}/>;
  return (
    <section className="card pad" style={{display:'flex', flexDirection:'column', gap:16, minWidth:0, ...style}}>
      <div style={{display:'flex', flexWrap:'wrap', alignItems:'center', gap:'8px 18px'}}>
        <h2 className="section-title" style={{margin:0, flex:1}}>Traffic</h2>
        <span style={{display:'flex', alignItems:'center', gap:7}}>{dot('var(--fill)')}Down</span>
        <span style={{display:'flex', alignItems:'center', gap:7}}>{dot('var(--btn)')}Up</span>
        <div className="tab-pill" role="group" aria-label="Range">
          {['24h', '7d', '30d'].map(r => <button key={r} className={range === r ? 'active' : ''} aria-pressed={range === r} onClick={() => setRange(r)}>{r}</button>)}
        </div>
      </div>
      {data ? <AreaChart ts={data.ts} down={data.down} up={data.up} range={data.range} h={h}/>
        : <div className="empty" style={{height:(h || 230) + 28}}>{failed ? 'Traffic could not be loaded. Trying again in a minute.' : 'Loading…'}</div>}
    </section>
  );
};

// ------- Status badge -------
const Badge = ({ kind = 'default', children }) => {
  const cls = ({ active:'ok', online:'ok', paused:'warn', degraded:'warn', limit:'warn', expired:'danger', down:'danger' })[kind] || '';
  return <span className={`badge ${cls}`}><span className="dot"/>{children || kind}</span>;
};

// ------- Avatar -------
const Avatar = ({ name = '', size = 38, style }) => {
  const words = name.split(/[\s._-]+/).filter(Boolean), last = words[words.length - 1] || '';
  const text = words.length < 2 ? name.slice(0, 2) : /^\d+$/.test(last) ? last.slice(-2) : words[0][0] + last[0];
  return <span className="user-avatar" aria-hidden="true" style={{width:size, height:size, background:avatarColor(name), ...style}}>{text.toUpperCase() || '?'}</span>;
};

// ------- Real QR code (uses qrcode-generator loaded from /static/qrcode.js) -------
const FakeQR = ({ seed = '', size = 220 }) => {
  const [src, setSrc] = React.useState('');

  React.useEffect(() => {
    if (!seed) return;
    if (typeof qrcode === 'undefined') return;
    const levels = ['L', 'M', 'Q', 'H'];
    for (let i = 0; i < levels.length; i++) {
      try {
        const qr = qrcode(0, levels[i]);
        qr.addData(seed);
        qr.make();
        setSrc(qr.createDataURL(4, 0));
        return;
      } catch (e) { /* try next error-correction level */ }
    }
  }, [seed]);

  if (!src) return (
    <div style={{
      width: size, height: size, background: '#fff', borderRadius: 4,
      display: 'flex', alignItems: 'center', justifyContent: 'center',
      fontSize:12, color: '#aaa',
    }}>…</div>
  );

  return (
    <img src={src} width={size} height={size}
      style={{display:'block', imageRendering:'pixelated', borderRadius: 4}}
      alt="QR code"
    />
  );
};

Object.assign(window, { Ticker, AreaChart, TrafficCard, Badge, Avatar, FakeQR, fmtGB, splitGB });
