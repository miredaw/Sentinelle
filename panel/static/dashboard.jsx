// Dashboard page — fetches /api/dashboard for real KPIs

const ACTION_META = {
  create_user:     { label: 'Created user',        icon: 'Users',    tone: 'accent' },
  delete_user:     { label: 'Deleted user',         icon: 'Trash',    tone: 'danger' },
  toggle_user:     { label: 'Toggled user',         icon: 'Power',    tone: 'warn'   },
  renew_user:      { label: 'Renewed user',         icon: 'Calendar', tone: 'accent' },
  bulk_suspend:    { label: 'Bulk suspended',       icon: 'Lock',     tone: 'warn'   },
  bulk_activate:   { label: 'Bulk activated',       icon: 'Power',    tone: 'accent' },
  bulk_reset_traffic: { label: 'Bulk reset traffic',icon: 'Refresh',  tone: 'warn'   },
  bulk_extend_expiry: { label: 'Bulk extended expiry', icon: 'Calendar', tone: 'info' },
  bulk_set_expiry: { label: 'Bulk set expiry',      icon: 'Calendar', tone: 'info'   },
  bulk_set_traffic:{ label: 'Bulk set traffic',     icon: 'Traffic',  tone: 'info'   },
  create_reseller: { label: 'Created reseller',     icon: 'Shield',   tone: 'accent' },
  delete_reseller: { label: 'Deleted reseller',     icon: 'Trash',    tone: 'danger' },
  update_reseller: { label: 'Updated reseller',     icon: 'Edit',     tone: 'info'   },
  toggle_reseller: { label: 'Toggled reseller',     icon: 'Lock',     tone: 'warn'   },
  reset_traffic:   { label: 'Reset traffic',        icon: 'Refresh',  tone: 'warn'   },
  create_admin:    { label: 'Created admin',        icon: 'Shield',   tone: 'accent' },
  delete_admin:    { label: 'Deleted admin',        icon: 'Trash',    tone: 'danger' },
};
const ROLE_COLOR = {
  superadmin: 'var(--accent)',
  admin:      'var(--accent)',
  reseller:   'var(--warn)',
};

const LimitBar = ({ label, cur, max, gb }) => {
  const pct = max > 0 ? cur / max * 100 : 0, n = (v) => gb ? fmtGB(v) : v.toLocaleString();
  return (
    <div>
      <div className="meter-meta"><span>{label}</span><b style={{color: pct >= 100 ? 'var(--danger)' : pct >= 80 ? 'var(--warn)' : undefined}}>{n(cur)} of {n(max)}</b></div>
      <div className="meter-bar"><div className={`meter-fill${pct >= 100 ? ' full' : pct >= 80 ? ' high' : ''}`} style={{width:`${Math.min(100, pct)}%`}}/></div>
    </div>
  );
};

const LimitsCard = ({ title, empty, rows }) => (
  <section className="card pad" style={{height:'100%'}}>
    <h2 className="section-title" style={{margin:'0 0 6px'}}>{title}</h2>
    {!rows.length && <div className="empty">{empty}</div>}
    <div style={{maxHeight:360, overflowY:'auto'}}>
      {rows.map((r, i) => (
        <div key={r.id} style={{padding:'14px 0', display:'flex', flexDirection:'column', gap:12, borderTop: i ? '1px solid var(--border)' : 0}}>
          <div style={{display:'flex', justifyContent:'space-between', gap:10}}><strong style={{overflowWrap:'anywhere'}}>{r.name}</strong>{r.side}</div>
          {r.bars.map(b => <LimitBar key={b[0]} label={b[0]} cur={b[1] || 0} max={b[2] || 0} gb={b[3]}/>)}
        </div>
      ))}
    </div>
  </section>
);

const AdminOverview = ({ admins }) => (
  <LimitsCard title="Admins" empty="No admins yet." rows={admins.map(a => ({ id:a.id, name:a.username, bars:[
    ['Resellers', a.resellers_count, a.resellers_max], ['Users', a.users_total, a.users_max], ['Data used', a.data_used_gb, a.data_limit_gb, true]] }))}/>
);

