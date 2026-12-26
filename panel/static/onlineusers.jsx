// Online users live view — polls /api/online every 15s
// Two presentations, both driven by the same payload:
//   grid   → a card per user (speed, quota)
//   stream → a list grouped by how recently they were seen

// ── formatting helpers ───────────────────────────────────────────────────────
const ouAgo = (s) => {
  if (s == null) return '—';
  if (s < 60)   return `${Math.max(0, Math.round(s))}s`;
  if (s < 3600) return `${Math.floor(s / 60)}m`;
  return `${Math.floor(s / 3600)}h`;
};

const ouDuration = (s) => {
  if (s == null) return '—';
  if (s < 60)   return `${Math.max(0, Math.round(s))}s`;
  if (s < 3600) return `${Math.floor(s / 60)}m`;
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  return `${h}h ${String(m).padStart(2, '0')}m`;
};

// < 10s = live, < 60s = recent, otherwise idling
const ouTone = (secs) => (secs < 10 ? 'live' : secs < 60 ? 'warm' : 'cool');

// ── card ─────────────────────────────────────────────────────────────────────
const OuTile = ({ u }) => {
  const quota = u.quota_pct, [n, unit] = fmtRate(u.rate_mbps || 0).split(' ');
  return (
    <div className="ou-tile">
      <div style={{display:'flex', alignItems:'center', gap:12}}>
        <Avatar name={u.name}/>
        <div style={{minWidth:0, flex:1}}>
          <div className="ou-tile-name" style={{overflowWrap:'anywhere'}}>{u.name}</div>
          <div className="ou-tile-meta">{u.inbound_tag || 'No inbound'}{u.owner ? `, ${u.owner}` : ''}</div>
        </div>
        {u.cc && <span className="ou-flag" title={`${u.cc === 'LAN' ? 'Local network' : countryName(u.cc)}, ${u.ip}`}>{u.cc}</span>}
      </div>
      <div className="ou-rate" style={{marginTop:16}}>{n}{unit && <span>{unit}</span>}</div>
      {quota != null && <div className="ou-bar"><i className={pctTone(quota).trim()} style={{width:`${Math.min(100, quota)}%`}}/></div>}
      <div className="ou-tstat">
        <span>Connected for {ouDuration(u.session)}</span>
        <span>{quota == null ? `${fmtGB(u.traffic_used)} used` : `${quota}% of data used`}</span>
      </div>
    </div>
  );
};

// ── row ──────────────────────────────────────────────────────────────────────
const OuEvent = ({ u }) => (
  <div className="ou-ev">
    <div style={{display:'flex', alignItems:'center', gap:12, minWidth:0}}>
      <Avatar name={u.name}/>
      <div style={{minWidth:0}}>
        <div className="ou-ev-name" style={{overflowWrap:'anywhere'}}>{u.name}</div>
        <div className="ou-ev-line">
          <span>{u.inbound_tag || 'No inbound'}</span><span>{u.ip}{u.cc ? `, ${u.cc}` : ''}</span><span>{ouDuration(u.session)}</span>
        </div>
      </div>
    </div>
    <div style={{display:'flex', alignItems:'center', gap:12}}><b>{fmtRate(u.rate_mbps || 0)}</b><span className={`ou-pill${ouTone(u.age) === 'live' ? ' live' : ''}`}>{ouAgo(u.age)} ago</span></div>
  </div>
);

