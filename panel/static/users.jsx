// Users page — full CRUD via /api/users

// Clipboard helper that works on HTTP too
function copyText(text) {
  if (navigator.clipboard && window.isSecureContext) {
    return navigator.clipboard.writeText(text);
  }
  const el = document.createElement('textarea');
  el.value = text;
  el.style.cssText = 'position:fixed;opacity:0;pointer-events:none';
  document.body.appendChild(el);
  el.focus(); el.select();
  try { document.execCommand('copy'); } catch(e) {}
  document.body.removeChild(el);
  return Promise.resolve();
}

// ── App login credentials (Veil client apps) ─────────────────────────────────

// Inline username + masked password, with reveal / copy. Used in the table.
const AppLoginCell = ({ user, pushToast, compact }) => {
  const [shown, setShown] = React.useState(false);
  const uname = user.vpn_username || '';
  const pw    = user.vpn_password || '';
  if (!uname) return <span style={{color:'var(--muted)', fontSize:12}}>—</span>;
  const stop = (e) => e.stopPropagation();
  return (
    <div onClick={stop} style={{display:'flex', flexDirection:'column', gap:3, minWidth:0}}>
      <div style={{display:'flex', alignItems:'center', gap:5}}>
        <span className="mono" style={{fontSize:12, color:'var(--text-2)'}}>{uname}</span>
        <button className="icon-btn-sm" title="Copy app username"
          onClick={() => copyText(uname).then(() => pushToast('App username copied'))}>
          <Icons.Copy size={16}/>
        </button>
      </div>
      <div style={{display:'flex', alignItems:'center', gap:5}}>
        <span className="mono" style={{fontSize:12, color: shown ? 'var(--accent)' : 'var(--muted)',
                                       letterSpacing: shown ? 0 : 1.5}}>
          {shown ? pw : '••••••••'}
        </span>
        <button className="icon-btn-sm" title={shown ? 'Hide password' : 'Reveal password'}
          onClick={() => setShown(v => !v)}>
          {shown ? <Icons.EyeOff size={16}/> : <Icons.Eye size={16}/>}
        </button>
        <button className="icon-btn-sm" title="Copy app password"
          onClick={() => copyText(pw).then(() => pushToast('App password copied'))}>
          <Icons.Copy size={16}/>
        </button>
        {!compact && (
          <button className="icon-btn-sm" title="Copy username + password"
            onClick={() => copyText(`${uname} / ${pw}`).then(() => pushToast('App login copied'))}>
            <Icons.Key size={16}/>
          </button>
        )}
      </div>
    </div>
  );
};

// Shown right after provisioning so the operator can hand the login over.
const NewUserCredentialsModal = ({ user, onClose, pushToast }) => {
  const uname = user.vpn_username || '';
  const pw    = user.vpn_password || '';
  const both  = `Username: ${uname}\nPassword: ${pw}`;
  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal" role="dialog" aria-modal="true" style={{maxWidth:460}} onClick={e => e.stopPropagation()}>
        <div className="modal-head">
          <div>
            <div className="modal-title">App login created</div>
            <div style={{fontSize:12, color:'var(--muted)', marginTop:2}}>
              Give these to {user.name} — they sign into the Veil app with them.
            </div>
          </div>
          <button className="icon-btn-sm" onClick={onClose}><Icons.X size={16}/></button>
        </div>
        <div className="modal-body">
          {[['Username', uname], ['Password', pw]].map(([label, val]) => (
            <div className="field" key={label}>
              <label className="field-label">{label}</label>
              <div style={{
                display:'flex', alignItems:'center', gap:8,
                background:'var(--surface-2)', border:'1px solid var(--border)',
                borderRadius:'var(--r-md)', padding:'10px 12px',
              }}>
                <span className="mono" style={{flex:1, fontSize:15, letterSpacing:0.5, color:'var(--text)'}}>{val}</span>
                <button className="icon-btn-sm" title={`Copy ${label.toLowerCase()}`}
                  onClick={() => copyText(val).then(() => pushToast(`${label} copied`))}>
                  <Icons.Copy size={16}/>
                </button>
              </div>
            </div>
          ))}
          <div style={{
            background:'var(--surface-2)', border:'1px solid var(--border)', borderRadius:'var(--r-md)',
            padding:'9px 11px', fontSize:12, color:'var(--muted)',
            display:'flex', alignItems:'center', gap:8,
          }}>
            <Icons.Key size={16}/> The password is stored in the panel — you can view or change it any time from Edit user.
          </div>
        </div>
        <div className="modal-foot">
          <button className="btn btn-ghost" onClick={() => copyText(both).then(() => pushToast('Login copied'))}>
            <Icons.Copy size={16}/> Copy both
          </button>
          <button className="btn btn-primary" onClick={onClose}><Icons.Check size={16}/> Done</button>
        </div>
      </div>
    </div>
  );
};

// Full editor used inside EditUserModal.
const AppLoginEditor = ({ user, pushToast }) => {
  const [uname,   setUname]   = React.useState(user.vpn_username || '');
  const [pw,      setPw]      = React.useState(user.vpn_password || '');
  const [shown,   setShown]   = React.useState(false);
  const [editing, setEditing] = React.useState(false);
  const [draftU,  setDraftU]  = React.useState(user.vpn_username || '');
  const [draftP,  setDraftP]  = React.useState(user.vpn_password || '');
  const [busy,    setBusy]    = React.useState(false);
  const [err,     setErr]     = React.useState('');

  const send = (body, okMsg) => {
    setBusy(true); setErr('');
    return fetch(`/api/users/${user.id}/credentials`, {
      method: 'PUT', headers: {'Content-Type':'application/json'},
      body: JSON.stringify(body),
    })
      .then(r => r.json())
      .then(d => {
        setBusy(false);
        if (d.error) { setErr(d.error); return false; }
        setUname(d.vpn_username); setPw(d.vpn_password);
        setDraftU(d.vpn_username); setDraftP(d.vpn_password);
        user.vpn_username = d.vpn_username;      // reflect locally
        user.vpn_password = d.vpn_password;
        pushToast(okMsg);
        return true;
      })
      .catch(() => { setBusy(false); setErr('Request failed'); return false; });
  };

  const apply = () => {
    const body = {};
    if (draftU && draftU !== uname) body.username = draftU;
    if (draftP && draftP !== pw)    body.password = draftP;
    if (!Object.keys(body).length) { setEditing(false); return; }
    send(body, 'App login updated').then(ok => { if (ok) setEditing(false); });
  };

  return (
    <div style={{
      background:'var(--surface-2)', border:'1px solid var(--border)',
      borderRadius:'var(--r-lg)', padding:'12px 14px',
      display:'flex', flexDirection:'column', gap:10, marginTop:2,
    }}>
      <div style={{display:'flex', alignItems:'center', justifyContent:'space-between'}}>
        <div style={{fontSize:13, fontWeight:600, color:'var(--text)'}}>
          App login <span style={{fontWeight:400, color:'var(--muted)'}}>— Veil client sign-in</span>
        </div>
        <button onClick={() => { setEditing(v => !v); setDraftU(uname); setDraftP(pw); setErr(''); }}
          style={{fontSize:12, color:'var(--accent)', background:'none', border:'none', cursor:'pointer', padding:0}}>
          {editing ? 'Cancel' : 'Change'}
        </button>
      </div>

      {err && (
        <div style={{background:'var(--danger-tint)', color:'var(--danger)', borderRadius:'var(--r-md)',
                     padding:'6px 10px', fontSize:12}}>{err}</div>
      )}

      {!editing ? (
        <div className="field-row" style={{marginBottom:0}}>
          <div className="field" style={{marginBottom:0}}>
            <label className="field-label">Username</label>
            <div style={{display:'flex', alignItems:'center', gap:6,
                         background:'var(--surface)', border:'1px solid var(--border)',
                         borderRadius:'var(--r-md)', padding:'7px 10px'}}>
              <span className="mono" style={{flex:1, fontSize:13}}>{uname || '—'}</span>
              <button className="icon-btn-sm" title="Copy username"
                onClick={() => copyText(uname).then(() => pushToast('Username copied'))}>
                <Icons.Copy size={16}/>
              </button>
            </div>
          </div>
          <div className="field" style={{marginBottom:0}}>
            <label className="field-label">Password</label>
            <div style={{display:'flex', alignItems:'center', gap:6,
                         background:'var(--surface)', border:'1px solid var(--border)',
                         borderRadius:'var(--r-md)', padding:'7px 10px'}}>
              <span className="mono" style={{flex:1, fontSize:13,
                     letterSpacing: shown ? 0 : 2, color: shown ? 'var(--text)' : 'var(--muted)'}}>
                {shown ? (pw || '—') : '••••••••'}
              </span>
              <button className="icon-btn-sm" title={shown ? 'Hide' : 'Reveal'} onClick={() => setShown(v => !v)}>
                {shown ? <Icons.EyeOff size={16}/> : <Icons.Eye size={16}/>}
              </button>
              <button className="icon-btn-sm" title="Copy password"
                onClick={() => copyText(pw).then(() => pushToast('Password copied'))}>
                <Icons.Copy size={16}/>
              </button>
            </div>
          </div>
        </div>
      ) : (
        <>
          <div className="field-row" style={{marginBottom:0}}>
            <div className="field" style={{marginBottom:0}}>
              <label className="field-label">Username</label>
              <input className="input mono" style={{fontSize:13}} value={draftU}
                onChange={e => setDraftU(e.target.value.trim())} placeholder="pvb10001"/>
            </div>
            <div className="field" style={{marginBottom:0}}>
              <label className="field-label">Password</label>
              <input className="input mono" style={{fontSize:13}} value={draftP}
                onChange={e => setDraftP(e.target.value.trim())} placeholder="min. 6 characters"/>
            </div>
          </div>
          <div style={{display:'flex', gap:6, justifyContent:'flex-end'}}>
            <button className="btn btn-ghost" style={{fontSize:12, padding:'5px 10px'}}
              disabled={busy} onClick={() => send({regenerate: true}, 'New password generated')}>
              ↻ Random password
            </button>
            <button className="btn btn-primary" style={{fontSize:12, padding:'5px 12px'}}
              disabled={busy || (!draftU && !draftP)} onClick={apply}>
              {busy ? '…' : 'Apply'}
            </button>
          </div>
        </>
      )}

      <div style={{display:'flex', alignItems:'center', justifyContent:'space-between', gap:8}}>
        <span style={{fontSize:12, color:'var(--muted)'}}>
          Changing the password signs the user out of every device.
        </span>
        <button
          onClick={() => copyText(`Username: ${uname}\nPassword: ${pw}`).then(() => pushToast('App login copied'))}
          style={{fontSize:12, color:'var(--accent)', background:'none', border:'none', cursor:'pointer', padding:0, whiteSpace:'nowrap'}}>
          Copy both
        </button>
      </div>
    </div>
  );
};