const ResellerOverview = ({ resellers }) => (
  <LimitsCard title="Resellers" empty="No resellers yet." rows={resellers.map(r => ({ id:r.id, name:r.username,
    side: r.active ? <span style={{color:'var(--muted)'}}>{r.users_active} of {r.users_total} users active</span> : <Badge kind="down">Suspended</Badge>,
    bars:[['Data used', r.data_used_gb, r.used_limit_gb, true], ['Data given out', r.data_allocated_gb, r.data_limit_gb, true]] }))}/>
);

// ── Activity Feed ─────────────────────────────────────────────────────────────
const ActivityFeed = ({ activity }) => (
  <div className="card" style={{display:'flex', flexDirection:'column', height:'100%'}}>
    <div className="section-head">
      <div>
        <div className="section-title">Latest changes</div>
        <div className="section-sub">What admins and resellers did</div>
      </div>
    </div>
    <div className="feed" style={{flex:1, overflowY:'auto', maxHeight:400}}>
      {activity.length === 0 && (
        <div style={{padding:32, textAlign:'center', color:'var(--muted)', fontSize:13}}>
          Nothing yet.
        </div>
      )}
      {activity.map((a, i) => {
        const meta = ACTION_META[a.action] || { label: a.action, icon: 'Activity', tone: 'accent' };
        const Icon = Icons[meta.icon] || Icons.Activity;
        const roleColor = ROLE_COLOR[a.actor_role] || 'var(--accent)';
        const toneStyle = meta.tone === 'danger'
          ? { background:'var(--danger-tint)',  color:'var(--danger)' }
          : meta.tone === 'warn'
          ? { background:'var(--warn-tint)', color:'var(--warn)' }
          : meta.tone === 'info'
          ? { background:'var(--info-tint)', color:'var(--accent)' }
          : { background:'var(--accent-tint)',  color:'var(--accent)' };
        return (
          <div key={i} className="feed-item">
            <div className="feed-icon" style={toneStyle}><Icon size={14}/></div>
            <div className="feed-text" style={{flex:1, minWidth:0}}>
              <div style={{display:'flex', alignItems:'center', gap:6, flexWrap:'wrap'}}>
                <span style={{
                  fontSize:12, fontWeight:700, padding:'1px 6px', borderRadius:3,
                  background:'var(--surface-2)', color: roleColor,
                }}>{a.actor}</span>
                <span style={{fontSize:13, color:'var(--text)'}}>
                  {meta.label}
                  {a.target ? <span style={{fontWeight:600}}> "{a.target}"</span> : null}
                </span>
              </div>
              {a.detail && (
                <div style={{fontSize:12, color:'var(--muted)', marginTop:2}}>{a.detail}</div>
              )}
              <div className="feed-meta">{a.time}</div>
            </div>
          </div>
        );
      })}
    </div>
  </div>
);

// ── Quotas ───────────────────────────────────────────────────────────────────
const QuotaCard = ({ label, cur, max, gb }) => {
  const pct  = max > 0 ? cur / max * 100 : 0;
  const tone = pct >= 100 ? 'var(--danger)' : pct >= 80 ? 'var(--warn)' : null;
  const n    = (v) => gb ? fmtGB(v) : v.toLocaleString();
  return (
    <div className="stat">
      <div><div className="k">{label}</div><div className="v" style={{color:tone || undefined}}>{n(cur)}</div><div className="k">of {n(max)}</div></div>
      <div>
        <div className="meter-bar" style={{height:14, borderRadius:7}}><div style={{height:'100%', width:`${Math.min(100, pct)}%`, background:tone || 'var(--fill)'}}/></div>
        <div className="k" style={{marginTop:8}}>{pct >= 100 ? 'Limit reached' : `${n(max - cur)} left`}</div>
      </div>
    </div>
  );
};