// ── page ─────────────────────────────────────────────────────────────────────
const OnlineUsersPage = ({ pushToast, role }) => {
  const [rows,    setRows]    = React.useState([]);
  const [total,   setTotal]   = React.useState(0);
  const [windowM, setWindowM] = React.useState(5);
  const [loading, setLoading] = React.useState(true);
  const [failed,  setFailed]  = React.useState(false);
  const [view, setView] = React.useState(() => localStorage.getItem('bridge-online-view') || 'grid');

  // Seconds since the last successful poll — lets the counters tick between fetches
  const fetchedAt = React.useRef(Date.now());
  const [, forceTick] = React.useReducer(n => n + 1, 0);

  const load = React.useCallback(() => {
    fetch('/api/online')
      .then(r => r.json())
      .then(d => {
        setRows(d.online || []);
        setTotal(d.total_users || 0);
        if (d.window_min) setWindowM(d.window_min);
        fetchedAt.current = Date.now();
        
        setFailed(false);
        setLoading(false);
      })
      .catch(() => { setFailed(true); setLoading(false); });
  }, []);

  React.useEffect(() => {
    load();
    const poll = setInterval(load, 15000);
    const tick = setInterval(forceTick, 1000);
    return () => { clearInterval(poll); clearInterval(tick); };
  }, [load]);

  React.useEffect(() => { localStorage.setItem('bridge-online-view', view); }, [view]);

  const manualRefresh = () => {
    setLoading(true);
    load();
    if (pushToast) pushToast('Online list refreshed');
  };

  // Age the server-side numbers locally so the UI stays live between polls
  const drift = Math.max(0, Math.floor((Date.now() - fetchedAt.current) / 1000));
  const users = React.useMemo(() => rows.map(r => ({
    ...r,
    age:     (r.last_seen_s || 0) + drift,
    session: (r.session_s   || 0) + drift,
  })).sort((a, b) => a.age - b.age), [rows, drift]);

  const buckets = [
    ['Right now',          users.filter(u => u.age < 10)],
    ['Within a minute',   users.filter(u => u.age >= 10 && u.age < 60)],
    ['Quiet for a while',    users.filter(u => u.age >= 60)],
  ].filter(([, list]) => list.length > 0);

  const hasAny = users.length > 0;

  return (
    <div className="page">
      <div className="card" style={{overflow:'hidden'}}>

        {/* Header */}
        <div className="ou-head">
          <div style={{minWidth:0}}>
            <div className="ou-title">Online now</div>
            <div className="ou-sub">
              {view === 'grid'
                ? `${users.length} of ${total.toLocaleString()} user${total === 1 ? '' : 's'} connected`
                : 'Most recently seen first'}
            </div>
          </div>

          <div style={{flex:1}}/>


          <div className="tab-pill">
            <button className={view === 'grid'   ? 'active' : ''} onClick={() => setView('grid')}>Cards</button>
            <button className={view === 'stream' ? 'active' : ''} onClick={() => setView('stream')}>List</button>
          </div>

          <button className="icon-btn" onClick={manualRefresh} title="Refresh now" aria-label="Refresh now">
            <Icons.Refresh size={18}/>
          </button>
        </div>

        {/* Body */}
        {loading && !hasAny ? (
          <div className="ou-grid">
            {[0,1,2,3].map(i => (
              <div key={i} className="skel" style={{height:118, borderRadius:'var(--r-lg)'}}/>
            ))}
          </div>
        ) : failed && !hasAny ? (
          <div style={{padding:48, textAlign:'center', color:'var(--muted)'}}>
            <div style={{marginBottom:10, display:'flex', justifyContent:'center', color:'var(--danger)'}}>
              <Icons.Wifi size={26}/>
            </div>
            <div style={{fontWeight:600, marginBottom:4, color:'var(--text)'}}>Couldn't reach the panel API</div>
            <div style={{fontSize:13}}>Retrying automatically every 15 seconds</div>
          </div>
        ) : !hasAny ? (
          <div style={{padding:48, textAlign:'center', color:'var(--muted)'}}>
            <div style={{marginBottom:10, display:'flex', justifyContent:'center', color:'var(--muted-2)'}}>
              <Icons.Wifi size={26}/>
            </div>
            <div style={{fontWeight:600, marginBottom:4, color:'var(--text)'}}>No active connections</div>
            <div style={{fontSize:13}}>Online users appear here within ~15 seconds of connecting</div>
          </div>
        ) : view === 'grid' ? (
          <div className="ou-grid">
            {users.map(u => <OuTile key={u.uuid || u.id} u={u}/>)}
          </div>
        ) : (
          <div className="ou-stream">
            {buckets.map(([label, list]) => (
              <div key={label} style={{padding:'4px 0 2px'}}>
                <div className="ou-bucket-label">{label}</div>
                {list.map(u => <OuEvent key={u.uuid || u.id} u={u}/>)}
              </div>
            ))}
          </div>
        )}

        {/* Footer */}
        <div className="ou-foot">
          <Icons.Clock size={16}/>
          Updates every 15 seconds. People stay listed for {windowM} minutes after they were last active.
        </div>
      </div>
    </div>
  );
};
