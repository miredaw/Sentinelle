// Main app shell — theme, routing, toasts

const App = () => {
  const saved = localStorage.getItem('bridge-theme') || 'dark';
  const [theme, setTheme] = React.useState(saved);
  const [page, setPage] = React.useState('dashboard');
  const [addOpen, setAddOpen] = React.useState(false);
  const [toasts, setToasts] = React.useState([]);
  const [counts, setCounts] = React.useState({ users:0, inbounds:0, servers:0, online:0, resellers:0, resellerQuota:null });
  const [inboundList, setInboundList] = React.useState([]);
  const [sidebarOpen, setSidebarOpen] = React.useState(false);
  const [inbAddOpen, setInbAddOpen] = React.useState(false);
  const [head, setHead] = React.useState(null);        // title a page sets for itself
  const [userSearch, setUserSearch] = React.useState({ text:'', n:0 });

  const username     = window.__BRIDGE__?.username || 'admin';
  const role         = window.__BRIDGE__?.role || 'superadmin';
  const isReseller   = role === 'reseller';
  const isAdminRole  = role === 'admin';
  const isSuperAdmin = role === 'superadmin';
  const [panelName, setPanelName] = React.useState(window.__BRIDGE__?.panel_name || 'Sentinelle');

  const loadPanelName = () => {
    if (!isSuperAdmin) return;
    fetch('/api/settings').then(r => r.json()).then(d => {
      const name = (d.settings || {}).panel_name;
      if (name) { setPanelName(name); document.title = name; }
    }).catch(() => {});
  };

  React.useEffect(() => { loadPanelName(); }, []);

  // Escape closes the form on top, the same as a click beside it
  React.useEffect(() => {
    const close = (e) => {
      if (e.key !== 'Escape') return;
      const open = document.querySelectorAll('.modal-backdrop');
      if (open.length) open[open.length - 1].click();
    };
    document.addEventListener('keydown', close);
    return () => document.removeEventListener('keydown', close);
  }, []);

  // Resellers land on dashboard
  // (dashboard page shows their quota panel)

  // Settings fetch only works for superadmin; admin/reseller skip it silently
  // (panel name is already in __BRIDGE__)


  // Apply theme to root
  React.useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
    localStorage.setItem('bridge-theme', theme);
  }, [theme]);

  // Load summary counts for sidebar badges
  const loadCounts = () => {
    fetch('/api/dashboard')
      .then(r => r.json())
      .then(d => {
        setCounts({
          users:           d.total_users    || 0,
          inbounds:        d.inbounds       || 0,
          servers:         d.servers        || 0,
          online:          d.online_users   || 0,
          resellers:       d.resellers      || 0,
          resellerQuota:   d.reseller_quota || null,
        });
      })
      .catch(() => {});
    fetch('/api/inbounds')
      .then(r => r.json())
      .then(d => setInboundList(d.inbounds || []))
      .catch(() => {});
  };

  React.useEffect(() => {
    loadCounts();
    const interval = setInterval(loadCounts, 15000);
    return () => clearInterval(interval);
  }, []);

  const pushToast = (msg) => {
    const id = Math.random().toString(36).slice(2);
    setToasts(t => [...t, { id, msg }]);
    setTimeout(() => setToasts(t => t.filter(x => x.id !== id)), 2800);
  };

  const toggleTheme = () => setTheme(t => t === 'dark' ? 'light' : 'dark');

  // Refresh counts when navigating away from pages that mutate data
  const navigate = (p) => {
    if (page === 'settings' && isSuperAdmin) loadPanelName();
    if (p !== page) setHead(null);
    setPage(p);
    setSidebarOpen(false);
    if (['users','inbounds','servers','resellers','admins'].includes(p)) loadCounts();
  };

  const openUser = (name) => { setUserSearch(s => ({ text:name, n:s.n + 1 })); navigate('users'); };
  const pickResult = (r) => r.kind === 'user' ? openUser(r.title) : navigate(r.page);
  const action = page === 'users' || page === 'dashboard'
    ? { label:'New user', run:() => { navigate('users'); setAddOpen(true); } }
    : page === 'inbounds' ? { label:'New inbound', run:() => setInbAddOpen(true) } : null;

  let content;
  switch (page) {
    case 'users':
      content = <UsersPage addOpen={addOpen} setAddOpen={setAddOpen} pushToast={pushToast} inboundList={inboundList} role={role} preset={userSearch} setHead={setHead}/>;
      break;
    case 'inbounds':
      content = <InboundsPage pushToast={pushToast} addOpen={inbAddOpen} setAddOpen={setInbAddOpen} onInboundsChange={list => setInboundList(list)}/>;
      break;
    case 'servers':
      content = <ServersPage pushToast={pushToast}/>;
      break;
    case 'traffic':
      content = <TrafficPage/>;
      break;
    case 'logs':
      content = <LogsPage/>;
      break;
    case 'settings':
      content = <SettingsPage pushToast={pushToast}/>;
      break;
    case 'admins':
      content = <AdminsPage pushToast={pushToast}/>;
      break;
    case 'resellers':
      content = <ResellersPage pushToast={pushToast} role={role}/>;
      break;
    case 'online':
      content = <OnlineUsersPage pushToast={pushToast} role={role}/>;
      break;
    default:
      content = <Dashboard pushToast={pushToast} setHead={setHead} openUser={openUser} navigate={navigate}/>;
  }

  const impersonating = window.__BRIDGE__?.impersonating || false;
  const goBackToSuperadmin = () => {
    fetch('/api/impersonate/back', { method: 'POST' })
      .then(() => { window.location.reload(); });
  };

  return (
    <div className="app">
      <div className={`sidebar-backdrop${sidebarOpen ? ' open' : ''}`} onClick={() => setSidebarOpen(false)}/>
      <Sidebar page={page} setPage={navigate} counts={counts} role={role} username={username} panelName={panelName} open={sidebarOpen} onClose={() => setSidebarOpen(false)}/>
      <main>
        {impersonating && (
          <div className="viewing">
            <span>You are looking at <strong>{username}</strong>'s panel ({role}).</span>
            <button onClick={goBackToSuperadmin}>Back to my panel</button>
          </div>
        )}
        <TopBar page={page} head={head} theme={theme} toggleTheme={toggleTheme} action={action} role={role} onPick={pickResult}/>
        <div key={page}>
          {content}
        </div>
      </main>

      <BottomNav page={page} setPage={navigate} role={role} onMore={() => setSidebarOpen(true)}/>

      <div className="toast-host" role="status">
        {toasts.map(t => (
          <div key={t.id} className="toast">
            {t.msg}
          </div>
        ))}
      </div>
    </div>
  );
};

ReactDOM.createRoot(document.getElementById('root')).render(<App/>);
