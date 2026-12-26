import net from 'node:net';

// EDIT THESE. Node addresses stay private; visitors only see names and status.
const websites = [
  { name: 'Main website', url: 'https://example.com' },
  { name: 'Client panel', url: 'https://example.org' },
];
const nodes = [
  { name: 'Node 1', host: 'node1.example.com', port: 22 },
  { name: 'Node 2', host: 'node2.example.com', port: 22 },
];

async function checkSite({ name, url }) {
  const start = Date.now();
  try {
    const res = await fetch(url, { signal: AbortSignal.timeout(6000) });
    await res.body?.cancel();
    return { name, up: res.ok, ms: Date.now() - start };
  } catch {
    return { name, up: false, ms: null };
  }
}

const checkNode = ({ name, host, port }) => new Promise((resolve) => {
  const start = Date.now();
  const socket = net.connect({ host, port });
  const done = (up) => {
    socket.destroy();
    resolve({ name, up, ms: up ? Date.now() - start : null });
  };
  socket.setTimeout(6000, () => done(false));
  socket.once('connect', () => done(true));
  socket.once('error', () => done(false));
});

export default async () => {
  const [w, n] = await Promise.all([
    Promise.all(websites.map(checkSite)),
    Promise.all(nodes.map(checkNode)),
  ]);
  return Response.json({ checked: Date.now(), websites: w, nodes: n }, {
    headers: {
      'Cache-Control': 'public, max-age=0, must-revalidate',
      'Netlify-CDN-Cache-Control': 'public, durable, s-maxage=30',
    },
  });
};

export const config = { path: '/api/status' };