// ── Reusable multi-select inbound picker (tile grid) ─────────────────────────
const InboundPicker = ({ inboundList, selectedIds, onChange }) => {
  const toggle = (id) => {
    const next = selectedIds.includes(id)
      ? selectedIds.filter(x => x !== id)
      : [...selectedIds, id];
    onChange(next);
  };

  if (!inboundList || inboundList.length === 0) {
    return (
      <div style={{
        padding: '12px 14px', color: 'var(--muted)', fontSize:13,
        border: '1px solid var(--border)', borderRadius: 'var(--r-md)',
        background: 'var(--surface-2)',
      }}>
        No inbounds configured yet — create one in the Inbounds tab first.
      </div>
    );
  }

  return (
    <div style={{
      display: 'grid',
      gridTemplateColumns: 'repeat(auto-fill, minmax(130px, 1fr))',
      gap: 8,
    }}>
      {inboundList.map(ib => {
        const checked = selectedIds.includes(ib.id);
        return (
          <div
            key={ib.id}
            onClick={() => toggle(ib.id)}
            style={{
              display: 'flex', flexDirection: 'column', gap: 6,
              padding: '10px 12px', cursor: 'pointer',
              borderRadius: 'var(--r-md)', userSelect: 'none',
              border: `1.5px solid ${checked ? 'var(--accent)' : 'var(--border)'}`,
              background: checked ? 'var(--accent-tint)' : 'var(--surface-2)',
              transition: 'all 0.12s',
              position: 'relative',
            }}
          >
            {/* Check indicator */}
            {checked && (
              <div style={{
                position: 'absolute', top: 6, right: 6,
                width: 14, height: 14, borderRadius: '50%',
                background: 'var(--accent)',
                display: 'flex', alignItems: 'center', justifyContent: 'center',
              }}>
                <svg width="8" height="6" viewBox="0 0 9 7" fill="none">
                  <path d="M1 3.5L3.5 6L8 1" stroke="white" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round"/>
                </svg>
              </div>
            )}
            <span style={{fontSize: 13, fontWeight: 600, color: checked ? 'var(--text)' : 'var(--text)', lineHeight: 1.2, paddingRight: checked ? 16 : 0}}>
              {ib.tag}
            </span>
            <div style={{display: 'flex', alignItems: 'center', gap: 5, flexWrap: 'wrap'}}>
              <span className={`proto-chip ${(ib.proto||'').toLowerCase()}`} style={{fontSize:12}}>{ib.proto}</span>
              <span style={{color: 'var(--muted)', fontSize:12, fontFamily: 'var(--font-mono)'}}>:{ib.port}</span>
            </div>
            {!ib.enabled && (
              <span style={{fontSize:12, color: 'var(--warn)', background: 'var(--warn-tint)',
                borderRadius: 4, padding: '1px 5px', alignSelf: 'flex-start'}}>off</span>
            )}
          </div>
        );
      })}
    </div>
  );
};

// ── UsersPage ─────────────────────────────────────────────────────────────────
// ── Sortable column header ────────────────────────────────────────────────────
const SortTh = ({ col, label, sort, dir, onSort, className, style }) => {
  const on = sort === col;
  return (
    <th className={className} style={style} aria-sort={on ? (dir === 'asc' ? 'ascending' : 'descending') : undefined}>
      <button className={`sort${on ? ' on' : ''}`} onClick={() => onSort(col)}>{label}
        {on && <Icons.ChevDown size={16} sw={2.4}/>}
      </button>
    </th>
  );
};

const FilterSelect = ({ label, value, onChange, options }) => (
  <select className="select" aria-label={label} value={value} onChange={e => onChange(e.target.value)} style={{width:'auto', flex:'0 1 auto', minWidth:0, borderColor: value ? 'var(--accent)' : 'var(--border)', background:'var(--surface)'}}>
    {options.map(o => <option key={o.value} value={o.value}>{o.label}</option>)}
  </select>
);

// ── How a user's state reads, the same in the table and the side panel ────────
const userEnd = (u) => {
  if (!u.expires) return { text:'Never', color:undefined };
  const d = Math.ceil((new Date(u.expires) - Date.now()) / 86400000);
  return d < 0 ? { text:'Ended', color:'var(--danger)' }
    : d === 0 ? { text:'Today', color:'var(--danger)' }
    : { text:`${d} day${d === 1 ? '' : 's'}`, color: d <= 7 ? 'var(--warn)' : undefined };
};

const usedPct = (u) => u.traffic_limit > 0 ? u.traffic_used / u.traffic_limit * 100 : 0;
const pctTone = (p) => p >= 100 ? ' full' : p >= 85 ? ' high' : '';

const DataMeter = ({ u }) => (
  <div className="meter">
    <div className="meter-meta" style={u.traffic_limit > 0 ? undefined : {marginBottom:0}}><b>{fmtGB(u.traffic_used)}</b><span>{u.traffic_limit > 0 ? `of ${fmtGB(u.traffic_limit)}` : 'Unlimited'}</span></div>
    {u.traffic_limit > 0 && <div className="meter-bar"><div className={`meter-fill${pctTone(usedPct(u))}`} style={{width:`${Math.min(100, usedPct(u))}%`}}/></div>}
  </div>
);

const USER_STATUS = { active:'Active', limit:'Out of data', expired:'Expired', paused:'Paused' };
const UserStatus = ({ status }) => <Badge kind={status}>{USER_STATUS[status] || status}</Badge>;

const UserDetail = ({ u, role, pushToast, onRenew, onEdit, onQr, onCopySub, onCopyAll, onToggle, onDelete }) => {
  const end = userEnd(u), [n, unit] = splitGB(u.traffic_limit > 0 ? Math.max(0, u.traffic_limit - u.traffic_used) : u.traffic_used);
  const speed = u.speed_limit_kbps > 0 ? `${+(u.speed_limit_kbps / 1000).toFixed(1)} Mbps` : 'No limit';
  const via = { sub:'Link only', app:'App only' }[u.access_type] || 'Link and app';
  return (
    <div style={{display:'flex', flexDirection:'column', gap:20}}>
      <div><h2 className="display" style={{margin:0, fontSize:26, overflowWrap:'anywhere'}}>{u.name}</h2>
        <div style={{marginTop:4, color:'var(--muted)', overflowWrap:'anywhere'}}>{u.email}</div>
        <div style={{marginTop:8}}><UserStatus status={u.status}/></div></div>
      <div><span className="display" style={{fontSize:52, lineHeight:1}}>{n}</span><span style={{fontSize:17, color:'var(--muted)'}}> {unit} {u.traffic_limit > 0 ? 'left' : 'used'}</span>
        {u.traffic_limit > 0 && <div className="meter-bar" style={{height:14, marginTop:14, borderRadius:7}}><div className={`meter-fill${pctTone(usedPct(u))}`} style={{borderRadius:0, width:`${Math.min(100, usedPct(u))}%`}}/></div>}</div>
      <dl>
        <div><dt>Expires</dt><dd style={{color:end.color}}>{end.text}</dd></div>
        <div><dt>Devices</dt><dd>{u.ip_limit > 0 ? `Up to ${u.ip_limit}` : 'Any'}</dd></div>
        <div><dt>Speed</dt><dd>{speed}</dd></div>
        <div><dt>Connects by</dt><dd>{via}</dd></div>
      </dl>
      <div><div style={{marginBottom:8, color:'var(--muted)'}}>Can use</div>
        <div style={{display:'flex', flexWrap:'wrap', gap:6}}>
          {(u.inbounds || []).map(ib => <span key={ib.id} className="proto-chip" style={ib.enabled ? undefined : {opacity:.55}} title={`${ib.proto}, port ${ib.port}${ib.enabled ? '' : ', switched off'}`}>{ib.tag}</span>)}
          {!(u.inbounds || []).length && <span>No inbounds yet. Add one under Edit.</span>}
        </div></div>
      {u.vpn_username && <div><div style={{marginBottom:6, color:'var(--muted)'}}>App login</div><AppLoginCell user={u} pushToast={pushToast}/></div>}
      <div className="acts">
        <button className="btn btn-primary wide" onClick={onRenew}>Renew</button>
        <button className="btn" onClick={onCopySub}><Icons.Copy size={18}/>Copy link</button>
        <button className="btn" onClick={onEdit}><Icons.Edit size={18}/>Edit</button>
        <button className="btn" onClick={onQr}><Icons.QR size={18}/>QR code</button>
        <button className="btn" onClick={onCopyAll}><Icons.Link size={18}/>Copy configs</button>
        <button className="btn" onClick={onToggle}><Icons.Power size={18}/>{u.status === 'active' ? 'Pause' : 'Activate'}</button>
        <button className="btn btn-danger" onClick={onDelete}><Icons.Trash size={18}/>Delete</button>
      </div>
    </div>
  );
};