const ResellerQuotaPanel = ({ quota: q }) => !q ? null : (
  <div className="stats">
    <QuotaCard label="Data used"      cur={q.data_used_gb || 0}      max={q.used_limit_gb || 0} gb/>
    <QuotaCard label="Data given out" cur={q.data_allocated_gb || 0} max={q.data_limit_gb || 0} gb/>
    <QuotaCard label="Users"          cur={q.users_total || 0}       max={q.user_count || 0}/>
    <QuotaCard label="Active users"   cur={q.users_active || 0}      max={q.active_user_count || 0}/>
  </div>
);

const AdminQuotaPanel = ({ quota: q }) => !q ? null : (
  <div className="stats">
    <QuotaCard label="Resellers" cur={q.resellers_total || 0} max={q.reseller_count || 0}/>
    <QuotaCard label="Data used" cur={q.data_used_gb || 0}    max={q.data_limit_gb || 0} gb/>
    <QuotaCard label="Users"     cur={q.users_total || 0}     max={q.user_count || 0}/>
  </div>
);

// ── Superadmin dashboard ─────────────────────────────────────────────────────
const plural = (n, one) => `${n} ${one}${n === 1 ? '' : 's'}`;
const fmtUptime = (s) => s >= 172800 ? plural(Math.floor(s / 86400), 'day') : s >= 7200 ? plural(Math.floor(s / 3600), 'hour') : plural(Math.max(1, Math.floor(s / 60)), 'minute');
const fmtRate = (mbps) => mbps >= 1 ? `${mbps.toFixed(1)} Mbps` : mbps > 0 ? `${Math.max(1, Math.round(mbps * 1000))} Kbps` : 'Idle';

const LoadRing = ({ pct }) => {
  const c = 2 * Math.PI * 38;
  return (
    <svg width="92" height="92" viewBox="0 0 92 92" aria-hidden="true" style={{flex:'none'}}>
      <g fill="none" strokeWidth="12" transform="rotate(-90 46 46)">
        <circle cx="46" cy="46" r="38" stroke="var(--accent-tint)"/>
        {pct > 0 && <circle cx="46" cy="46" r="38" stroke={pct >= 90 ? 'var(--danger)' : 'var(--accent)'} strokeLinecap="round" strokeDasharray={`${c * pct / 100} ${c}`}/>}
      </g>
    </svg>
  );
};

const RouteHero = ({ info, myPing }) => {
  const compact = !useWide('(min-width: 901px)');
  const [pick, setPick] = React.useState(null);
  // Traffic behind a CDN may enter anywhere, so those have no route to draw or measure.
  const list = info.routes.filter(r => r.enabled && !cdnName(r.entry))
    .sort((a, b) => b.users - a.users).slice(0, 5)
    .map(r => ({ ...r, path: routePath(r, info.hub_cc, info.me_cc, myPing) }));
  if (!list.length) return null;
  const cur = list.find(r => r.id === pick) || list[0];
  return (
    <section className="hero" aria-label="Routes">
      <RouteMap path={cur.path} compact={compact}/>
      <div className="hero-list" role="group" aria-label="Choose a route">
        {list.map(r => (
          <button key={r.id} className={r === cur ? 'on' : ''} aria-pressed={r === cur} onClick={() => setPick(r.id)}>
            <span><strong>{r.tag}</strong><span>{r.path.text}</span></span>
            {!r.ok ? <span className="down">Down</span>
              : r.path.total != null ? <><span className="ms">{r.path.total}</span><span>ms</span></>
              : <span style={{opacity:.8}}>{myPing === undefined ? 'Measuring' : 'Up'}</span>}
          </button>
        ))}
      </div>
    </section>
  );
};

