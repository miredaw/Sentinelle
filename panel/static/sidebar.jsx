// Sidebar, page header with search, and the bottom bar on phones

const BrandMark = ({ size = 34 }) => (
  <svg width={size} height={size} viewBox="0 0 34 34" aria-hidden="true">
    <path d="M17 1l14 5v11c0 9-7 14-14 16C10 31 3 26 3 17V6z" fill="var(--btn)"/>
    <path d="M10 17h5l3-6 3 11 2-5h2" fill="none" stroke="var(--on-btn)" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round"/>
  </svg>
);

const navGroups = (role, counts) => {
  const item = (key, label, icon, badge) => ({ key, label, icon: Icons[icon], badge });
  const dash = ['', [item('dashboard', 'Dashboard', 'Dashboard')]];
  const users = item('users', 'Users', 'Users', counts.users);
  if (role === 'reseller') return [dash, ['People', [users]]];
  if (role === 'admin')    return [dash, ['People', [users, item('resellers', 'Resellers', 'Shop')]]];
  return [
    dash,
    ['People',  [users, item('online', 'Online', 'Dot', counts.online), item('resellers', 'Resellers', 'Shop', counts.resellers), item('admins', 'Admins', 'Shield')]],
    ['Network', [item('inbounds', 'Inbounds', 'Inbound', counts.inbounds), item('servers', 'Servers', 'Server', counts.servers), item('traffic', 'Traffic', 'Traffic')]],
    ['System',  [item('logs', 'Logs', 'Logs'), item('settings', 'Settings', 'Settings')]],
  ];
};

const QuotaLine = ({ label, value, max, gb }) => {
  const pct = max > 0 ? Math.min(100, value / max * 100) : 0, n = (v) => gb ? fmtGB(v || 0) : v;
  return (
    <div>
      <div className="health-row"><span className="health-label">{label}</span><span className="health-val" style={{whiteSpace:'nowrap'}}>{n(value)} of {n(max)}</span></div>
      <div className="health-bar"><div style={{width:`${pct}%`, background: pct >= 100 ? 'var(--danger)' : pct >= 80 ? 'var(--warn)' : undefined}}/></div>
    </div>
  );
};

const Sidebar = ({ page, setPage, counts, role, username, panelName, open, onClose }) => {
  const q = role === 'reseller' ? counts.resellerQuota : null;
  const roleLabel = { reseller:'Reseller', admin:'Admin' }[role] || 'Super admin';
  return (
    <aside className={`sidebar${open ? ' open' : ''}`}>
      <div className="brand">
        <BrandMark/>
        <div className="brand-name">{panelName || 'Sentinelle'}</div>
      </div>
      <nav aria-label="Main" style={{display:'flex', flexDirection:'column', gap:22}}>
        {navGroups(role, counts).map(([title, items]) => (
          <div key={title || 'top'}>
            {title && <div className="nav-section-label">{title}</div>}
            <div className="nav">
              {items.map(n => (
                <button key={n.key} className={`nav-item${page === n.key ? ' active' : ''}`}
                  aria-current={page === n.key ? 'page' : undefined} onClick={() => setPage(n.key)}>
                  <n.icon/><span>{n.label}</span>
                  {n.badge > 0 && <span className="nav-badge">{n.badge.toLocaleString()}</span>}
                </button>
              ))}
            </div>
          </div>
        ))}
      </nav>
      <div className="sidebar-foot">
        {q && (
          <div className="health-card">
            <QuotaLine label="Used" value={q.data_used_gb} max={q.used_limit_gb} gb/>
            <QuotaLine label="Given out" value={q.data_allocated_gb} max={q.data_limit_gb} gb/>
            <QuotaLine label="Users" value={q.users_total} max={q.user_count}/>
          </div>
        )}
        <div className="sidebar-me">
          <div><strong>{username}</strong><span>{roleLabel}</span></div>
          <a href="/logout" className="icon-btn" title="Sign out" aria-label="Sign out" style={{background:'transparent'}}><Icons.LogOut size={18}/></a>
        </div>
      </div>
    </aside>
  );
};

const BottomNav = ({ page, setPage, role, onMore }) => {
  const items = [['dashboard','Dashboard','Dashboard'], ['users','Users','Users'],
    role === 'admin' ? ['resellers','Resellers','Shop'] : role === 'reseller' ? null : ['inbounds','Inbounds','Inbound']].filter(Boolean);
  return (
    <nav className="bottom-nav" aria-label="Main, phone">
      {items.map(([k, label, icon]) => {
        const Icon = Icons[icon];
        return <button key={k} className={page === k ? 'active' : ''} aria-current={page === k ? 'page' : undefined} onClick={() => setPage(k)}><Icon size={22}/>{label}</button>;
      })}
      <button onClick={onMore}><Icons.Menu size={22}/>More</button>
    </nav>
  );
};