const UsersPage = ({ addOpen, setAddOpen, pushToast, inboundList, role, preset, setHead }) => {
  const isAdmin    = role !== 'reseller';
  const isSuperAdmin = role === 'superadmin';
  const isAdminRole  = role === 'admin';

  // ── data state ──────────────────────────────────────────────────────────────
  const [users,    setUsers]    = React.useState([]);
  const [total,    setTotal]    = React.useState(0);
  const [page,     setPage]     = React.useState(1);
  const [pages,    setPages]    = React.useState(1);
  const [perPage,  setPerPage]  = React.useState(20);

  // ── bulk selection ───────────────────────────────────────────────────────────
  const [selected,     setSelected]     = React.useState(new Set());
  const [bulkModal,    setBulkModal]    = React.useState(null); // null | 'extend'|'set_expiry'|'set_traffic'
  const [bulkBusy,     setBulkBusy]     = React.useState(false);
  const [renewModal,   setRenewModal]   = React.useState(null); // user obj | null

  const toggleSelect = (id) => setSelected(prev => {
    const next = new Set(prev);
    next.has(id) ? next.delete(id) : next.add(id);
    return next;
  });
  const selectAll = () => {
    if (selected.size === users.length) setSelected(new Set());
    else setSelected(new Set(users.map(u => u.id)));
  };
  const clearSelection = () => setSelected(new Set());

  const runBulk = (action, value) => {
    setBulkBusy(true);
    fetch('/api/users/bulk', {
      method: 'POST', headers: {'Content-Type':'application/json'},
      body: JSON.stringify({ ids: [...selected], action, value }),
    })
      .then(r => r.json())
      .then(d => {
        setBulkBusy(false); setBulkModal(null); clearSelection();
        load();
        pushToast(d.error ? d.error : `${d.changed} users updated`);
      })
      .catch(() => { setBulkBusy(false); pushToast('Bulk action failed'); });
  };

  const renewUser = (u, days) => {
    fetch(`/api/users/${u.id}/renew`, {
      method: 'POST', headers: {'Content-Type':'application/json'},
      body: JSON.stringify({ days }),
    })
      .then(r => r.json())
      .then(d => {
        load();
        setRenewModal(null);
        pushToast(d.error ? d.error : `${u.name} renewed +${days} days`);
      });
  };

  // ── filter / sort state ─────────────────────────────────────────────────────
  const [search,        setSearch]        = React.useState((preset && preset.text) || '');
  const [searchInput,   setSearchInput]   = React.useState((preset && preset.text) || '');   // raw input, debounced → search
  const [statusFilter,  setStatusFilter]  = React.useState('');
  const [ownerFilter,   setOwnerFilter]   = React.useState('');
  const [expireFilter,  setExpireFilter]  = React.useState('');
  const [trafficFilter, setTrafficFilter] = React.useState('');
  const [sortCol,       setSortCol]       = React.useState('created');
  const [sortDir,       setSortDir]       = React.useState('desc');

  // ── helpers ──────────────────────────────────────────────────────────────────
  const [adminResellers, setAdminResellers] = React.useState([]);
  const [loading,        setLoading]        = React.useState(true);
  const [qrUser,         setQrUser]         = React.useState(null);
  const [editUser,       setEditUser]       = React.useState(null);
  const [newCreds,       setNewCreds]       = React.useState(null); // just-created user
  const [defaultQuota,   setDefaultQuota]   = React.useState(100);
  const [defaultExpiry,  setDefaultExpiry]  = React.useState(30);
  const [expandedId,     setExpandedId]     = React.useState(null);
  const wide = useWide('(min-width: 1181px)');
  // The side panel always shows someone; the fold-out on small screens may be closed.
  const pickUser = (id) => setExpandedId(prev => !wide && prev === id ? null : id);
  const current  = users.find(u => u.id === expandedId) || (wide ? users[0] : null);

  // A name picked in the search box at the top
  React.useEffect(() => {
    if (!preset || !preset.text) return;
    clearFilters();
    setSearchInput(preset.text); setSearch(preset.text);
  }, [preset && preset.n]);

  // fetch resellers for owner filter (admin/superadmin only)
  React.useEffect(() => {
    if (!isAdmin) return;
    fetch('/api/resellers').then(r => r.json()).then(d => setAdminResellers(d.resellers || [])).catch(() => {});
  }, [role]);

  // fetch default settings
  React.useEffect(() => {
    if (role === 'reseller' || role === 'admin') return;
    fetch('/api/settings').then(r => r.json()).then(d => {
      const s = d.settings || {};
      if (s.default_quota)  setDefaultQuota(Number(s.default_quota));
      if (s.default_expiry) setDefaultExpiry(Number(s.default_expiry));
    }).catch(() => {});
  }, []);

  // debounce search input → search param
  React.useEffect(() => {
    const t = setTimeout(() => setSearch(searchInput), 350);
    return () => clearTimeout(t);
  }, [searchInput]);

  // ── load (called whenever any filter/sort/page changes) ──────────────────────
  const load = (pg, pp) => {
    setLoading(true);
    const p = pg ?? page;
    const params = new URLSearchParams({page: p, per_page: pp !== undefined ? pp : perPage, sort: sortCol, dir: sortDir});
    if (search)        params.set('search',  search);
    if (statusFilter)  params.set('status',  statusFilter);
    if (ownerFilter)   params.set('owner',   ownerFilter);
    if (expireFilter)  params.set('expire',  expireFilter);
    if (trafficFilter) params.set('traffic', trafficFilter);
    fetch(`/api/users?${params}`)
      .then(r => r.json())
      .then(d => {
        setUsers(d.users   || []);
        setTotal(d.total   ?? 0);
        setPage(d.page     ?? 1);
        setPages(d.pages   ?? 1);
        setLoading(false);
      })
      .catch(() => setLoading(false));
  };

  // reset to page 1 and reload when any filter/sort changes
  React.useEffect(() => { setPage(1); load(1); },
    [search, statusFilter, ownerFilter, expireFilter, trafficFilter, sortCol, sortDir]);

  const goToPage = (pg) => {
    const clamped = Math.max(1, Math.min(pages, pg));
    setPage(clamped);
    load(clamped);
  };

  const handleSort = (col) => {
    if (col === sortCol) setSortDir(d => d === 'asc' ? 'desc' : 'asc');
    else { setSortCol(col); setSortDir('asc'); }
  };

  // ── actions ──────────────────────────────────────────────────────────────────
  const toggleStatus = (id, currentStatus) => {
    const newStatus = currentStatus === 'active' ? 'paused' : 'active';
    fetch(`/api/users/${id}`, {
      method: 'PUT', headers: {'Content-Type':'application/json'},
      body: JSON.stringify({status: newStatus})
    })
      .then(r => r.json())
      .then(d => {
        load();
        pushToast(d.xray === 'restarted' ? 'Status updated — Xray restarted' : 'Status updated');
      })
      .catch(() => pushToast('Update failed'));
  };

  const removeUser = (id) => {
    if (!confirm('Delete this user?')) return;
    fetch(`/api/users/${id}`, { method: 'DELETE' })
      .then(r => r.json())
      .then(() => { load(); pushToast('User deleted'); })
      .catch(() => pushToast('Delete failed'));
  };

  const copySub = (u) => {
    const url = u.sub_url || `${window.location.origin}/sub/${u.sub_token}`;
    copyText(url).then(() => pushToast('Subscription URL copied'));
  };

  const copyAllLinks = (u) => {
    const all = (u.links || []).map(l => l.link).join('\n');
    if (!all) return pushToast('No links to copy');
    copyText(all).then(() => pushToast(`${u.links.length} link(s) copied`));
  };

  const hasFilters = search || statusFilter || ownerFilter || expireFilter || trafficFilter;
  const clearFilters = () => {
    setSearchInput(''); setSearch('');
    setStatusFilter(''); setOwnerFilter('');
    setExpireFilter(''); setTrafficFilter('');
  };

  React.useEffect(() => {
    setHead(['Users', hasFilters ? `${total} match${total === 1 ? '' : 'es'}.` : `${total} in total.`]);
  }, [total, hasFilters]);

  const detail = (u) => (
    <UserDetail u={u} role={role} pushToast={pushToast} onRenew={() => setRenewModal(u)} onEdit={() => setEditUser(u)}
      onQr={() => setQrUser(u)} onCopySub={() => copySub(u)} onCopyAll={() => copyAllLinks(u)}
      onToggle={() => toggleStatus(u.id, u.status)} onDelete={() => removeUser(u.id)}/>
  );

  return (
    <div className="page stack">
      <div style={{display:'flex', flexWrap:'wrap', alignItems:'center', gap:10}}>
        <div className="chips" role="group" aria-label="Status">
          {[['','All'],['active','Active'],['limit','Out of data'],['expired','Expired'],['paused','Paused']].map(([v, l]) => (
            <button key={v} className={statusFilter === v ? 'active' : ''} aria-pressed={statusFilter === v} onClick={() => setStatusFilter(v)}>{l}</button>
          ))}
        </div>
        <div className="toolbar-search" style={{flex:'1 1 180px'}}>
          <Icons.Search size={18}/>
          <input value={searchInput} onChange={e => setSearchInput(e.target.value)} aria-label="Filter by name, email or app login" placeholder="Name, email or app login"/>
        </div>
        {isAdmin && (
          <FilterSelect label="Owner" value={ownerFilter} onChange={setOwnerFilter} options={[
            {value:'', label:'All owners'}, {value:'none', label:'No owner (admin)'},
            ...adminResellers.map(r => ({value:String(r.id), label:r.username})),
          ]}/>
        )}
        <FilterSelect label="Expiry" value={expireFilter} onChange={setExpireFilter} options={[
          {value:'', label:'Any expiry'}, {value:'soon', label:'Ends in 7 days'}, {value:'month', label:'Ends in 30 days'},
          {value:'expired', label:'Already ended'}, {value:'no_expiry', label:'Never ends'},
        ]}/>
        <FilterSelect label="Data" value={trafficFilter} onChange={setTrafficFilter} options={[
          {value:'', label:'Any data use'}, {value:'over90', label:'Over 90% used'}, {value:'over75', label:'Over 75% used'},
          {value:'over50', label:'Over 50% used'}, {value:'unlimited', label:'Unlimited'}, {value:'unused', label:'Nothing used'},
        ]}/>
        {hasFilters && <button className="btn btn-lg" onClick={clearFilters}><Icons.X size={16}/>Clear</button>}
      </div>

      <div className="split">
      <section className="card" aria-label="Users" style={{overflow:'hidden'}}>

        {/* ── Bulk action bar ── */}
        {selected.size > 0 && (
          <div style={{
            display:'flex', alignItems:'center', gap:8, padding:'10px 14px',
            background:'var(--accent-tint)',
            flexWrap:'wrap',
          }}>
            <span style={{fontSize:13, fontWeight:600, color:'var(--accent)', marginRight:4}}>
              {selected.size} selected
            </span>
            <button className="btn btn-sm btn-secondary" onClick={() => runBulk('activate')} disabled={bulkBusy}>
              <Icons.Power size={16}/> Activate
            </button>
            <button className="btn btn-sm btn-secondary" onClick={() => runBulk('suspend')} disabled={bulkBusy}>
              <Icons.Lock size={16}/> Suspend
            </button>
            <button className="btn btn-sm btn-secondary" onClick={() => runBulk('reset_traffic')} disabled={bulkBusy}>
              <Icons.Refresh size={16}/> Reset traffic
            </button>
            <button className="btn btn-sm btn-secondary" onClick={() => setBulkModal('extend')} disabled={bulkBusy}>
              <Icons.Calendar size={16}/> Extend expiry
            </button>
            <button className="btn btn-sm btn-secondary" onClick={() => setBulkModal('set_expiry')} disabled={bulkBusy}>
              <Icons.Calendar size={16}/> Set expiry date
            </button>
            <button className="btn btn-sm btn-secondary" onClick={() => setBulkModal('set_traffic')} disabled={bulkBusy}>
              <Icons.Traffic size={16}/> Set traffic
            </button>
            <button className="btn btn-sm btn-ghost" style={{marginLeft:'auto'}} onClick={clearSelection}>
              <Icons.X size={16}/> Clear
            </button>
          </div>
        )}

        <div style={{overflowX:'auto'}}>
          <table className="tbl tbl-users">
            <thead>
              <tr>
                <th style={{width:34, paddingRight:0}}>
                  <input type="checkbox" aria-label="Select all on this page"
                    checked={users.length > 0 && selected.size === users.length}
                    ref={el => { if (el) el.indeterminate = selected.size > 0 && selected.size < users.length; }}
                    onChange={selectAll}/>
                </th>
                <SortTh col="name"    label="User"      sort={sortCol} dir={sortDir} onSort={handleSort}/>
                <SortTh col="traffic" label="Data used" sort={sortCol} dir={sortDir} onSort={handleSort} style={{width:'30%'}}/>
                <SortTh col="expires" label="Expires"   sort={sortCol} dir={sortDir} onSort={handleSort} className="hide-s"/>
                <th className="hide-s">Devices</th>
                <SortTh col="status"  label="Status"    sort={sortCol} dir={sortDir} onSort={handleSort}/>
              </tr>
            </thead>
            <tbody>
              {loading && !users.length && <tr><td colSpan={6}><div className="empty">Loading…</div></td></tr>}
              {users.map(u => {
                const on = wide ? current && current.id === u.id : expandedId === u.id;
                const end = userEnd(u);
                return (
                  <React.Fragment key={u.id}>
                    <tr className={on ? 'on' : ''} style={{cursor:'pointer'}} onClick={() => pickUser(u.id)}>
                      <td style={{paddingRight:0}} onClick={e => e.stopPropagation()}>
                        <input type="checkbox" aria-label={`Select ${u.name}`} checked={selected.has(u.id)} onChange={() => toggleSelect(u.id)}/>
                      </td>
                      <td>
                        <button onClick={e => { e.stopPropagation(); pickUser(u.id); }} aria-expanded={wide ? undefined : on}
                          style={{padding:0, border:0, background:'transparent', textAlign:'left', cursor:'pointer', overflowWrap:'anywhere'}}>
                          <strong style={{fontSize:15}}>{u.name}</strong><br/>
                          <span style={{fontSize:13, color:'var(--muted)'}}>{isAdmin ? (u.owner || 'Admin') : u.email}</span>
                        </button>
                      </td>
                      <td><DataMeter u={u}/></td>
                      <td className="hide-s" style={{fontWeight:600, color:end.color, whiteSpace:'nowrap'}}>{end.text}</td>
                      <td className="hide-s" style={{whiteSpace:'nowrap'}}>{u.ip_limit > 0 ? `Up to ${u.ip_limit}` : 'Any'}</td>
                      <td><UserStatus status={u.status}/></td>
                    </tr>
                    {on && !wide && <tr className="expand-row"><td colSpan={6} style={{padding:20}}><div className="expand">{detail(u)}</div></td></tr>}
                  </React.Fragment>
                );
              })}
              {!loading && users.length === 0 && (
                <tr><td colSpan={6}><div className="empty">
                  {hasFilters ? <><strong>Nobody matches</strong>Change or clear the filters.</> : <><strong>No users yet</strong>Create the first one with New user.</>}
                </div></td></tr>
              )}
            </tbody>
          </table>
        </div>

        {/* ── Pages ── */}
        <div className="pager">
          <label style={{display:'flex', alignItems:'center', gap:8}}>Show
            <select className="select" value={perPage} style={{width:'auto', minHeight:36, padding:'4px 8px'}}
              onChange={e => { const n = Number(e.target.value); setPerPage(n); setPage(1); load(1, n); }}>
              {[10, 20, 30, 40, 50].map(n => <option key={n} value={n}>{n}</option>)}
            </select>
          </label>
          {pages > 1 && (
            <div style={{display:'flex', flexWrap:'wrap', gap:6}}>
              <button className="btn btn-sm" onClick={() => goToPage(page - 1)} disabled={page <= 1}>Back</button>
              {Array.from({length: pages}, (_, i) => i + 1)
                .filter(p => p === 1 || p === pages || Math.abs(p - page) <= 1)
                .map(p => <button key={p} className="btn btn-sm" aria-current={p === page ? 'page' : undefined} onClick={() => goToPage(p)}>{p}</button>)}
              <button className="btn btn-sm" onClick={() => goToPage(page + 1)} disabled={page >= pages}>Next</button>
            </div>
          )}
        </div>
      </section>
      {wide && current && <aside className="card side" aria-label="Selected user">{detail(current)}</aside>}
      </div>

      {addOpen && (
        <AddUserModal
          inboundList={inboundList}
          defaultQuota={defaultQuota}
          defaultExpiry={defaultExpiry}
          role={role}
          adminResellers={adminResellers}
          onClose={() => setAddOpen(false)}
          onCreate={(u, xrayMsg) => {
            load();
            setAddOpen(false);
            setNewCreds(u);
            pushToast(xrayMsg === 'restarted'
              ? `User ${u.name} created — Xray restarted`
              : `User ${u.name} created`);
          }}
        />
      )}

      {newCreds && (
        <NewUserCredentialsModal user={newCreds} pushToast={pushToast}
          onClose={() => setNewCreds(null)}/>
      )}

      {editUser && (
        <EditUserModal
          user={editUser}
          inboundList={inboundList}
          onClose={() => setEditUser(null)}
          onSave={(xrayMsg) => {
            load();
            setEditUser(null);
            pushToast(xrayMsg === 'restarted' ? 'User updated — Xray restarted' : 'User updated');
          }}
          pushToast={pushToast}
        />
      )}

      {qrUser && <QRModal user={qrUser} onClose={() => setQrUser(null)} pushToast={pushToast}/>}

      {bulkModal && (
        <BulkActionModal
          action={bulkModal}
          count={selected.size}
          busy={bulkBusy}
          onConfirm={(value) => runBulk(
            bulkModal === 'extend'     ? 'extend_expiry'  :
            bulkModal === 'set_expiry' ? 'set_expiry'     :
            'set_traffic',
            value
          )}
          onClose={() => setBulkModal(null)}
        />
      )}

      {renewModal && (
        <RenewModal
          user={renewModal}
          onConfirm={(days) => renewUser(renewModal, days)}
          onClose={() => setRenewModal(null)}
        />
      )}
    </div>
  );
};