const AttentionList = ({ items, openUser, navigate }) => {
  const label = (x) => x.kind === 'app' ? 'Update' : x.left <= 0 ? 'Now' : x.kind === 'quota' ? 'Data' : plural(x.left, 'day');
  const go = (x) => x.tag ? openUser(x.tag) : navigate(x.kind === 'cert' ? 'inbounds' : x.kind === 'app' ? 'settings' : 'logs');
  return (
    <section className="card pad" style={{flex:'1 1 290px', minWidth:0}}>
      <h2 className="section-title" style={{margin:0}}>Needs you soon</h2>
      {items.length ? (
        <ul className="list">
          {items.map((x, i) => (
            <li key={i}>
              <span className="when" style={{color: x.kind === 'app' ? undefined : 'var(--warn)'}}>{label(x)}</span>
              <span><strong>{x.title}</strong><span className="sub">{x.detail}</span></span>
              <button className="icon-btn-sm" onClick={() => go(x)} aria-label={`Open: ${x.title}`}><Icons.ArrowRight size={18}/></button>
            </li>
          ))}
        </ul>
      ) : <div className="empty"><strong>All clear</strong>Nothing ends in the next few days.</div>}
    </section>
  );
};

const SuperDashboard = ({ data, setHead, openUser, navigate }) => {
  const [over, setOver]     = React.useState(null);
  const [routes, setRoutes] = React.useState(null);
  const [online, setOnline] = React.useState(null);
  const [myPing, setMyPing] = React.useState(undefined);   // null = cannot be measured

  React.useEffect(() => {
    let live = true;
    const get = (url, set) => fetch(url).then(r => { if (!r.ok) throw 0; return r.json(); }).then(d => { if (live) set(d); }).catch(() => {});
    const fast = () => { get('/api/online', d => setOnline(d.online || [])); get('/api/overview', setOver); };
    const slow = () => { get('/api/routes', setRoutes); measureMyPing().then(ms => { if (live) setMyPing(ms); }).catch(() => {}); };
    fast(); slow();
    const a = setInterval(fast, 20000), b = setInterval(slow, 90000);
    return () => { live = false; clearInterval(a); clearInterval(b); };
  }, []);

  React.useEffect(() => {
    if (!over) return;
    if (!over.xray_running) { setHead(['Xray is stopped', 'Nobody can connect. Start it in Settings.']); return; }
    const down = routes ? routes.routes.filter(r => r.enabled && !r.ok).length : 0;
    setHead([!routes ? 'Dashboard' : down ? `${plural(down, 'route')} ${down === 1 ? 'is' : 'are'} down` : 'All routes are up',
             over.uptime_s != null ? `Xray has been running for ${fmtUptime(over.uptime_s)}.` : '']);
  }, [over, routes]);

  const week = over ? over.days.down : [];
  const top  = Math.max(...week, 0) || 1;
  const [size, unit] = splitGB(week.length ? week[week.length - 1] : 0);
  const cpu = over?.load.cpu;
  return (
    <div className="stack">
      {routes ? <RouteHero info={routes} myPing={myPing}/> : <div className="hero" aria-busy="true"/>}
      <section className="stats" aria-label="Totals">
        <div className="stat lead">
          <div><div className="k">Online now</div><div className="v">{online ? online.length : '–'}</div></div>
          <div style={{display:'flex', minHeight:36}}>
            {(online || []).slice(0, 5).map((u, i) => <Avatar key={u.id} name={u.name} size={36} style={{border:'2px solid var(--btn)', background:'var(--on-btn)', color:'var(--btn)', marginLeft: i ? -9 : 0}}/>)}
          </div>
        </div>
        <div className="stat">
          <div><div className="k">Down in 24 hours</div><div className="v">{over ? size : '–'} <small>{unit}</small></div></div>
          <div role="img" aria-label="Last seven days" style={{height:40, display:'flex', alignItems:'flex-end', gap:5}}>
            {week.map((v, i) => <span key={i} title={fmtGB(v)} style={{flex:1, height:`${Math.max(8, v / top * 100)}%`, borderRadius:4, background: i === week.length - 1 ? 'var(--btn)' : 'var(--fill)'}}/>)}
          </div>
        </div>
        <div className="stat" style={{flexDirection:'row', alignItems:'center', gap:12}}>
          <div><div className="k">Server load</div><div className="v">{cpu != null ? `${cpu}%` : '–'}</div>
            {over && <div className="k" style={{marginTop:14}}>{over.load.mem != null && <>Memory {over.load.mem}%<br/></>}Disk {over.load.disk}%</div>}</div>
          <LoadRing pct={cpu || 0}/>
        </div>
        <div className="stat">
          <div><div className="k">Inbounds on</div><div className="v">{data.enabled_inbounds} <small>of {data.inbounds}</small></div></div>
          <div aria-hidden="true" style={{display:'flex', gap:6}}>
            {Array.from({ length: Math.min(16, data.inbounds) }, (_, i) => <span key={i} style={{flex:1, height:14, borderRadius:7, background: i < data.enabled_inbounds ? 'var(--accent)' : 'var(--accent-tint)'}}/>)}
          </div>
        </div>
      </section>
      <div className="trio">
        <TrafficCard h={260} style={{flex:'1.7 1 440px'}}/>
        <section className="card pad" style={{flex:'1 1 250px', minWidth:0}}>
          <h2 className="section-title" style={{margin:0}}>Who is online</h2>
          {online && !online.length && <div className="empty"><strong>Nobody right now</strong>People show up here within seconds of connecting.</div>}
          <ul className="list">
            {(online || []).slice(0, 5).map(u => (
              <li key={u.id}><Avatar name={u.name}/><span><strong>{u.name}</strong><span className="sub">{u.inbound_tag || 'No inbound'}</span></span><b>{fmtRate(u.rate_mbps || 0)}</b></li>
            ))}
          </ul>
          {online && online.length > 5 && <button className="btn" style={{width:'100%', marginTop:8}} onClick={() => navigate('online')}>See all {online.length}</button>}
        </section>
        <AttentionList items={over ? over.needs : []} openUser={openUser} navigate={navigate}/>
      </div>
      <div className="trio">
        {!!data.admin_list.length && <div style={{flex:'1 1 320px', minWidth:0}}><AdminOverview admins={data.admin_list}/></div>}
        {!!data.reseller_list.length && <div style={{flex:'1 1 320px', minWidth:0}}><ResellerOverview resellers={data.reseller_list}/></div>}
        <div style={{flex:'1 1 320px', minWidth:0}}><ActivityFeed activity={data.activity}/></div>
      </div>
    </div>
  );
};