// ── Search over users, inbounds, servers and pages ───────────────────────────
const SearchBox = ({ role, onPick }) => {
  const [q, setQ] = React.useState('');
  const [found, setFound] = React.useState([]);
  const [busy, setBusy] = React.useState(false);
  const [open, setOpen] = React.useState(false);
  const [at, setAt] = React.useState(0);
  const input = React.useRef(null);
  const term = q.trim();

  React.useEffect(() => {
    const onKey = (e) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); input.current?.focus(); input.current?.select(); }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  React.useEffect(() => {
    setAt(0);
    if (term.length < 2) { setFound([]); setBusy(false); return; }
    setBusy(true);
    const stop = new AbortController();
    const t = setTimeout(() => {
      fetch(`/api/search?q=${encodeURIComponent(term)}`, { signal: stop.signal })
        .then(r => r.json()).then(d => { setFound(d.results || []); setBusy(false); })
        .catch(e => { if (e.name !== 'AbortError') { setFound([]); setBusy(false); } });
    }, 200);
    return () => { clearTimeout(t); stop.abort(); };
  }, [term]);

  const pages = term.length < 2 ? [] : navGroups(role, {}).flatMap(g => g[1])
    .filter(n => n.label.toLowerCase().includes(term.toLowerCase()))
    .map(n => ({ kind:'page', title:n.label, detail:'Page', page:n.key }));
  const list = [...pages, ...found];
  const pick = (r) => { onPick(r); setQ(''); setOpen(false); input.current?.blur(); };
  const onKey = (e) => {
    if (e.key === 'Escape') { setOpen(false); input.current?.blur(); }
    if (!list.length) return;
    if (e.key === 'ArrowDown') { e.preventDefault(); setAt((at + 1) % list.length); }
    if (e.key === 'ArrowUp')   { e.preventDefault(); setAt((at - 1 + list.length) % list.length); }
    if (e.key === 'Enter')     { e.preventDefault(); pick(list[at] || list[0]); }
  };
  const ICON = { user:'User', inbound:'Inbound', server:'Server', page:'ArrowRight' };
  return (
    <div className="search" onBlur={e => { if (!e.currentTarget.contains(e.relatedTarget)) setOpen(false); }}>
      <label><Icons.Search size={18}/>
        <input ref={input} value={q} onKeyDown={onKey} onFocus={() => setOpen(true)} autoComplete="off"
          onChange={e => { setQ(e.target.value); setOpen(true); }} aria-label="Search (Ctrl K)"
          placeholder={role === 'superadmin' ? 'Search users, inbounds, servers' : 'Search users'}/>
      </label>
      {open && term.length >= 2 && (
        <ul>
          {list.map((r, i) => {
            const Icon = Icons[ICON[r.kind]];
            return (
              <li key={r.kind + r.title + i}>
                <button className={i === at ? 'on' : ''} onMouseDown={e => e.preventDefault()} onClick={() => pick(r)}>
                  <Icon size={18}/><span><strong>{r.title}</strong><span>{r.detail}</span></span>
                </button>
              </li>
            );
          })}
          {!list.length && <li>{busy ? 'Searching…' : `Nothing matches “${term}”.`}</li>}
        </ul>
      )}
    </div>
  );
};

const PAGE_HEADS = {
  dashboard: ['Dashboard', ''],
  users:     ['Users', 'Everyone who can connect.'],
  online:    ['Online', 'Who is connected right now.'],
  inbounds:  ['Where do users come out?', 'Inbounds sorted by the country websites see.'],
  servers:   ['Servers', 'Tunnels and the servers behind them.'],
  admins:    ['Admins', 'Admin accounts and their limits.'],
  resellers: ['Resellers', 'Reseller accounts and their limits.'],
  traffic:   ['Traffic', 'How much data went through.'],
  logs:      ['Logs', 'What Xray is saying.'],
  settings:  ['Settings', 'Panel, security and backups.'],
};

const TopBar = ({ page, head, theme, toggleTheme, action, role, onPick }) => {
  const [title, sub] = head || PAGE_HEADS[page] || PAGE_HEADS.dashboard;
  const next = theme === 'dark' ? 'light' : 'dark';
  return (
    <header className="topbar">
      <div className="topbar-title"><h1>{title}</h1>{sub && <p>{sub}</p>}</div>
      <SearchBox role={role} onPick={onPick}/>
      <button className="icon-btn" onClick={toggleTheme} title={`Switch to ${next}`} aria-label={`Switch to ${next}`}>
        {theme === 'dark' ? <Icons.Sun size={18}/> : <Icons.Moon size={18}/>}
      </button>
      {action && <button className="btn btn-primary btn-lg" onClick={action.run}><Icons.Plus size={18}/>{action.label}</button>}
    </header>
  );
};

Object.assign(window, { Sidebar, TopBar, BottomNav, BrandMark });