// ── Access type picker ────────────────────────────────────────────────────────
// Which of the two delivery routes an account may use. Kept as one component so
// the add and edit modals cannot drift apart on the wording — the labels are
// the only explanation the operator gets of what the restriction actually does.
const ACCESS_TYPE_OPTIONS = [
  { val: 'both', label: 'Both',         hint: 'Subscription link and the app' },
  { val: 'sub',  label: 'Subscription', hint: 'Link only, the app cannot sign in' },
  { val: 'app',  label: 'App',          hint: 'App only, the link is switched off' },
];

const AccessTypePicker = ({ value, onChange }) => (
  <div className="field">
    <label className="field-label">Allowed access</label>
    <div style={{display:'flex', gap:8}}>
      {ACCESS_TYPE_OPTIONS.map(opt => (
        <label key={opt.val} style={{
          display:'flex', flexDirection:'column', gap:2, cursor:'pointer', flex:1,
          padding:'8px 11px', borderRadius:'var(--r-md)',
          border:`1.5px solid ${value === opt.val ? 'var(--accent)' : 'var(--border)'}`,
          background: value === opt.val ? 'var(--accent-tint)' : 'var(--surface-2)',
          transition:'all 0.12s',
        }}>
          <span style={{display:'flex', alignItems:'center', gap:7, fontSize:13}}>
            <input type="radio" name={`accessType-${opt.val}-${value}`} value={opt.val}
              checked={value === opt.val}
              onChange={() => onChange(opt.val)}
              style={{accentColor:'var(--accent)'}}/>
            {opt.label}
          </span>
          <span style={{fontSize:12, color:'var(--muted)', paddingLeft:22}}>{opt.hint}</span>
        </label>
      ))}
    </div>
  </div>
);