// ── Dashboard ────────────────────────────────────────────────────────────────
const Dashboard = ({ setHead, openUser, navigate }) => {
  const [data, setData] = React.useState(null);
  const [failed, setFailed] = React.useState(false);
  const role = window.__BRIDGE__?.role || 'superadmin';

  React.useEffect(() => {
    fetch('/api/dashboard').then(r => { if (!r.ok) throw 0; return r.json(); }).then(setData).catch(() => setFailed(true));
    if (role !== 'superadmin') setHead(['Your limits', role === 'admin' ? 'Across all your resellers.' : 'Across all your users.']);
  }, []);

  if (!data) return <div className="page"><div className="card empty">{failed ? <><strong>The dashboard could not be loaded</strong>Reload the page to try again.</> : 'Loading…'}</div></div>;
  if (role === 'reseller') return <div className="page"><ResellerQuotaPanel quota={data.reseller_quota}/></div>;
  if (role === 'admin') return (
    <div className="page stack">
      <AdminQuotaPanel quota={data.admin_quota}/>
      <div className="trio">
        <div style={{flex:'1 1 320px', minWidth:0}}><ResellerOverview resellers={data.reseller_list || []}/></div>
        <div style={{flex:'1 1 320px', minWidth:0}}><ActivityFeed activity={data.activity || []}/></div>
      </div>
    </div>
  );
  return <div className="page"><SuperDashboard data={data} setHead={setHead} openUser={openUser} navigate={navigate}/></div>;
};

Object.assign(window, { Dashboard, fmtRate });
