// ============================================================================
//  Claude Code 1h Prompt Cache Toolkit  -  OPTIONAL verification proxy
//  v1.0.0
//
//  Requires Node.js. OPTIONAL — only for deep verification. The installer's
//  "Status" menu is enough for most people; use this only if you want to see
//  the real bytes on the wire.
//  需要 Node.js。可选——只为深度验证。一般人用安装器的 Status 菜单即可。
//
//  作用 / What it does:
//    Starts a local logging proxy that captures the request body Claude Code
//    sends, checks whether each cache_control block carries "ttl":"1h", then
//    forwards to the real upstream.
//    启一个本地代理, 抓 Claude Code 发出的请求体, 检查 cache_control 里有没有
//    "ttl":"1h", 再转发给真正的上游。
//
//  用法 / Usage:
//    1) node verify-1h-cache.js
//    2) (另一个终端 / another terminal) route ONE request through the proxy:
//         ANTHROPIC_BASE_URL="http://127.0.0.1:8788" claude -p "hi"
//    3) Read the "TTL VERDICT" line printed by the proxy.
//
//  环境变量 / env overrides:
//    CACHE_TEST_UPSTREAM   default https://api.anthropic.com  (set to YOUR relay)
//    CACHE_TEST_PORT       default 8788
//
//  说明 / Note: 走代理时上游可能返回 401 (你的真实 token 绑定了原始 host)。
//  这不影响验证 —— 请求体在认证之前就构造好并被抓到了。
//  A 401 from the upstream is fine: the request body is built (and captured)
//  before auth, so the TTL verdict is still valid.
// ============================================================================
const http = require('http');
const https = require('https');

const UPSTREAM = process.env.CACHE_TEST_UPSTREAM || 'https://api.anthropic.com';
const PORT = parseInt(process.env.CACHE_TEST_PORT || '8788', 10);
const u = new URL(UPSTREAM);

const server = http.createServer((req, res) => {
  const chunks = [];
  req.on('data', (c) => chunks.push(c));
  req.on('end', () => {
    const body = Buffer.concat(chunks);
    try {
      const json = JSON.parse(body.toString('utf8'));
      const ttls = [];
      const walk = (o) => {
        if (!o || typeof o !== 'object') return;
        if (o.cache_control) ttls.push(JSON.stringify(o.cache_control));
        for (const k in o) walk(o[k]);
      };
      walk(json);
      console.log('=== REQUEST ' + req.method + ' ' + req.url + ' ===');
      console.log('cache_control blocks: ' + ttls.length);
      [...new Set(ttls)].forEach((t) => console.log('  ' + t));
      const has1h = ttls.some((t) => t.includes('"1h"'));
      const has5m = ttls.some((t) => t.includes('"5m"'));
      console.log('>>> TTL VERDICT: ' +
        (has1h ? '1h PRESENT ✅'
               : (has5m ? 'only 5m ❌'
                        : 'no ttl field (default 5m) ❌')));
    } catch (e) {
      console.log('(body not JSON or empty: ' + e.message + ')');
    }
    const headers = { ...req.headers, host: u.host };
    const proxyReq = https.request(
      { hostname: u.hostname, port: 443, path: req.url, method: req.method, headers },
      (proxyRes) => { res.writeHead(proxyRes.statusCode, proxyRes.headers); proxyRes.pipe(res); }
    );
    proxyReq.on('error', (err) => {
      console.log('upstream error: ' + err.message);
      res.writeHead(502); res.end('proxy upstream error');
    });
    proxyReq.end(body);
  });
});

server.on('error', (err) => {
  if (err.code === 'EADDRINUSE') {
    console.error('ERROR: port ' + PORT + ' is already in use.');
    console.error('端口 ' + PORT + ' 已被占用。换个端口重试 / try another port:');
    console.error('  CACHE_TEST_PORT=8799 node verify-1h-cache.js');
  } else {
    console.error('server error: ' + err.message);
  }
  process.exit(1);
});

server.listen(PORT, '127.0.0.1', () =>
  console.log('proxy listening on http://127.0.0.1:' + PORT + '  ->  ' + UPSTREAM));