// ── Add user modal ────────────────────────────────────────────────────────────
const AddUserModal = ({ onClose, onCreate, inboundList, defaultQuota = 100, defaultExpiry = 30, role, adminResellers = [] }) => {
  const isAdminRole = role === 'admin';
  const toExpiryDate = (days) => {
    const d = new Date(); d.setDate(d.getDate() + (days || 30));
    return d.toISOString().split('T')[0];
  };
  const [name,          setName]          = React.useState('');
  const [email,         setEmail]         = React.useState('');
  const [limit,         setLimit]         = React.useState(defaultQuota);
  const [expires,       setExpires]       = React.useState(toExpiryDate(defaultExpiry));
  const [ipLimit,       setIpLimit]       = React.useState(0);
  const [speedLimit,    setSpeedLimit]    = React.useState(0);
  const [selectedIds,   setSelectedIds]   = React.useState([]);
  const [resellerId,    setResellerId]    = React.useState(adminResellers[0]?.id || null);
  const [dateStartMode, setDateStartMode] = React.useState('on_create');
  const [connectDays,   setConnectDays]   = React.useState(defaultExpiry || 30);
  const [accessType,    setAccessType]    = React.useState('both');
  const [saving,        setSaving]        = React.useState(false);
  const [err,           setErr]           = React.useState('');

  React.useEffect(() => {
    if (adminResellers.length > 0 && !resellerId) setResellerId(adminResellers[0].id);
  }, [adminResellers]);

  // Pre-select all enabled inbounds by default
  React.useEffect(() => {
    if (inboundList && inboundList.length > 0 && selectedIds.length === 0) {
      setSelectedIds(inboundList.filter(i => i.enabled !== false).map(i => i.id));
    }
  }, [inboundList]);

  const create = () => {
    if (!name) return;
    if (isAdminRole && !resellerId) { setErr('Select a reseller'); return; }
    setSaving(true); setErr('');
    const body = {
      name, email,
      inbound_ids: selectedIds,
      traffic_limit: Number(limit),
      ip_limit: Number(ipLimit),
      speed_limit_kbps: Math.round(Number(speedLimit) * 1000),
      date_start_mode: dateStartMode,
      access_type: accessType,
    };
    if (dateStartMode === 'on_first_connect') {
      body.connect_days = Number(connectDays) || 30;
    } else {
      body.expires = expires || null;
    }
    if (isAdminRole && resellerId) body.reseller_id = resellerId;
    fetch('/api/users', {
      method: 'POST',
      headers: {'Content-Type':'application/json'},
      body: JSON.stringify(body),
    })
      .then(r => r.json())
      .then(d => {
        setSaving(false);
        if (d.error) { setErr(d.error); return; }
        if (d.user) onCreate(d.user, d.xray);
      })
      .catch(() => setSaving(false));
  };

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal" role="dialog" aria-modal="true" onClick={e => e.stopPropagation()}>
        <div className="modal-head">
          <div>
            <div className="modal-title">New user</div>
            <div style={{fontSize:12, color:'var(--muted)', marginTop:2}}>Assign to one or more inbounds</div>
          </div>
          <button className="icon-btn-sm" onClick={onClose}><Icons.X size={16}/></button>
        </div>
        <div className="modal-body">
          {err && <div style={{background:'var(--danger-tint)', color:'var(--danger)', borderRadius:'var(--r-md)', padding:'8px 12px', fontSize:13, marginBottom:4}}>{err}</div>}
          {isAdminRole && (
            <div className="field">
              <label className="field-label">Reseller</label>
              <select className="input" value={resellerId || ''} onChange={e => setResellerId(+e.target.value)}>
                {adminResellers.length === 0
                  ? <option value="">No resellers — create one first</option>
                  : adminResellers.map(r => <option key={r.id} value={r.id}>{r.username}</option>)
                }
              </select>
            </div>
          )}
          <div className="field-row">
            <div className="field">
              <label className="field-label">Display name</label>
              <input className="input" placeholder="e.g. Alex Kim" value={name} onChange={e => setName(e.target.value)} autoFocus/>
            </div>
            <div className="field">
              <label className="field-label">Email (optional)</label>
              <input className="input" placeholder="alex@example.com" value={email} onChange={e => setEmail(e.target.value)}/>
            </div>
          </div>

          <div className="field">
            <label className="field-label">
              Inbounds
              <span style={{marginLeft:6, fontWeight:400, color:'var(--muted)'}}>
                ({selectedIds.length} selected)
              </span>
            </label>
            <InboundPicker
              inboundList={inboundList}
              selectedIds={selectedIds}
              onChange={setSelectedIds}
            />
          </div>

          <div className="field-row">
            <div className="field">
              <label className="field-label">Data limit in GB, 0 for none</label>
              <input className="input mono" type="number" min={0} value={limit} onChange={e => setLimit(e.target.value)}/>
            </div>
            <div className="field">
              <label className="field-label">Device limit, 0 for none</label>
              <input className="input mono" type="number" min={0} value={ipLimit} onChange={e => setIpLimit(e.target.value)}/>
            </div>
          </div>

          <div className="field">
            <label className="field-label">
              Speed limit in Mbps, 0 for none
            </label>
            <input className="input mono" type="number" min={0} step={0.1} value={speedLimit}
              onChange={e => setSpeedLimit(e.target.value)}
              placeholder="0 = unlimited"/>
          </div>

          <AccessTypePicker value={accessType} onChange={setAccessType}/>

          <div className="field">
            <label className="field-label">Expiry start</label>
            <div style={{display:'flex', gap:10, marginBottom:10}}>
              {[
                { val: 'on_create',        label: 'From creation date' },
                { val: 'on_first_connect', label: 'From first connection' },
              ].map(opt => (
                <label key={opt.val} style={{
                  display:'flex', alignItems:'center', gap:8, cursor:'pointer',
                  padding:'8px 14px', borderRadius:'var(--r-md)',
                  border:`1.5px solid ${dateStartMode === opt.val ? 'var(--accent)' : 'var(--border)'}`,
                  background: dateStartMode === opt.val ? 'var(--accent-tint)' : 'var(--surface-2)',
                  flex:1, fontSize:13, transition:'all 0.12s',
                }}>
                  <input type="radio" name="dateStartMode" value={opt.val}
                    checked={dateStartMode === opt.val}
                    onChange={() => setDateStartMode(opt.val)}
                    style={{accentColor:'var(--accent)'}}/>
                  {opt.label}
                </label>
              ))}
            </div>
            {dateStartMode === 'on_create'
              ? <input className="input mono" type="date" value={expires} onChange={e => setExpires(e.target.value)}/>
              : (
                <div style={{display:'flex', alignItems:'center', gap:10}}>
                  <input className="input mono" type="number" min={1} value={connectDays}
                    onChange={e => setConnectDays(e.target.value)}
                    style={{width:100}}/>
                  <span style={{fontSize:13, color:'var(--muted)'}}>days from first VPN connection</span>
                </div>
              )
            }
          </div>

          <div style={{
            background:'var(--surface-2)', border:'1px solid var(--border)', borderRadius:'var(--r-md)',
            padding:'9px 11px', fontSize:12, color:'var(--muted)', fontFamily:'var(--font-mono)',
            display:'flex', alignItems:'center', gap:8, marginTop:2,
          }}>
            <Icons.Key size={16}/> UUID · subscription URL · app login (pvb…) all generated automatically
          </div>
        </div>
        <div className="modal-foot">
          <button className="btn btn-ghost" onClick={onClose}>Cancel</button>
          <button className="btn btn-primary" onClick={create} disabled={!name || saving}>
            <Icons.Check size={16}/> {saving ? 'Creating…' : 'Create user'}
          </button>
        </div>
      </div>
    </div>
  );
};

