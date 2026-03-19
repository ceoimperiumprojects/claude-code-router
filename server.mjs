#!/usr/bin/env node

// Claude Code Router — lightweight reverse proxy for model routing
// Routes haiku → MiniMax M2.7, everything else → Anthropic (OAuth passthrough)
// Zero dependencies, ~90 lines, replaces LiteLLM for Claude Code Max subscribers

import { createServer } from 'node:http';

const PORT = process.env.PORT || 4000;
const ANTHROPIC_BASE = 'https://api.anthropic.com';
const MINIMAX_BASE = 'https://api.minimax.io/anthropic';
const MINIMAX_MODEL = process.env.MINIMAX_MODEL || 'MiniMax-M2.7';
const MINIMAX_API_KEY = process.env.MINIMAX_API_KEY;

if (!MINIMAX_API_KEY) {
  console.error('Error: MINIMAX_API_KEY env var is required');
  console.error('Get your key at https://platform.minimax.io');
  process.exit(1);
}

const server = createServer(async (req, res) => {
  // Health endpoint
  if (req.method === 'GET' && req.url === '/health') {
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ status: 'ok', minimax_model: MINIMAX_MODEL }));
    return;
  }

  // Collect request body
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  const bodyBuf = Buffer.concat(chunks);

  // Determine target based on model field
  let targetBase = ANTHROPIC_BASE;
  let useMinimax = false;
  let finalBody = bodyBuf;

  try {
    const body = JSON.parse(bodyBuf.toString());
    if (typeof body.model === 'string' && body.model.startsWith('claude-haiku')) {
      useMinimax = true;
      targetBase = MINIMAX_BASE;
      body.model = MINIMAX_MODEL;
      finalBody = Buffer.from(JSON.stringify(body));
    }
  } catch {
    // Not JSON or no model field — default to Anthropic passthrough
  }

  const upstreamUrl = `${targetBase}${req.url}`;

  // Forward all headers from client
  const headers = { ...req.headers };
  delete headers.host;
  delete headers['content-length'];
  // Node fetch auto-decompresses but keeps content-encoding header → ZlibError on client
  delete headers['accept-encoding'];

  if (useMinimax) {
    headers['authorization'] = `Bearer ${MINIMAX_API_KEY}`;
    headers['x-api-key'] = MINIMAX_API_KEY;
  }
  // Anthropic: all headers pass through untouched (OAuth token preserved)

  try {
    const upstream = await fetch(upstreamUrl, {
      method: req.method,
      headers,
      body: finalBody.length > 0 ? finalBody : undefined,
    });

    // Forward response headers (strip encoding — Node fetch already decompressed)
    const respHeaders = {};
    for (const [k, v] of upstream.headers) {
      if (k.toLowerCase() === 'transfer-encoding') continue;
      if (k.toLowerCase() === 'content-encoding') continue;
      respHeaders[k] = v;
    }
    res.writeHead(upstream.status, respHeaders);

    // Stream response body
    if (upstream.body) {
      const reader = upstream.body.getReader();
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        res.write(value);
      }
    }
    res.end();
  } catch (err) {
    console.error(`Proxy error [${useMinimax ? 'MiniMax' : 'Anthropic'}]:`, err.message);
    if (!res.headersSent) {
      res.writeHead(502, { 'content-type': 'application/json' });
    }
    res.end(JSON.stringify({ error: 'proxy_error', message: err.message }));
  }
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`Claude Code Router listening on http://127.0.0.1:${PORT}`);
  console.log(`  haiku  → MiniMax ${MINIMAX_MODEL} (${MINIMAX_BASE})`);
  console.log(`  others → Anthropic passthrough (${ANTHROPIC_BASE})`);
});
