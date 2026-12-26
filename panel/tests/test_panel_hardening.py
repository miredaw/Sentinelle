"""Exits, permissions, login throttling and backups.

Uses the panel's own database file, so run it on a copy of the panel folder that
has no instance/panel.db — it refuses to touch an existing one. Xray is never
started; set XRAY_TEST_BIN to a binary to include the checks that need its
`run -test`.
"""
import os, sys, json, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
os.chdir(ROOT)
if os.path.exists(os.path.join(ROOT, 'instance', 'panel.db')):
    sys.exit('instance/panel.db exists — run this on a copy without it')

import app as p  # noqa: E402

fails = []


def check(label, cond):
    print(('  ok  ' if cond else 'FAIL  ') + label)
    if not cond:
        fails.append(label)


p._startup_ensure_binaries = lambda: None
os.environ['ADMIN_PASSWORD'] = 'test-only-pass'
p.init_db()
ctx = p.app.app_context(); ctx.push()
db = p.db


def inbound(tag, port, **s):
    ib = p.Inbound(tag=tag, protocol='vless', transport='tcp', port=port)
    ib.set_settings(s); db.session.add(ib); db.session.commit()
    return ib


def server(name, ip, uid):
    s = p.Server(name=name, ip=ip, region='x', code='IR', server_type='out')
    s.set_settings({'out_proxy_port': 2053, 'out_proxy_uuid': uid, 'out_proxy_protocol': 'vless'})
    db.session.add(s); db.session.commit()
    return s


def user(name, rid=None, **kw):
    u = p.User(name=name, reseller_id=rid, traffic_limit=kw.pop('traffic_limit', 10),
               status=kw.pop('status', 'active'), **kw)
    db.session.add(u); db.session.commit()
    return u


def rules():
    return p.build_config()['routing']['rules']


def exit_of(tag, **match):
    """Outbound of the first rule matching this inbound with no other condition."""
    for r in rules():
        if tag in r.get('inboundTag', []) and not ({'domain', 'ip', 'user', 'source'} & set(r)):
            return r.get('outboundTag') or 'balancer:' + r['balancerTag']
    return 'direct'


U1, U2 = '11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222'
s1, s2 = server('ir', '127.0.0.1', U1), server('de', '127.0.0.2', U2)
plain = inbound('plain', 30001)
bound = inbound('bound', 30002, out_server_id=str(s1.id))
gone  = inbound('gone', 30003, out_server_id='999')

print('exits')
check('no out server → direct', exit_of('plain') == 'direct')
check('bound inbound uses its server', exit_of('bound') == f'out-proxy-{s1.id}')
check('missing server blocks instead of leaking', exit_of('gone') == 'blocked')
check('private ranges are blocked', any(r.get('ip') == ['geoip:private'] and r['outboundTag'] == 'blocked' for r in rules()))
w = user('white', access_mode='whitelist', access_domains='["domain:enamad.ir"]')
w.inbounds = [bound, plain]; db.session.commit()
first = next(r for r in rules() if r.get('domain') == ['domain:enamad.ir'])
check('whitelisted domain keeps the inbound exit',
      first['outboundTag'] == f'out-proxy-{s1.id}' and first['inboundTag'] == ['bound'])
check('whitelist does not open loopback', not any('127.0.0.1' in r.get('ip', []) for r in rules()))
if os.environ.get('XRAY_TEST_BIN'):
    p.set_setting('xray_binary', os.environ['XRAY_TEST_BIN'])
have_xray = os.path.isfile(p.get_setting('xray_binary', p.DEFAULT_BIN))
print('  (xray binary present: %s)' % have_xray)
check('Xray loads it', p._xray_config_problem(p.build_config()) is None)

print('\nactive outbounds')
p.set_setting('active_outbound_server_ids', json.dumps([str(s2.id)]))
check('one active server', exit_of('plain') == f'out-proxy-{s2.id}')
check('bound inbound is not moved', exit_of('bound') == f'out-proxy-{s1.id}')
p.set_setting('active_outbound_server_ids', json.dumps([str(s1.id), str(s2.id)]))
cfg = p.build_config()
check('two active servers are balanced', exit_of('plain') == 'balancer:out-balancer')
check('selector names exactly the two copies',
      sorted(o['tag'] for o in cfg['outbounds'] if any(o['tag'].startswith(x) for x in cfg['routing']['balancers'][0]['selector']))
      == [f'balanced-{s1.id}-end', f'balanced-{s2.id}-end'])
check('Xray loads the balancer', p._xray_config_problem(cfg) is None)
p.set_setting('active_outbound_server_ids', '["999"]')
check('a deleted active server is ignored', exit_of('plain') == 'direct')
p.init_db()
check('old clicks are cleared only once', p._active_outbound_ids() == ['999'])
p.set_setting('active_outbound_server_ids', '[]')

print('\napplying')
calls = []
real = p.xray_status, p.xray_start, p.xray_stop
p.xray_status = lambda: ('running', 1)
p.xray_stop   = lambda: calls.append('stop')
p.xray_start  = lambda cfg=None: (calls.append('start'), (True, 'x'))[1]
p._running_config = p.build_config()
check('same config does not restart', p.apply_config() == (True, 'unchanged') and calls == [])
plain.enabled = False; db.session.commit()
check('changed config restarts', p.apply_config() == (True, 'restarted') and calls == ['stop', 'start'])
plain.enabled = True; db.session.commit(); calls.clear()
if have_xray:
    w.access_domains = '["geosite:does-not-exist"]'; db.session.commit()
    ok, _ = p.apply_config()
    check('a broken config never stops the running Xray', not ok and calls == [])
    w.access_domains = '["domain:enamad.ir"]'; db.session.commit()