// ── Edit user modal ───────────────────────────────────────────────────────────
const EditUserModal = ({ user, onClose, onSave, inboundList, pushToast }) => {
  const [name,        setName]        = React.useState(user.name || '');
  const [email,       setEmail]       = React.useState(user.email || '');
  const [status,      setStatus]      = React.useState(user.status || 'active');
  const [limit,       setLimit]       = React.useState(user.traffic_limit || 100);
  const [ipLimit,     setIpLimit]     = React.useState(user.ip_limit || 0);
  const [speedLimit,  setSpeedLimit]  = React.useState(((user.speed_limit_kbps || 0) / 1000) || 0);
  const [expires,     setExpires]     = React.useState(user.expires || '');
  const [subNote,     setSubNote]     = React.useState(user.sub_note || '');
  const [accessType,  setAccessType]  = React.useState(user.access_type || 'both');
  const [usedReset,   setUsedReset]   = React.useState(false);
  const [selectedIds, setSelectedIds] = React.useState(user.inbound_ids || []);
  const [saving,      setSaving]      = React.useState(false);

  // Access control
  const [accessMode,    setAccessMode]    = React.useState(user.access_mode    || 'none');
  const [accessDomains, setAccessDomains] = React.useState((user.access_domains || []).join('\n'));
  const [accessIps,     setAccessIps]     = React.useState((user.access_ips     || []).join('\n'));

  // UUID change
  const [editingUuid, setEditingUuid] = React.useState(false);
  const [newUuid,     setNewUuid]     = React.useState(user.uuid || '');
  const [uuidSaving,  setUuidSaving]  = React.useState(false);

  const changeUuid = () => {
    if (!newUuid || newUuid === user.uuid) return;
    setUuidSaving(true);
    fetch(`/api/users/${user.id}/uuid`, {
      method: 'PUT', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ uuid: newUuid }),
    })
      .then(r => r.json())
      .then(d => {
        setUuidSaving(false);
        if (d.error) { pushToast('UUID error: ' + d.error); return; }
        pushToast('UUID updated — Xray restarted');
        setEditingUuid(false);
        user.uuid = d.uuid; // reflect locally
      })
      .catch(() => { setUuidSaving(false); pushToast('UUID change failed'); });
  };

  const genNewUuid = () => {
    fetch('/api/uuid').then(r => r.json()).then(d => setNewUuid(d.uuid));
  };

  const [subToken, setSubToken] = React.useState(user.sub_token || '');
  const [subUrl, setSubUrl] = React.useState(user.sub_url || '');
  const [subUrls, setSubUrls] = React.useState(user.sub_urls || []);

  const resetSubToken = () => {
    fetch(`/api/users/${user.id}/reset-sub`, { method: 'POST' })
      .then(r => r.json())
      .then(d => {
        if (d.sub_token) {
          setSubToken(d.sub_token);
          if (d.sub_url) setSubUrl(d.sub_url);
          if (d.sub_urls) setSubUrls(d.sub_urls);
          pushToast('Subscription token regenerated');
        }
      })
      .catch(() => pushToast('Reset failed'));
  };

  const save = () => {
    setSaving(true);
    const body = {
      name, email, status,
      traffic_limit: Number(limit),
      ip_limit: Number(ipLimit),
      speed_limit_kbps: Math.round(Number(speedLimit) * 1000),
      inbound_ids: selectedIds,
      expires: expires || null,
      sub_note: subNote || null,
      access_type:    accessType,
      access_mode:    accessMode,
      access_domains: accessDomains.split('\n').map(s=>s.trim()).filter(Boolean),
      access_ips:     accessIps.split('\n').map(s=>s.trim()).filter(Boolean),
    };
    if (usedReset) body.traffic_used = 0;
    fetch(`/api/users/${user.id}`, {
      method: 'PUT',
      headers: {'Content-Type':'application/json'},
      body: JSON.stringify(body)
    })
      .then(r => r.json())
      .then(d => {
        setSaving(false);
        if (d.error) { pushToast(d.error); return; }
        onSave(d.xray);
      })
      .catch(() => setSaving(false));
  };

  const STATUSES = ['active','paused','limit','expired'];

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal" role="dialog" aria-modal="true" onClick={e => e.stopPropagation()}>
        <div className="modal-head">
          <div>
            <div className="modal-title">Edit user</div>
            <div style={{fontSize:12, color:'var(--muted)', marginTop:2}}>
              <span className="mono" style={{fontSize:12}}>{user.uuid}</span>
            </div>
          </div>
          <button className="icon-btn-sm" onClick={onClose}><Icons.X size={16}/></button>
        </div>
        <div className="modal-body">
          <div className="field-row">
            <div className="field">
              <label className="field-label">Display name</label>
              <input className="input" value={name} onChange={e => setName(e.target.value)} autoFocus/>
            </div>
            <div className="field">
              <label className="field-label">Email</label>
              <input className="input" value={email} onChange={e => setEmail(e.target.value)} placeholder="optional"/>
            </div>
          </div>

          {/* UUID field */}
          <div className="field">
            <label className="field-label" style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
              <span>Xray UUID</span>
              <button onClick={() => { setEditingUuid(v => !v); setNewUuid(user.uuid); }}
                style={{ fontSize:12, color: 'var(--accent)', background: 'none', border: 'none', cursor: 'pointer', padding: 0 }}>
                {editingUuid ? 'Cancel' : 'Change'}
              </button>
            </label>
            {!editingUuid ? (
              <div style={{
                fontFamily: 'var(--font-mono)', fontSize:12, padding: '7px 10px',
                background: 'var(--surface-2)', border: '1px solid var(--border)',
                borderRadius: 'var(--r-md)', color: 'var(--muted)',
              }}>{user.uuid}</div>
            ) : (
              <div style={{ display: 'flex', gap: 6 }}>
                <input className="input mono" style={{ flex: 1, fontSize: 12 }}
                  value={newUuid} onChange={e => setNewUuid(e.target.value)}
                  placeholder="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"/>
                <button className="btn btn-ghost" style={{ fontSize:12, padding: '5px 8px' }}
                  onClick={genNewUuid} title="Generate new UUID">↻</button>
                <button className="btn btn-primary" style={{ fontSize:12, padding: '5px 10px' }}
                  onClick={changeUuid} disabled={uuidSaving || !newUuid || newUuid === user.uuid}>
                  {uuidSaving ? '…' : 'Apply'}
                </button>
              </div>
            )}
            {editingUuid && (
              <div style={{ fontSize:12, color: 'var(--warn)', marginTop: 3 }}>
                Changing UUID will invalidate the user's existing client configs — they must reimport.
              </div>
            )}
          </div>

          {/* App login credentials */}
          <AppLoginEditor user={user} pushToast={pushToast}/>
          {accessType === 'sub' && (
            <div style={{fontSize:12, color:'var(--warn)', marginTop:-6, marginBottom:10}}>
              Disabled — this account is set to Subscription only, so the app refuses these credentials.
            </div>
          )}

          <div className="field">
            <label className="field-label">Status</label>
            <div className="proto-pick">
              {STATUSES.map(s => (
                <button key={s} className={status === s ? 'active' : ''} onClick={() => setStatus(s)}>
                  {s[0].toUpperCase()+s.slice(1)}
                </button>
              ))}
            </div>
          </div>

          <div className="field">
            <label className="field-label">
              Inbounds
              <span style={{marginLeft:6, fontWeight:400, color:'var(--muted)'}}>
                ({selectedIds.length} selected)
              </span>
            </label>
            <InboundPicker
              inboundList={inboundList}
              selectedIds={selectedIds}
              onChange={setSelectedIds}
            />
          </div>

          <div className="field-row">
            <div className="field">
              <label className="field-label">Data limit in GB, 0 for none</label>
              <input className="input mono" type="number" min={0} value={limit} onChange={e => setLimit(e.target.value)}/>
            </div>
            <div className="field">
              <label className="field-label">Device limit, 0 for none</label>
              <input className="input mono" type="number" min={0} value={ipLimit} onChange={e => setIpLimit(e.target.value)}/>
            </div>
          </div>

          <div className="field">
            <label className="field-label">
              Speed limit in Mbps, 0 for none
            </label>
            <input className="input mono" type="number" min={0} step={0.1} value={speedLimit}
              onChange={e => setSpeedLimit(e.target.value)}
              placeholder="0 = unlimited"/>
          </div>

          <AccessTypePicker value={accessType} onChange={setAccessType}/>

          <div className="field">
            <label className="field-label">Expiry date</label>
            <input className="input mono" type="date" value={expires} onChange={e => setExpires(e.target.value)}/>
          </div>

          {/* Subscription URL */}
          {subUrl && (
            <div className="field">
              <label className="field-label">Subscription URL</label>
              <div style={{
                display:'flex', alignItems:'center', gap:6,
                background:'var(--surface-2)', border:'1px solid var(--border)',
                borderRadius:'var(--r-md)', padding:'7px 10px',
              }}>
                <span style={{
                  flex:1, fontSize:12, fontFamily:'var(--font-mono)',
                  color:'var(--text-2)', overflow:'hidden', textOverflow:'ellipsis',
                  whiteSpace:'nowrap',
                }}>{subUrl}</span>
                <button className="icon-btn-sm" title="Copy subscription URL" onClick={() => {
                  copyText(subUrl).then(() => pushToast('Subscription URL copied'));
                }}><Icons.Copy size={16}/></button>
                <a href={subUrl} target="_blank" rel="noreferrer" className="icon-btn-sm" title="Open in new tab"
                   style={{display:'flex', alignItems:'center', justifyContent:'center'}}>
                  <Icons.Up size={16} style={{transform:'rotate(45deg)'}}/>
                </a>
              </div>
              <div style={{display:'flex', alignItems:'center', justifyContent:'space-between', marginTop:4}}>
                <span style={{fontSize:12, color: accessType === 'app' ? 'var(--warn)' : 'var(--muted)'}}>
                  {accessType === 'app'
                    ? 'Switched off, because this account may only use the app'
                    : 'Import into your client app for automatic config updates'}
                </span>
                <button
                  onClick={resetSubToken}
                  style={{fontSize:12, color:'var(--warn)', background:'none', border:'none', cursor:'pointer', padding:0}}
                  title="Regenerate token — invalidates the current URL"
                >↻ Regenerate</button>
              </div>
            </div>
          )}

          {/* Sub info note */}
          <div className="field">
            <label className="field-label">
              Subscription info note
              <span style={{marginLeft:6, fontWeight:400, color:'var(--muted)'}}>shown in client app</span>
            </label>
            <input
              className="input"
              placeholder="e.g. Contact @admin · expires soon"
              value={subNote}
              onChange={e => setSubNote(e.target.value)}
            />
            <div style={{fontSize:12, color:'var(--muted)', marginTop:3}}>
              Appears as an extra entry in the subscription list alongside remaining data &amp; days.
            </div>
          </div>

          {/* Reset traffic */}
          <div style={{
            display:'flex', alignItems:'center', justifyContent:'space-between',
            padding:'10px 12px', background:'var(--surface-2)', border:'1px solid var(--border)',
            borderRadius:'var(--r-md)', marginTop:2
          }}>
            <div>
              <div style={{fontSize:13, fontWeight:500}}>Reset traffic counter</div>
              <div style={{fontSize:12, color:'var(--muted)', marginTop:2}}>
                Currently {user.traffic_used} GB used
              </div>
            </div>
            <div className={`switch ${usedReset ? 'on' : ''}`} onClick={() => setUsedReset(r => !r)}/>
          </div>

          {/* Access control */}
          <div style={{
            background:'var(--surface-2)', border:'1px solid var(--border)',
            borderRadius:'var(--r-lg)', padding:'12px 14px',
            display:'flex', flexDirection:'column', gap:10, marginTop:2,
          }}>
            <div style={{fontSize:13, fontWeight:600, color:'var(--text)'}}>Access Control</div>

            <div className="field" style={{marginBottom:0}}>
              <label className="field-label">Filter mode</label>
              <div className="proto-pick">
                {[['none','Disabled'],['blacklist','Blacklist'],['whitelist','Whitelist']].map(([v,l]) => (
                  <button key={v} className={accessMode===v?'active':''} onClick={() => setAccessMode(v)}>{l}</button>
                ))}
              </div>
              {accessMode === 'none' && (
                <span className="field-hint">No filtering — user can reach all destinations.</span>
              )}
              {accessMode === 'blacklist' && (
                <span className="field-hint">Block listed domains / IPs. Everything else is allowed.</span>
              )}
              {accessMode === 'whitelist' && (
                <span className="field-hint">Only listed domains / IPs are reachable. Everything else is blocked. Server IP and public DNS (8.8.8.8, 1.1.1.1) are auto-allowed.</span>
              )}
            </div>

            {accessMode !== 'none' && (<>
              <div className="field" style={{marginBottom:0}}>
                <label className="field-label">Domains <span style={{fontWeight:400,color:'var(--muted)'}}>one per line</span></label>
                <textarea
                  className="input"
                  rows={4}
                  style={{fontFamily:'var(--font-mono)',fontSize:12,resize:'vertical'}}
                  placeholder={'example.com\ngeosite:category-ads-all'}
                  value={accessDomains}
                  onChange={e => setAccessDomains(e.target.value)}
                />
              </div>
              <div className="field" style={{marginBottom:0}}>
                <label className="field-label">IPs / CIDRs <span style={{fontWeight:400,color:'var(--muted)'}}>one per line</span></label>
                <textarea
                  className="input"
                  rows={3}
                  style={{fontFamily:'var(--font-mono)',fontSize:12,resize:'vertical'}}
                  placeholder={'192.168.1.0/24\ngeoip:ir'}
                  value={accessIps}
                  onChange={e => setAccessIps(e.target.value)}
                />
              </div>
            </>)}
          </div>
        </div>
        <div className="modal-foot">
          <button className="btn btn-ghost" onClick={onClose}>Cancel</button>
          <button className="btn btn-primary" onClick={save} disabled={!name || saving}>
            <Icons.Check size={16}/> {saving ? 'Saving…' : 'Save changes'}
          </button>
        </div>
      </div>
    </div>
  );
};

