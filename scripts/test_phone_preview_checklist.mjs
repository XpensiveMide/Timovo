import fs from 'node:fs';
import assert from 'node:assert/strict';

const checklist = fs.readFileSync('docs/PHONE_PREVIEW_CHECKLIST.md', 'utf8');
assert.match(checklist, /Cloudflare Pages preview deployment/i);
assert.match(checklist, /exact Cloudflare Pages preview URL/i);
assert.match(checklist, /GitHub plus Cloudflare Pages/i);
assert.match(checklist, /Netlify is not an approved TIMOVO deployment/i);
assert.match(checklist, /isolated hosted Supabase staging environment/i);
assert.match(checklist, /not a production release/i);
assert.doesNotMatch(checklist, /deploy-preview-\d+--timovo\.netlify\.app/i);
console.log('TIMOVO phone preview checklist correctly enforces Cloudflare-only preview and staging boundaries.');
