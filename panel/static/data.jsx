// Shared constants

// Protocols for user management (UUID-based)
const PROTOCOLS = ['VLESS', 'VMess', 'Trojan', 'Shadowsocks'];
// All protocols available as inbound listeners
const INBOUND_PROTOCOLS = ['VLESS', 'VMess', 'Trojan', 'Shadowsocks', 'SOCKS', 'HTTP'];

// The same name always gets the same colour.
const AVATAR_COLORS = ['#ffc53d', '#a5adff', '#ffa184', '#e2e5ff'];
const avatarColor = (name = '') => {
  let h = 0;
  for (let i = 0; i < name.length; i++) h = (h * 31 + name.charCodeAt(i)) >>> 0;
  return AVATAR_COLORS[h % AVATAR_COLORS.length];
};

// A see-through version of any colour, including var(--…)
const fade = (color, pct) => `color-mix(in srgb, ${color} ${pct}%, transparent)`;

Object.assign(window, { PROTOCOLS, INBOUND_PROTOCOLS, avatarColor, fade });