// ── QR / config modal ─────────────────────────────────────────────────────────
const QRModal = ({ user, onClose, pushToast }) => {
  const [activeLink, setActiveLink] = React.useState(
    (user.links && user.links.length > 0) ? user.links[0].link : (user.link || '')
  );
  const [activeTag, setActiveTag] = React.useState(
    (user.links && user.links.length > 0) ? user.links[0].tag : ''
  );

  // Use server-provided sub_urls (includes all relays); fall back gracefully
  const subUrls = user.sub_urls && user.sub_urls.length > 0
    ? user.sub_urls
    : (user.sub_url ? [{ name: 'Primary', url: user.sub_url }] : []);
  const [activeSubUrl, setActiveSubUrl] = React.useState(
    subUrls.length > 0 ? subUrls[0].url : ''
  );

  const allLinks = user.links && user.links.length > 0
    ? user.links
    : (user.link ? [{ tag: user.proto || 'link', link: user.link }] : []);

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal" role="dialog" aria-modal="true" onClick={e => e.stopPropagation()} style={{width:440}}>
        <div className="modal-head">
          <div>
            <div className="modal-title">Client configs</div>
            <div style={{fontSize:12, color:'var(--muted)', marginTop:2}}>{user.name}</div>
          </div>
          <button className="icon-btn-sm" onClick={onClose}><Icons.X size={16}/></button>
        </div>
        <div className="modal-body" style={{alignItems:'center', gap:14}}>

          {/* Inbound selector tabs (if multiple) */}
          {allLinks.length > 1 && (
            <div style={{display:'flex', gap:6, flexWrap:'wrap', width:'100%'}}>
              {allLinks.map(l => (
                <button
                  key={l.tag}
                  onClick={() => { setActiveLink(l.link); setActiveTag(l.tag); }}
                  style={{
                    padding:'4px 10px', borderRadius:'var(--r-sm)', fontSize:12, fontWeight:500,
                    cursor:'pointer', border:'1px solid var(--border)',
                    background: activeTag === l.tag ? 'var(--fill)' : 'var(--surface-2)',
                    color: activeTag === l.tag ? '#fff' : 'var(--text-2)',
                    transition:'all 0.12s',
                  }}
                >
                  {l.tag}
                </button>
              ))}
            </div>
          )}

          {/* QR code */}
          {activeLink ? (
            <>
              <div className="qr-box">
                <FakeQR seed={activeLink || user.uuid || String(user.id)} size={220}/>
              </div>
              <div style={{
                width:'100%',
                background:'var(--surface-2)', border:'1px solid var(--border)', borderRadius:'var(--r-md)',
                padding:'10px 12px', fontSize:12,
                color:'var(--text-2)', wordBreak:'break-all', display:'flex', alignItems:'flex-start', gap:8
              }}>
                <span style={{flex:1}}>{activeLink}</span>
                <button className="icon-btn-sm" onClick={() => {
                  copyText(activeLink).then(() => pushToast('Config copied'));
                }} title="Copy"><Icons.Copy size={16}/></button>
              </div>
            </>
          ) : (
            <div style={{padding:32, textAlign:'center', color:'var(--muted)', fontSize:13}}>
              No configs — assign this user to an inbound first
            </div>
          )}

          {/* Subscription URLs + QR */}
          {subUrls.length > 0 && (
            <div style={{
              width:'100%', borderTop:'1px solid var(--border-soft)', paddingTop:14,
              display:'flex', flexDirection:'column', gap:10,
            }}>
              <div style={{display:'flex', alignItems:'center', justifyContent:'space-between', flexWrap:'wrap', gap:6}}>
                <div style={{fontSize:12, fontWeight:600, color:'var(--text-2)'}}>
                  Subscription
                </div>
                {/* Relay selector tabs */}
                {subUrls.length > 1 && (
                  <div style={{display:'flex', gap:4}}>
                    {subUrls.map((s, i) => (
                      <button key={i} onClick={() => setActiveSubUrl(s.url)} style={{
                        padding:'2px 8px', borderRadius:'var(--r-sm)', fontSize:12, fontWeight:500, cursor:'pointer',
                        border:'1px solid var(--border)',
                        background: activeSubUrl === s.url ? 'var(--fill)' : 'var(--surface-2)',
                        color: activeSubUrl === s.url ? '#fff' : 'var(--text-2)',
                      }}>{s.name}</button>
                    ))}
                  </div>
                )}
              </div>
              <div style={{display:'flex', gap:14, alignItems:'flex-start'}}>
                {/* Sub QR */}
                <div style={{
                  background:'#fff', borderRadius:'var(--r-md)', padding:8,
                  flexShrink:0, border:'1px solid var(--border)',
                }}>
                  <FakeQR seed={activeSubUrl} size={90}/>
                </div>
                {/* Sub URL + info */}
                <div style={{flex:1, minWidth:0, display:'flex', flexDirection:'column', gap:6}}>
                  <div style={{
                    display:'flex', alignItems:'center', gap:6,
                    background:'var(--surface-2)', border:'1px solid var(--border)',
                    borderRadius:'var(--r-md)', padding:'7px 10px', minWidth:0,
                  }}>
                    <span style={{
                      flex:1, minWidth:0, fontSize:12, fontFamily:'var(--font-mono)',
                      color:'var(--accent)', overflow:'hidden', textOverflow:'ellipsis', whiteSpace:'nowrap',
                    }}>{activeSubUrl}</span>
                    <button className="icon-btn-sm" title="Copy" onClick={() => {
                      copyText(activeSubUrl).then(() => pushToast('Subscription URL copied'));
                    }}><Icons.Copy size={16}/></button>
                  </div>
                  <div style={{fontSize:12, color:'var(--muted)'}}>
                    Paste into your client for automatic updates · updates every 12 h
                    {subUrls.length > 1 && <span style={{marginLeft:6, color:'var(--accent)'}}>· {subUrls.length} URLs available</span>}
                  </div>
                  {/* Copy all URLs */}
                  {subUrls.length > 1 && (
                    <button className="btn btn-ghost" style={{fontSize:12, padding:'3px 8px', alignSelf:'flex-start'}}
                      onClick={() => copyText(subUrls.map(s => s.url).join('\n')).then(() => pushToast('All sub URLs copied'))}>
                      <Icons.Copy size={16}/> Copy all
                    </button>
                  )}
                </div>
              </div>
            </div>
          )}
        </div>
        <div className="modal-foot">
          <button className="btn btn-ghost" onClick={onClose}>Close</button>
          {allLinks.length > 1 && (
            <button className="btn btn-ghost" onClick={() => {
              const all = allLinks.map(l => l.link).join('\n');
              copyText(all).then(() => pushToast(`${allLinks.length} links copied`));
            }}><Icons.Copy size={16}/> Copy all</button>
          )}
          {activeLink && (
            <button className="btn btn-primary" onClick={() => {
              copyText(activeLink).then(() => pushToast('Config copied to clipboard'));
            }}><Icons.Copy size={16}/> Copy config</button>
          )}
        </div>
      </div>
    </div>
  );
};

