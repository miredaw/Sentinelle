#!/usr/bin/env bash
# Runs a VPN-mode test in a throwaway network: the kill switch by default, or
# test/e2e_vpn_socks_test.dart when named.
#
#   sudo tool/killswitch_e2e.sh /path/to/sing-box [test file]
#
# Two namespaces joined by a cable: vk-app is the user's machine, vk-net plays
# the internet — a web server that tells callers their address, a resolver that
# sends every name to it, and a sing-box server with three ports, 8388 to 8390,
# that come out of 203.0.113.21 to .23. Nothing touches
# the host's own network.
set -euo pipefail
CORE=$(readlink -f "$1"); TEST=${2:-test/e2e_killswitch_test.dart}; W=$(mktemp -d)
cleanup() {
  [ -n "${WATCH:-}" ] && kill $WATCH 2>/dev/null || true
  for n in vk-app vk-net; do
    ip netns pids $n 2>/dev/null | xargs -r kill -9 2>/dev/null || true
    ip netns del $n 2>/dev/null || true
  done
  rm -rf "$W" /etc/netns/vk-app
}
trap cleanup EXIT
ip netns add vk-app; ip netns add vk-net
ip -n vk-app link add v0 type veth peer name v1 netns vk-net
ip -n vk-app addr add 100.70.0.2/24 dev v0; ip -n vk-net addr add 100.70.0.1/24 dev v1
for n in vk-app vk-net; do ip -n $n link set lo up; done
ip -n vk-app link set v0 up; ip -n vk-net link set v1 up
ip -n vk-app route add default via 100.70.0.1
for a in 203.0.113.5 203.0.113.10 203.0.113.21 203.0.113.22 203.0.113.23 1.1.1.1 8.8.8.8; do ip -n vk-net addr add $a/32 dev lo; done
mkdir -p /etc/netns/vk-app; echo 'nameserver 8.8.8.8' > /etc/netns/vk-app/resolv.conf

cat > "$W/net.py" <<'P'
import http.server, socketserver, socket, threading, time
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        if s.path == '/generate_204': s.send_response(204); s.end_headers(); return
        if s.path == '/slow':
            s.send_response(200); s.end_headers()
            for _ in range(60):
                s.wfile.write(s.client_address[0].encode() + b' '); s.wfile.flush(); time.sleep(.1)
            return
        b = s.client_address[0].encode(); s.send_response(200)
        s.send_header('Content-Length', str(len(b))); s.end_headers(); s.wfile.write(b)
    def log_message(s, *a): pass
class T(socketserver.ThreadingMixIn, http.server.HTTPServer): daemon_threads = True
def dns(ip):
    u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); u.bind((ip, 53))
    while True:
        q, a = u.recvfrom(2000); i = 12
        while q[i]: i += q[i] + 1
        qd = q[12:i+5]; is_a = q[i+1:i+3] == b'\0\1'
        r = q[:2] + b'\x81\x80\0\1' + (b'\0\1' if is_a else b'\0\0') + b'\0\0\0\0' + qd
        if is_a: r += b'\xc0\x0c\0\1\0\1\0\0\0\x05\0\4' + socket.inet_aton('203.0.113.5' if q[13:16] == b'srv' else '203.0.113.10')
        u.sendto(r, a)
for ip in ('1.1.1.1', '8.8.8.8'): threading.Thread(target=dns, args=(ip,), daemon=True).start()
T(('203.0.113.10', 80), H).serve_forever()
P
cat > "$W/server.json" <<'J'
{"log":{"level":"fatal"},
 "dns":{"servers":[{"type":"udp","tag":"d","server":"8.8.8.8"}]},
 "inbounds":[
  {"type":"shadowsocks","tag":"i1","listen":"203.0.113.5","listen_port":8388,"method":"aes-256-gcm","password":"test"},
  {"type":"shadowsocks","tag":"i2","listen":"203.0.113.5","listen_port":8389,"method":"aes-256-gcm","password":"test"},
  {"type":"shadowsocks","tag":"i3","listen":"203.0.113.5","listen_port":8390,"method":"aes-256-gcm","password":"test"}],
 "outbounds":[
  {"type":"direct","tag":"o1","inet4_bind_address":"203.0.113.21"},
  {"type":"direct","tag":"o2","inet4_bind_address":"203.0.113.22"},
  {"type":"direct","tag":"o3","inet4_bind_address":"203.0.113.23"}],
 "route":{"rules":[{"inbound":"i2","outbound":"o2"},{"inbound":"i3","outbound":"o3"}],"default_domain_resolver":"d","final":"o1"}}
J
ip netns exec vk-net python3 "$W/net.py" &
ip netns exec vk-net "$CORE" run -c "$W/server.json" & SRV=$!
( while [ ! -e "$W/down" ]; do sleep 0.3; done; kill -9 $SRV ) & WATCH=$!
sleep 2
VEIL_CORE=$CORE VEIL_DIRECT_IP=100.70.0.2 VEIL_SERVER_DOWN=$W/down \
  ip netns exec vk-app "${FLUTTER:-flutter}" test --no-pub --tags e2e "$TEST"
