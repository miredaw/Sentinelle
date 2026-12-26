"""Per-user Shadowsocks and the Shadowsocks exit. Run on a copy without instance/panel.db."""
import os, sys, json, base64, subprocess
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT); os.chdir(ROOT)
if os.path.exists(os.path.join(ROOT, 'instance', 'panel.db')):
    sys.exit('instance/panel.db exists — run this on a copy without it')
import app as p  # noqa: E402
fails = []
def check(label, ok):
    print(('  ok  ' if ok else 'FAIL  ') + label)
    if not ok: fails.append(label)
p._startup_ensure_binaries = lambda: None
p.apply_config = lambda *a, **k: (True, 'skipped')
os.environ['ADMIN_PASSWORD'] = 'test-only-pass'
p.init_db(); p.app.app_context().push(); db = p.db
srv = p.Server(name='ir', region='iran', code='IR', ip='192.0.2.9', server_type='out')
srv.set_settings({'out_proxy_port': 8545, 'out_proxy_uuid': 'exit-secret', 'out_proxy_protocol': 'shadowsocks', 'out_proxy_token': 'x'})
db.session.add(srv); db.session.commit()
ib = p.Inbound(tag='game', protocol='shadowsocks', transport='tcp', port=8545, enabled=True)
ib.set_settings({'method': 'chacha20-ietf-poly1305', 'ss_per_user': True, 'out_server_id': str(srv.id)})
old = p.Inbound(tag='shared', protocol='shadowsocks', transport='tcp', port=8546, enabled=True)
old.set_settings({'method': 'chacha20-ietf-poly1305', 'password': 'shared-pass'})
db.session.add_all([ib, old])
a = p.User(name='a', uuid='11111111-1111-4111-8111-111111111111', status='active')
b = p.User(name='b', uuid='22222222-2222-4222-8222-222222222222', status='paused')
for u in (a, b):
    db.session.add(u); u.inbounds.append(ib); u.inbounds.append(old)
db.session.commit()
c = p.build_config()
g = [i for i in c['inbounds'] if i['tag'] == 'game'][0]['settings']
check('only the active user is let in, with a password of their own',
      [(x['password'], x['email']) for x in g['clients']] == [(a.uuid, a.uuid)])
check('UDP is on', g['network'] == 'tcp,udp')
s = [i for i in c['inbounds'] if i['tag'] == 'shared'][0]['settings']
check('ordinary Shadowsocks inbounds are unchanged', s['password'] == 'shared-pass' and 'clients' not in s)
o = [x for x in c['outbounds'] if x['tag'] == f'out-proxy-{srv.id}'][0]
check('the exit is Shadowsocks', o['protocol'] == 'shadowsocks' and o['settings']['servers'][0]['port'] == 8545)
check('and the inbound leaves through it', any(r.get('inboundTag') == ['game'] and r['outboundTag'] == o['tag'] for r in c['routing']['rules']))
link = p._build_link(a, ib, ib.get_settings(), '192.0.2.1')
cred = link[5:].split('@')[0]; dec = base64.urlsafe_b64decode(cred + '=' * (-len(cred) % 4)).decode()
check('the link carries the user password', dec == 'chacha20-ietf-poly1305:' + a.uuid)
check('so does the app config', p._client_outbound(a, ib, ib.get_settings(), '192.0.2.1')[0]['settings']['servers'][0]['password'] == a.uuid)
cl = p.app.test_client(); cl.post('/login', data={'username': 'admin', 'password': 'test-only-pass'})
r = cl.put(f'/api/inbounds/{ib.id}', json={'tag': 'game', 'proto': 'shadowsocks', 'network': 'tcp', 'port': 8545, 'out_server_id': str(srv.id)})
db.session.expire_all()
check(f'saving it in the panel keeps the per-user passwords ({r.status_code})', r.status_code == 200 and db.session.get(p.Inbound, ib.id).get_settings().get('ss_per_user') is True)
X = os.environ.get('XRAY_TEST_BIN')
if X:
    json.dump(p.build_config(), open('/tmp/cfgtest.json', 'w'))
    out = subprocess.run([X, 'run', '-test', '-c', '/tmp/cfgtest.json'], capture_output=True, text=True); os.remove('/tmp/cfgtest.json')
    check('Xray accepts the config', out.returncode == 0)
    if out.returncode: print(out.stdout[-600:], out.stderr[-300:])
print('\nall passed' if not fails else f'\n{len(fails)} failed'); sys.exit(bool(fails))