// ── Bulk action modal ─────────────────────────────────────────────────────────
const BulkActionModal = ({ action, count, busy, onConfirm, onClose }) => {
  const isExtend    = action === 'extend';
  const isSetExpiry = action === 'set_expiry';
  const isSetTraffic = action === 'set_traffic';

  const [days,    setDays]    = React.useState(30);
  const [date,    setDate]    = React.useState(() => {
    const d = new Date(); d.setMonth(d.getMonth() + 1);
    return d.toISOString().split('T')[0];
  });
  const [gb, setGb] = React.useState(100);

  const title = isExtend ? 'Extend expiry' : isSetExpiry ? 'Set expiry date' : 'Set traffic limit';

  const handleConfirm = () => {
    if (isExtend)     onConfirm(Number(days));
    if (isSetExpiry)  onConfirm(date);
    if (isSetTraffic) onConfirm(Number(gb));
  };

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal" role="dialog" aria-modal="true" style={{maxWidth:380}} onClick={e => e.stopPropagation()}>
        <div className="modal-head">
          <div>
            <div className="modal-title">{title}</div>
            <div style={{fontSize:12, color:'var(--muted)', marginTop:2}}>Applies to {count} selected user{count !== 1 ? 's' : ''}</div>
          </div>
          <button className="icon-btn-sm" onClick={onClose}><Icons.X size={16}/></button>
        </div>
        <div className="modal-body">
          {isExtend && (
            <div className="field">
              <label className="field-label">Days to add</label>
              <input className="input" type="number" min={1} value={days}
                onChange={e => setDays(e.target.value)} autoFocus/>
              <span style={{fontSize:12, color:'var(--muted)', marginTop:4}}>
                Adds days to current expiry (or from today if already expired)
              </span>
            </div>
          )}
          {isSetExpiry && (
            <div className="field">
              <label className="field-label">New expiry date</label>
              <input className="input" type="date" value={date}
                onChange={e => setDate(e.target.value)} autoFocus/>
            </div>
          )}
          {isSetTraffic && (
            <div className="field">
              <label className="field-label">Traffic limit (GB)</label>
              <input className="input" type="number" min={1} value={gb}
                onChange={e => setGb(e.target.value)} autoFocus/>
              <span style={{fontSize:12, color:'var(--muted)', marginTop:4}}>
                Sets a new limit and resets used traffic to 0
              </span>
            </div>
          )}
        </div>
        <div className="modal-foot">
          <button className="btn btn-ghost" onClick={onClose} disabled={busy}>Cancel</button>
          <button className="btn btn-primary" onClick={handleConfirm} disabled={busy}>
            {busy ? 'Applying…' : `Apply to ${count} user${count !== 1 ? 's' : ''}`}
          </button>
        </div>
      </div>
    </div>
  );
};

// ── Renew modal ───────────────────────────────────────────────────────────────
const RenewModal = ({ user, onConfirm, onClose }) => {
  const [days, setDays] = React.useState(30);
  const [busy, setBusy] = React.useState(false);

  const handle = () => {
    setBusy(true);
    Promise.resolve(onConfirm(Number(days))).finally(() => setBusy(false));
  };

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal" role="dialog" aria-modal="true" style={{maxWidth:360}} onClick={e => e.stopPropagation()}>
        <div className="modal-head">
          <div>
            <div className="modal-title">Renew user</div>
            <div style={{fontSize:12, color:'var(--muted)', marginTop:2}}>{user.name}</div>
          </div>
          <button className="icon-btn-sm" onClick={onClose}><Icons.X size={16}/></button>
        </div>
        <div className="modal-body">
          <div className="field">
            <label className="field-label">Days to add</label>
            <div style={{display:'flex', gap:6, flexWrap:'wrap', marginBottom:8}}>
              {[7, 14, 30, 60, 90].map(d => (
                <button key={d} onClick={() => setDays(d)}
                  className={days === d ? 'btn btn-primary btn-sm' : 'btn btn-secondary btn-sm'}
                  style={{minWidth:44}}>
                  {d}d
                </button>
              ))}
            </div>
            <input className="input" type="number" min={1} value={days}
              onChange={e => setDays(Number(e.target.value))}/>
            <span style={{fontSize:12, color:'var(--muted)', marginTop:4}}>
              Added from today if expired, or appended to current expiry
            </span>
          </div>
        </div>
        <div className="modal-foot">
          <button className="btn btn-ghost" onClick={onClose} disabled={busy}>Cancel</button>
          <button className="btn btn-primary" onClick={handle} disabled={busy}>
            {busy ? 'Renewing…' : `Renew +${days} days`}
          </button>
        </div>
      </div>
    </div>
  );
};

Object.assign(window, { UsersPage, AddUserModal, EditUserModal, QRModal, copyText, InboundPicker });