print('\nresellers')
r = p.Reseller(username='res', allowed_inbound_ids=json.dumps([plain.id]), data_limit_gb=100,
               used_limit_gb=100, user_count=10, active_user_count=2, locked=False, active=True)
r.password_hash = p.generate_password_hash('res-pass'); db.session.add(r); db.session.commit()
a, b, c = user('a', r.id), user('b', r.id), user('c', r.id, status='paused')
bound.set_settings({**bound.get_settings(), 'private_key': 'SECRET-KEY'}); db.session.commit()
r.allowed_inbound_ids = json.dumps([plain.id, bound.id]); db.session.commit()
web = p.app.test_client()
check('reseller signs in', web.post('/login', data={'username': 'res', 'password': 'res-pass'}).status_code == 302)
body = web.get('/api/inbounds').get_data(as_text=True)
check('inbound keys are not sent to resellers', 'bound' in body and 'SECRET-KEY' not in body)
r.allowed_inbound_ids = json.dumps([plain.id]); db.session.commit()
put = lambda u, **d: web.put(f'/api/users/{u.id}', json=d)
put(a, inbound_ids=[plain.id, bound.id]); db.session.refresh(a)
check('inbound outside the allowed list is dropped', [i.id for i in a.inbounds] == [plain.id])
check('usage cannot be set to anything but 0', put(a, traffic_used=-50).status_code == 400 and put(a, traffic_used=0).status_code == 200)
check('active limit holds on edit', put(c, status='active').status_code == 400)
bulk = lambda act, value=None: web.post('/api/users/bulk', json={'ids': [a.id, b.id, c.id], 'action': act, 'value': value}).get_json()
check('bulk traffic respects the quota', bulk('set_traffic', 5000)['changed'] == 0)
check('bulk unlimited is refused', bulk('set_traffic', 0)['changed'] == 0)
bulk('activate'); db.session.refresh(c)
check('bulk activate respects the active limit', c.status == 'paused')
if have_xray:
    resp = put(a, name='renamed', access_mode='blacklist', access_domains=['geosite:does-not-exist'])
    db.session.refresh(a)
    check('a bad geosite is refused and nothing is saved', resp.status_code == 400 and a.name == 'a')
r.locked = True; db.session.commit()
check('lock covers renew, bulk and uuid',
      web.post(f'/api/users/{a.id}/renew', json={}).status_code == 403
      and 'locked' in bulk('extend_expiry', 5)['error']
      and web.put(f'/api/users/{a.id}/uuid', json={'uuid': U2}).status_code == 403)
check('a locked reseller can still suspend', bulk('suspend')['changed'] == 3)
check('console is closed to resellers', web.post('/api/console', json={'command': 'id'}).status_code != 200)

print('\nsign-in')
adm = p.app.test_client()
codes = [adm.post('/login', data={'username': 'admin', 'password': 'x'}).status_code for _ in range(9)]
check('panel login stops after 8 failures', codes == [200] * 8 + [429])
check('the right password waits too', adm.post('/login', data={'username': 'admin', 'password': 'test-only-pass'}).status_code == 429)
check('other accounts are not locked out', adm.post('/login', data={'username': 'res', 'password': 'x'}).status_code == 200)
spoof = [adm.post('/api/client/login', json={'username': 'q', 'password': 'x'}, headers={'X-Forwarded-For': f'9.9.9.{i}'}).status_code for i in range(9)]
check('app login stops too, whatever X-Forwarded-For says', spoof == [401] * 8 + [429])
p._login_fails.clear()
resp = adm.post('/login', data={'username': 'admin', 'password': 'test-only-pass'})
check('admin signs in afterwards', resp.status_code == 302)
check('cookies are SameSite=Lax', all('SameSite=Lax' in h for h in resp.headers.getlist('Set-Cookie')))
check('a server in use cannot be deleted', adm.delete(f'/api/servers/{s1.id}').status_code == 409)
check('superadmin still sees keys', 'SECRET-KEY' in adm.get('/api/inbounds').get_data(as_text=True))
check('console works for the superadmin', adm.post('/api/console', json={'command': 'echo hi'}).get_json()['stdout'] == 'hi\n')

print('\nbackup')
import sqlite3, tempfile
for full in (False, True):
    path = p._create_backup_zip(full=full)
    with zipfile.ZipFile(path) as z:
        names = z.namelist()
        with tempfile.TemporaryDirectory() as t:
            con = sqlite3.connect(z.extract('instance/panel.db', t)); n = con.execute('select count(*) from user').fetchone()[0]; con.close()
    os.unlink(path)
    check(f'{"full" if full else "data"} backup holds the users', n == p.User.query.count() and names.count('instance/panel.db') == 1)
before = set(os.listdir(tempfile.gettempdir()))
resp = adm.get('/api/backup/download'); ok = resp.status_code == 200 and len(resp.data) > 1000; resp.close()
check('download works and leaves nothing in the temp folder',
      ok and not [f for f in set(os.listdir(tempfile.gettempdir())) - before if f.startswith('panel-backup')])
real_db = p._db_file; p._db_file = lambda: '/nonexistent.db'
check('a backup without the database is an error', p._send_telegram_backup('t', 'c')[0] is False)
p._db_file = real_db

print(f'\n{len(fails)} failed' if fails else '\nall passed')
sys.exit(1 if fails else 0)
