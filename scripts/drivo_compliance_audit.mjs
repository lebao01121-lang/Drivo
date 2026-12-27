#!/usr/bin/env node
/**
 * Drivo Automated Monorepo Compliance & API Contract Parity Scanner (Phase 4)
 *
 * Scans the entire Drivo Monorepo (apps/, packages/, plugins/, backend/, web/,
 * openapi/, config/, deploy/) and enforces all 6 zero-tolerance release gates:
 *   1. API Contract Parity (openapi/openapi.yaml <-> NestJS controllers, Flutter client, Web client)
 *   2. Hard-Coded Financial/Business Constants Audit (must read dynamically from system_configs)
 *   3. Banned Financial & Legal Marketing Terminology (zero Drivo wallets, zero forbidden marketing claims)
 *   4. 7 Won't-Have & Forbidden Permissions/Packages (zero motorbikes, zero remote engine cut-off,
 *      zero Empty-Leg pooling, zero auto 5-star reviews, zero background location, zero forbidden packages)
 *   5. Clean Architecture 4-Layer & Dual-Role Isolation (dart run tool/check_clean_arch.dart + Riverpod autoDispose + 0 BLoC)
 *   6. .gitignore & Secret Hygiene (zero .sql/.db/.sqlite/.env/keystores/secrets/unauthorized .md in git status)
 *
 * Usage:
 *   node scripts/drivo_compliance_audit.mjs
 *   node scripts/drivo_compliance_audit.mjs --json
 *
 * Exit code:
 *   0 => 0 violations across all 6 checks
 *   1 => >= 1 violation detected
 */

import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT_DIR = path.resolve(__dirname, '..');
const JSON_ONLY = process.argv.includes('--json');

// Resolve js-yaml from backend/node_modules cleanly (ESM-safe, works from any CWD)
const require = createRequire(import.meta.url);
let yaml;
try {
  yaml = require(path.join(ROOT_DIR, 'backend', 'node_modules', 'js-yaml'));
} catch {
  try {
    yaml = require('js-yaml');
  } catch (err) {
    console.error(
      'ERROR: Unable to load js-yaml from backend/node_modules/js-yaml. Run `npm ci` in backend/.',
    );
    process.exit(1);
  }
}

const SKIP_DIRS = new Set([
  'node_modules',
  '.next',
  '.dart_tool',
  'build',
  'dist',
  'coverage',
  '.git',
  '.gradle',
  'Pods',
  '.symlinks',
  'DerivedData',
  '.melos_tool',
]);

const HTTP_METHODS = new Set(['get', 'post', 'put', 'patch', 'delete']);

/**
 * Recursively walk a directory relative to ROOT_DIR.
 * @param {string} relDir
 * @param {string[] | null} exts
 * @returns {string[]} Relative POSIX paths
 */
function walkFiles(relDir, exts = null) {
  const startAbs = path.join(ROOT_DIR, relDir);
  if (!fs.existsSync(startAbs)) return [];
  const stat = fs.statSync(startAbs);
  if (stat.isFile()) return [toPosix(relDir)];

  const results = [];
  const stack = [startAbs];
  while (stack.length > 0) {
    const current = stack.pop();
    for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
      if (SKIP_DIRS.has(entry.name)) continue;
      const full = path.join(current, entry.name);
      if (entry.isDirectory()) {
        stack.push(full);
      } else if (!exts || exts.some((ext) => entry.name.endsWith(ext))) {
        results.push(toPosix(path.relative(ROOT_DIR, full)));
      }
    }
  }
  results.sort();
  return results;
}

function toPosix(p) {
  return p.replace(/\\/g, '/');
}

function readRel(relPath) {
  return fs.readFileSync(path.join(ROOT_DIR, relPath), 'utf8');
}

function normalizeRoutePath(raw) {
  let cleaned = String(raw || '').trim();
  cleaned = cleaned.replace(/\?.*$/, '');
  cleaned = cleaned.replace(/(?<!\/)\$\{[^}]*(?:query|qs|params|search)[^}]*\}$/i, '');
  cleaned = cleaned.replace(/^\/?v1(?=\/|$)/, '');
  cleaned = cleaned.replace(/:([A-Za-z0-9_]+)/g, '{$1}');
  cleaned = cleaned.replace(/\$\{[^}]+\}/g, '{param}');
  cleaned = cleaned.replace(/\$[A-Za-z0-9_]+/g, '{param}');
  cleaned = ('/' + cleaned).replace(/\/+/g, '/');
  if (cleaned.length > 1 && cleaned.endsWith('/')) {
    cleaned = cleaned.slice(0, -1);
  }
  return cleaned;
}

function toParamAgnosticKey(method, routePath) {
  const norm = normalizeRoutePath(routePath).replace(/\{[^}]+\}/g, '{param}');
  return `${method.toUpperCase()} ${norm}`;
}

function isCommentLine(trimmed) {
  return (
    trimmed.startsWith('//') ||
    trimmed.startsWith('///') ||
    trimmed.startsWith('/*') ||
    trimmed.startsWith('*') ||
    trimmed.startsWith('{/*')
  );
}

// ============================================================================
// CHECK 1: API Contract Parity (Canonical OpenAPI 3.0.3 <-> Backend, Mobile, Web)
// ============================================================================
function runCheck1ApiParity() {
  const violations = [];
  const metrics = {
    canonicalSpec: 'openapi/openapi.yaml',
    openApiVersion: null,
    infoVersion: null,
    openApiPaths: 0,
    openApiOperations: 0,
    backendControllerFiles: 0,
    backendRoutesChecked: 0,
    flutterDioRoutesChecked: 0,
    flutterContractMapRoutesChecked: 0,
    webClientRoutesChecked: 0,
    historicalSpecsVerified: 0,
  };

  // 1a. Verify canonical openapi/openapi.yaml and preserved historical specs
  const historicalSpecs = [
    { file: 'openapi/openapi-v0.yaml', version: '1.0.0', minPaths: 55 },
    { file: 'openapi/openapi-v1.5.yaml', version: '1.5.0', minPaths: 110 },
    { file: 'openapi/openapi-v2.0.yaml', version: '2.0.0', minPaths: 170 },
  ];

  for (const spec of historicalSpecs) {
    const abs = path.join(ROOT_DIR, spec.file);
    if (!fs.existsSync(abs)) {
      violations.push({
        rule: 'OPENAPI_HISTORICAL_MISSING',
        file: spec.file,
        line: 1,
        message: `Historical OpenAPI spec ${spec.file} must not be deleted.`,
      });
      continue;
    }
    try {
      const parsed = yaml.load(fs.readFileSync(abs, 'utf8'));
      const pathCount = Object.keys(parsed?.paths || {}).length;
      if (
        !String(parsed?.openapi || '').startsWith('3.0.') ||
        parsed?.info?.version !== spec.version ||
        pathCount < spec.minPaths
      ) {
        violations.push({
          rule: 'OPENAPI_HISTORICAL_INVALID',
          file: spec.file,
          line: 1,
          message: `Historical spec ${spec.file} failed integrity check (openapi=${parsed?.openapi}, version=${parsed?.info?.version}, paths=${pathCount}).`,
        });
      } else {
        metrics.historicalSpecsVerified++;
      }
    } catch (err) {
      violations.push({
        rule: 'OPENAPI_PARSE_ERROR',
        file: spec.file,
        line: 1,
        message: `Failed to parse ${spec.file}: ${err.message}`,
      });
    }
  }

  const canonicalPath = path.join(ROOT_DIR, 'openapi', 'openapi.yaml');
  if (!fs.existsSync(canonicalPath)) {
    violations.push({
      rule: 'OPENAPI_CANONICAL_MISSING',
      file: 'openapi/openapi.yaml',
      line: 1,
      message: 'Canonical openapi/openapi.yaml does not exist.',
    });
    return { id: 'check_1_api_parity', name: 'API Contract Parity', passed: false, metrics, violations };
  }

  let doc;
  try {
    doc = yaml.load(fs.readFileSync(canonicalPath, 'utf8'));
  } catch (err) {
    violations.push({
      rule: 'OPENAPI_CANONICAL_PARSE_ERROR',
      file: 'openapi/openapi.yaml',
      line: 1,
      message: `Failed to parse openapi/openapi.yaml: ${err.message}`,
    });
    return { id: 'check_1_api_parity', name: 'API Contract Parity', passed: false, metrics, violations };
  }

  metrics.openApiVersion = doc?.openapi ?? null;
  metrics.infoVersion = doc?.info?.version ?? null;
  if (doc?.openapi !== '3.0.3') {
    violations.push({
      rule: 'OPENAPI_VERSION_INVALID',
      file: 'openapi/openapi.yaml',
      line: 1,
      message: `Expected openapi: 3.0.3, got ${doc?.openapi}`,
    });
  }
  if (doc?.info?.version !== '2.0.0') {
    violations.push({
      rule: 'OPENAPI_INFO_VERSION_INVALID',
      file: 'openapi/openapi.yaml',
      line: 1,
      message: `Expected info.version: "2.0.0", got ${doc?.info?.version}`,
    });
  }

  const openApiOps = new Set();
  const pathEntries = Object.entries(doc?.paths || {});
  metrics.openApiPaths = pathEntries.length;
  for (const [routePath, methodsObj] of pathEntries) {
    if (!methodsObj || typeof methodsObj !== 'object') continue;
    for (const method of Object.keys(methodsObj)) {
      if (HTTP_METHODS.has(method.toLowerCase())) {
        openApiOps.add(toParamAgnosticKey(method, routePath));
        metrics.openApiOperations++;
      }
    }
  }

  if (metrics.openApiPaths < 195) {
    violations.push({
      rule: 'OPENAPI_PATH_COUNT_LOW',
      file: 'openapi/openapi.yaml',
      line: 1,
      message: `Expected >= 195 canonical API paths (MVP + V1.5 + V2.0 + Phase 4), found ${metrics.openApiPaths}.`,
    });
  }

  // Required Phase 4 SRE & observability paths
  const requiredPhase4Ops = [
    'GET /health/live',
    'GET /health/ready',
    'GET /metrics',
    'GET /admin/observability/invariants',
    'POST /admin/observability/verify-invariants',
  ];
  for (const reqOp of requiredPhase4Ops) {
    if (!openApiOps.has(reqOp)) {
      violations.push({
        rule: 'OPENAPI_MISSING_PHASE4_ROUTE',
        file: 'openapi/openapi.yaml',
        line: 1,
        message: `Canonical openapi/openapi.yaml is missing required Phase 4 route: ${reqOp}`,
      });
    }
  }

  // 1b. Cross-check ALL NestJS controllers in backend/src/**/*.controller.ts (supports multiline decorators)
  const controllerFiles = walkFiles('backend/src', ['.controller.ts']);
  metrics.backendControllerFiles = controllerFiles.length;
  const ctrlDeclRe = /@Controller\(\s*(?:['"`]([^'"`]*)['"`])?\s*\)/g;
  const routeDecRe = /@(Get|Post|Put|Patch|Delete)\(\s*(?:['"`]([^'"`]*)['"`])?\s*\)/g;
  for (const relFile of controllerFiles) {
    const src = readRel(relFile);
    const ctrlMatches = [...src.matchAll(ctrlDeclRe)];
    if (ctrlMatches.length === 0) continue;
    for (let c = 0; c < ctrlMatches.length; c++) {
      const startIdx = ctrlMatches[c].index;
      const endIdx = c + 1 < ctrlMatches.length ? ctrlMatches[c + 1].index : src.length;
      const block = src.slice(startIdx, endIdx);
      const base = ctrlMatches[c][1] || '';
      routeDecRe.lastIndex = 0;
      let rm;
      while ((rm = routeDecRe.exec(block)) !== null) {
        const method = rm[1].toUpperCase();
        const subRoute = rm[2] || '';
        const fullRoute = normalizeRoutePath(base ? `${base}/${subRoute}` : subRoute);
        const key = toParamAgnosticKey(method, fullRoute);
        const lineNo = src.slice(0, startIdx + rm.index).split(/\r?\n/).length;
        metrics.backendRoutesChecked++;
        if (!openApiOps.has(key)) {
          violations.push({
            rule: 'BACKEND_ROUTE_MISSING_IN_OPENAPI',
            file: relFile,
            line: lineNo,
            message: `Backend route "${method} ${fullRoute}" is not documented in openapi/openapi.yaml.`,
          });
        }
      }
    }
  }

  // 1c. Cross-check Flutter client routes in packages/drivo_api_client/lib/
  const dartClientFiles = walkFiles('packages/drivo_api_client/lib', ['.dart']);
  for (const relFile of dartClientFiles) {
    const src = readRel(relFile);
    const lines = src.split(/\r?\n/);

    // Direct _dio.<method>('...') calls (handles multiline calls too)
    const dioRe = /_dio\.(get|post|put|patch|delete)(?:<[^>]*>)?\(\s*['"]([^'"]+)['"]/g;
    let match;
    while ((match = dioRe.exec(src)) !== null) {
      const method = match[1].toUpperCase();
      const rawRoute = match[2];
      const lineNo = src.slice(0, match.index).split(/\r?\n/).length;
      const key = toParamAgnosticKey(method, rawRoute);
      metrics.flutterDioRoutesChecked++;
      if (!openApiOps.has(key)) {
        violations.push({
          rule: 'FLUTTER_CLIENT_ROUTE_DRIFT',
          file: relFile,
          line: lineNo,
          message: `Flutter API call "${method} ${rawRoute}" does not exist in openapi/openapi.yaml.`,
        });
      }
    }

    // Static contract maps (mobileOpenApiContract, mobileV15OpenApiContract, mobileV20OpenApiContract)
    const mapEntryRe = /^\s*['"](\/[^'"]+)['"]\s*:\s*<String>\[([^\]]+)\]/;
    for (let i = 0; i < lines.length; i++) {
      const m = lines[i].match(mapEntryRe);
      if (!m) continue;
      const route = m[1];
      const methodMatches = m[2].matchAll(/['"]([a-zA-Z]+)['"]/g);
      for (const mm of methodMatches) {
        const method = mm[1].toUpperCase();
        if (!HTTP_METHODS.has(method.toLowerCase())) continue;
        metrics.flutterContractMapRoutesChecked++;
        const key = toParamAgnosticKey(method, route);
        if (!openApiOps.has(key)) {
          violations.push({
            rule: 'FLUTTER_CONTRACT_MAP_DRIFT',
            file: relFile,
            line: i + 1,
            message: `Flutter OpenAPI contract entry "${method} ${route}" does not exist in openapi/openapi.yaml.`,
          });
        }
      }
    }
  }

  // 1d. Cross-check Web client routes in web/src/lib/
  const webLibFiles = walkFiles('web/src/lib', ['.ts', '.tsx']);
  const webCallRe =
    /(?:requestJson|v20Fetch|fetchJson|fetchSeoJson)(?:<[\s\S]*?>)?\(\s*(['"`])(\/[^'"`\n]+)\1(?:\s*,\s*\{([\s\S]*?)\})?/g;
  for (const relFile of webLibFiles) {
    const src = readRel(relFile);
    let match;
    while ((match = webCallRe.exec(src)) !== null) {
      const rawRoute = match[2];
      const opts = match[3] || '';
      const methodMatch = opts.match(/method\s*:\s*['"]([A-Za-z]+)['"]/);
      const method = (methodMatch ? methodMatch[1] : 'GET').toUpperCase();
      const lineNo = src.slice(0, match.index).split(/\r?\n/).length;
      const key = toParamAgnosticKey(method, rawRoute);
      metrics.webClientRoutesChecked++;
      if (!openApiOps.has(key)) {
        violations.push({
          rule: 'WEB_CLIENT_ROUTE_DRIFT',
          file: relFile,
          line: lineNo,
          message: `Web API client call "${method} ${rawRoute}" does not exist in openapi/openapi.yaml.`,
        });
      }
    }
  }

  return {
    id: 'check_1_api_parity',
    name: 'API Contract Parity (OpenAPI 3.0.3 <-> Backend / Flutter / Web)',
    passed: violations.length === 0,
    metrics,
    violations,
  };
}

// ============================================================================
// CHECK 2: Hard-Coded Financial/Business Constants Audit
// ============================================================================
function runCheck2HardcodedConstants() {
  const violations = [];
  const metrics = {
    backendFilesScanned: 0,
    flutterFilesScanned: 0,
  };

  // 2a. Scan backend/src/modules/ (excluding system-config.defaults.ts, seeds, entities, tests)
  const backendFiles = walkFiles('backend/src/modules', ['.ts']).filter(
    (f) =>
      !f.endsWith('system-config.defaults.ts') &&
      !f.includes('seed') &&
      !f.endsWith('.entity.ts') &&
      !f.endsWith('.spec.ts') &&
      !f.endsWith('.test.ts'),
  );
  metrics.backendFilesScanned = backendFiles.length;

  const backendRules = [
    {
      rule: 'HARDCODED_TTL_SECONDS',
      re: /\b(?:const|let)\s+expiresInSeconds\s*=\s*[1-9]\d*\s*;|\bexpiresInSeconds\s*:\s*[1-9]\d*\s*,/,
      hint: 'Read session/OTP/token TTL dynamically from SystemConfigService (e.g. ttl.* keys).',
    },
    {
      rule: 'HARDCODED_REFRESH_TTL_MATH',
      re: /Date\.now\(\)\s*\+\s*(?:30|7|14)\s*\*\s*24\s*\*\s*3600\s*\*\s*1000/,
      hint: 'Read refresh token TTL days dynamically from SystemConfigService.',
    },
    {
      rule: 'HARDCODED_RATE_MULTIPLIER',
      re: /\b(?:baseRate|dailyBaseRateVnd|platformFloor|totalCustomerVnd|rentalBaseVnd|subtotalVnd)\s*\*\s*(?:0\.(?:0[1-9]|[1-9][0-9]*)|1\.[0-9]+)\b/,
      hint: 'Replace hard-coded rate/floor/multiplier literal with SystemConfigService.getNumber(...).',
    },
    {
      rule: 'HARDCODED_FINANCIAL_CONSTANT',
      re: /\b(?:const|readonly)\s+[A-Za-z0-9_]*(?:TaxRate|VatRate|PitRate|CommissionRate|DepositRate|DepositPct|CancelFee|CancellationFee|OverKmPrice|PricePerKm|KwhPrice|PricePerKwh|SurchargeCap|OperatingCostVnd)\b\s*(?::\s*number\s*)?=\s*[1-9][0-9.]*/i,
      hint: 'Move hard-coded financial constant into system_configs (DEFAULT_SYSTEM_CONFIGS) and read via SystemConfigService.',
    },
  ];

  for (const relFile of backendFiles) {
    const lines = readRel(relFile).split(/\r?\n/);
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      const trimmed = line.trim();
      if (isCommentLine(trimmed)) continue;
      for (const r of backendRules) {
        if (r.re.test(line)) {
          violations.push({
            rule: r.rule,
            file: relFile,
            line: i + 1,
            message: `Hard-coded financial/TTL constant detected: "${trimmed.slice(0, 120)}". ${r.hint}`,
          });
        }
      }
    }
  }

  // 2b. Scan apps/drivo_app/lib/features/ (excluding dev_poc_lab, tests, seeds)
  const flutterFiles = walkFiles('apps/drivo_app/lib/features', ['.dart']).filter(
    (f) => !f.includes('/dev_poc_lab/') && !f.includes('seed') && !f.endsWith('_test.dart'),
  );
  metrics.flutterFilesScanned = flutterFiles.length;

  const flutterRules = [
    {
      rule: 'FLUTTER_HARDCODED_FINANCIAL_RATIO',
      re: /\b(?:totalCustomerVnd|dailyBaseRateVnd|rentalBaseVnd|subtotalVnd|baseRate|depositVnd)\s*\*\s*(?:0\.(?:0[1-9]|[1-9][0-9]*)|1\.[0-9]+)\b/,
      hint: 'Compute financial ratios/rates dynamically from systemConfigProvider rather than a literal multiplier.',
    },
    {
      rule: 'FLUTTER_HARDCODED_FINANCIAL_CONST',
      re: /\b(?:static\s+)?(?:const|final)\s+(?:double|int|num)?\s*[A-Za-z0-9_]*(?:TaxRate|VatRate|PitRate|CommissionRate|DepositPct|DepositPercent|DepositRate|CancelFee|CancellationFee|OverKmPrice|PricePerKm|KwhPrice|PricePerKwh|SurchargeCap|TtlSeconds)\s*=\s*[1-9][0-9.]*/,
      hint: 'Read financial rates, caps, and TTLs from systemConfigProvider (synced with backend system_configs).',
    },
  ];

  for (const relFile of flutterFiles) {
    const lines = readRel(relFile).split(/\r?\n/);
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      const trimmed = line.trim();
      if (isCommentLine(trimmed)) continue;
      for (const r of flutterRules) {
        if (r.re.test(line)) {
          violations.push({
            rule: r.rule,
            file: relFile,
            line: i + 1,
            message: `Hard-coded financial constant in Flutter feature: "${trimmed.slice(0, 120)}". ${r.hint}`,
          });
        }
      }
    }
  }

  return {
    id: 'check_2_hardcoded_constants',
    name: 'Hard-Coded Financial/Business Constants Audit (system_configs)',
    passed: violations.length === 0,
    metrics,
    violations,
  };
}

// ============================================================================
// CHECK 3: Banned Financial & Legal Marketing Terminology
// ============================================================================
function runCheck3BannedTerminology() {
  const violations = [];
  const metrics = {
    filesScanned: 0,
  };

  const targets = [
    ...walkFiles('packages/drivo_l10n/lib/l10n', ['.arb']),
    ...walkFiles('web/src', ['.ts', '.tsx']),
    ...walkFiles('apps/drivo_app/lib', ['.dart']),
    ...walkFiles('backend/src', ['.ts']),
    ...walkFiles('config', ['.yaml', '.yml', '.json']),
    ...walkFiles('deploy', ['.yaml', '.yml']),
  ];
  if (fs.existsSync(path.join(ROOT_DIR, 'openapi', 'openapi.yaml'))) {
    targets.push('openapi/openapi.yaml');
  }
  if (fs.existsSync(path.join(ROOT_DIR, 'README.md'))) {
    targets.push('README.md');
  }

  const uniqueTargets = [...new Set(targets)];
  metrics.filesScanned = uniqueTargets.length;

  // Strictly prohibited Drivo internal wallet terms (allows MoMo/ZaloPay/VNPAY third-party licensed e-wallets)
  const drivoWalletPatterns = [
    { rule: 'BANNED_WALLET_TERM', re: /v[íi]\s+ch[ủu]\s+xe/i, label: 'Ví Chủ xe' },
    { rule: 'BANNED_WALLET_TERM', re: /v[íi]\s+kh[áa]ch/i, label: 'Ví khách' },
    { rule: 'BANNED_WALLET_TERM', re: /n[ạa]p\s+v[íi]/i, label: 'Nạp ví' },
    { rule: 'BANNED_WALLET_TERM', re: /v[íi]\s+drivo/i, label: 'Ví Drivo' },
    { rule: 'BANNED_WALLET_TERM', re: /\bowner_wallet\b/i, label: 'owner_wallet' },
    { rule: 'BANNED_WALLET_TERM', re: /\brenter_wallet\b/i, label: 'renter_wallet' },
  ];

  // Strictly prohibited marketing & legal claims in user-facing copy
  const marketingPatterns = [
    { rule: 'BANNED_MARKETING_GIA_CUOI', re: /gi[áa]\s+cu[ốo]i/i, label: 'giá cuối' },
    {
      rule: 'BANNED_MARKETING_TUYET_DOI',
      // Allow legal/safety prohibitions ("tuyệt đối không", "tuyệt đối cấm", "tuyệt đối ẩn", "tuyệt đối chỉ")
      re: /tuy[ệe]t\s+[đd][ốo]i(?!\s+(?:kh[ôo]ng|c[ấa]m|[ẩa]n|ch[ỉi]))/i,
      label: 'tuyệt đối (marketing guarantee)',
    },
    { rule: 'BANNED_MARKETING_TRIET_DE', re: /tri[ệe]t\s+[đd][ểe]/i, label: 'triệt để' },
    { rule: 'BANNED_MARKETING_ZERO_RISK', re: /0\s*r[ủu]i\s*ro/i, label: '0 rủi ro' },
    {
      rule: 'BANNED_LEGAL_FINE_TRANSFER',
      // Allow explicit negative disclaimers ("không ... chuyển giao trách nhiệm phạt nguội")
      re: /(?<!kh[ôo]ng\s+(?:[đd][ượ]*c\s+)?(?:l[àa]m\s+ph[áa]t\s+sinh\s+)?)chuy[ểe]n\s+giao\s+tr[áa]ch\s+nhi[ệe]m\s+ph[ạa]t\s+ngu[ộo]i/i,
      label: 'chuyển giao trách nhiệm phạt nguội',
    },
    {
      rule: 'BANNED_MARKETING_100_PCT_CLAIM',
      re: /(?:an\s+to[àa]n|[đd][ảa]m\s+b[ảa]o|b[ảa]o\s+[đd][ảa]m|cam\s+k[ếe]t|ch[ốo]ng\s+m[ấa]t\s+c[ắa]p|b[ảa]o\s+v[ệe]|uy\s+t[íi]n|mi[ễe]n\s+ph[íi]|kh[ôo]ng\s+ph[áa]t\s+sinh)\s+100%|100%\s+(?:an\s+to[àa]n|[đd][ảa]m\s+b[ảa]o|b[ảa]o\s+[đd][ảa]m|ch[ốo]ng\s+m[ấa]t\s+c[ắa]p|kh[ôo]ng\s+r[ủu]i\s+ro|kh[ôo]ng\s+ph[áa]t\s+sinh|mi[ễe]n\s+ph[íi]|uy\s+t[íi]n|guaranteed|risk[\s-]?free)/i,
      label: '100% marketing guarantee',
    },
  ];

  const NEGATIVE_GUARD_CTX =
    /(?:\bNO\s+["']|ZERO\s+|kh[ôo]ng\s+d[ùu]ng\s+["']?|kh[ôo]ng\s+g[ọo]i\s+l[àa]|nghi[êe]m\s+c[ấa]m|b[ịi]\s+c[ấa]m|forbidden|banned|prohibited)/i;

  for (const relFile of uniqueTargets) {
    const isOpenApi = relFile === 'openapi/openapi.yaml';
    const isCodeFile =
      relFile.endsWith('.ts') || relFile.endsWith('.tsx') || relFile.endsWith('.dart');
    const lines = readRel(relFile).split(/\r?\n/);

    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      const trimmed = line.trim();

      // OpenAPI spec: strict zero `wallet` word (matching backend/scripts/validate-specs.mjs)
      if (isOpenApi && /\bwallet\b/i.test(line)) {
        violations.push({
          rule: 'OPENAPI_BANNED_WALLET_WORD',
          file: relFile,
          line: i + 1,
          message: `Banned word "wallet" detected in canonical OpenAPI spec: "${trimmed.slice(0, 120)}"`,
        });
      }

      // Drivo wallet terms (skip explicit negative guard comments/docs like "NO 'Ví Chủ xe'")
      for (const p of drivoWalletPatterns) {
        if (p.re.test(line) && !NEGATIVE_GUARD_CTX.test(line)) {
          violations.push({
            rule: p.rule,
            file: relFile,
            line: i + 1,
            message: `Banned Drivo wallet term "${p.label}" detected: "${trimmed.slice(0, 120)}"`,
          });
        }
      }

      // Marketing & legal claims: skip developer code comments in .ts/.tsx/.dart
      if (isCodeFile && isCommentLine(trimmed)) continue;

      for (const p of marketingPatterns) {
        if (p.re.test(line) && !NEGATIVE_GUARD_CTX.test(line)) {
          violations.push({
            rule: p.rule,
            file: relFile,
            line: i + 1,
            message: `Forbidden marketing/legal claim "${p.label}" detected: "${trimmed.slice(0, 120)}"`,
          });
        }
      }
    }
  }

  return {
    id: 'check_3_banned_terminology',
    name: 'Banned Financial & Legal Marketing Terminology',
    passed: violations.length === 0,
    metrics,
    violations,
  };
}

// ============================================================================
// CHECK 4: 7 Won't-Have & Forbidden Permissions/Packages
// ============================================================================
function runCheck4WontHaveAndPermissions() {
  const violations = [];
  const metrics = {
    sourceFilesScanned: 0,
    manifestFilesScanned: 0,
    pubspecsScanned: 0,
  };

  // 4a. Source / API / UI scan for Won't-Have features
  const sourceTargets = [
    ...walkFiles('packages/drivo_l10n/lib/l10n', ['.arb']),
    ...walkFiles('web/src', ['.ts', '.tsx']),
    ...walkFiles('apps/drivo_app/lib', ['.dart']),
    ...walkFiles('backend/src', ['.ts']),
  ];
  if (fs.existsSync(path.join(ROOT_DIR, 'openapi', 'openapi.yaml'))) {
    sourceTargets.push('openapi/openapi.yaml');
  }
  metrics.sourceFilesScanned = sourceTargets.length;

  const MOTO_PROHIBITION_CTX =
    /(?:nghi[êe]m\s+c[ấa]m|kh[ôo]ng\s+bao\s+g[ồo]m|kh[ôo]ng\s+h[ỗo]\s+tr[ợo]|kh[ôo]ng\s+cho\s+thu[êe]|zero\s+|no\s+motorbike|forbidden|prohibited|ch[ỉi]\s+h[ỗo]\s+tr[ợo]\s+[ôo]\s*t[ôo]|only\s+cars)/i;

  for (const relFile of sourceTargets) {
    const src = readRel(relFile);
    const lines = src.split(/\r?\n/);

    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      const trimmed = line.trim();

      // (1) ZERO motorbike rentals
      if (/(?:xe\s+m[áa]y|\bmotorbike\b|\bmotorcycle\b)/i.test(line)) {
        if (!MOTO_PROHIBITION_CTX.test(line)) {
          violations.push({
            rule: 'WONT_HAVE_MOTORBIKE_RENTAL',
            file: relFile,
            line: i + 1,
            message: `Forbidden motorbike rental reference in active code/UI/API: "${trimmed.slice(0, 120)}"`,
          });
        }
      }

      // (2) ZERO remote engine cut-off / kill-switch enabled or exposed as action/endpoint
      if (/remoteEngineCutoffAllowed\s*[:=]\s*true\b/i.test(line)) {
        violations.push({
          rule: 'WONT_HAVE_REMOTE_ENGINE_CUTOFF_ENABLED',
          file: relFile,
          line: i + 1,
          message: `remoteEngineCutoffAllowed MUST ALWAYS be false: "${trimmed.slice(0, 120)}"`,
        });
      }
      if (
        !isCommentLine(trimmed) &&
        /(?:@(?:Post|Put|Patch|Get)\([^)]*(?:cutoff|cut-off|immobilize|engine-kill)[^)]*\)|\b(?:triggerRemoteEngineCutoff|executeEngineCutOff|cutOffEngine|immobilizeVehicle|remoteEngineKillSwitch)\s*\()/i.test(
          line,
        )
      ) {
        violations.push({
          rule: 'WONT_HAVE_REMOTE_ENGINE_CUTOFF_ACTION',
          file: relFile,
          line: i + 1,
          message: `Forbidden remote engine cut-off endpoint/action detected: "${trimmed.slice(0, 120)}"`,
        });
      }

      // (3) ZERO Empty-leg single-seat / passenger pooling enabled
      if (
        !isCommentLine(trimmed) &&
        /\b(?:allowSingleSeat|singleSeatEnabled|passengerPoolingEnabled)\s*[:=]\s*true\b/i.test(
          line,
        )
      ) {
        violations.push({
          rule: 'WONT_HAVE_EMPTY_LEG_SINGLE_SEAT_POOLING',
          file: relFile,
          line: i + 1,
          message: `Empty-Leg single-seat/passenger pooling MUST NOT be enabled: "${trimmed.slice(0, 120)}"`,
        });
      }

      // (4) ZERO auto 5-star review logic enabled
      if (/\b(?:autoFiveStarEnabled|auto_five_star|autoFiveStar)\s*[:=]\s*true\b/i.test(line)) {
        violations.push({
          rule: 'WONT_HAVE_AUTO_FIVE_STAR_ENABLED',
          file: relFile,
          line: i + 1,
          message: `Auto 5-star review logic is strictly forbidden (autoFiveStarEnabled must be false): "${trimmed.slice(0, 120)}"`,
        });
      }
    }
  }

  // Verify OpenAPI paths contain ZERO engine cutoff / immobilizer endpoints
  if (fs.existsSync(path.join(ROOT_DIR, 'openapi', 'openapi.yaml'))) {
    const doc = yaml.load(readRel('openapi/openapi.yaml'));
    for (const routePath of Object.keys(doc?.paths || {})) {
      const lower = routePath.toLowerCase();
      if (
        lower.includes('cutoff') ||
        lower.includes('cut-off') ||
        lower.includes('kill-switch') ||
        lower.includes('immobilize')
      ) {
        violations.push({
          rule: 'OPENAPI_FORBIDDEN_ENGINE_CUTOFF_PATH',
          file: 'openapi/openapi.yaml',
          line: 1,
          message: `Forbidden remote engine cut-off / immobilizer route in OpenAPI: ${routePath}`,
        });
      }
    }
  }

  // Verify ReviewsService explicitly pins autoFiveStarEnabled: false
  const reviewsPath = 'backend/src/modules/reviews/reviews.service.ts';
  if (fs.existsSync(path.join(ROOT_DIR, reviewsPath))) {
    const reviewSrc = readRel(reviewsPath);
    if (!/autoFiveStarEnabled\s*:\s*false/.test(reviewSrc)) {
      violations.push({
        rule: 'WONT_HAVE_AUTO_FIVE_STAR_GUARD_MISSING',
        file: reviewsPath,
        line: 1,
        message: 'ReviewsService must explicitly enforce autoFiveStarEnabled: false.',
      });
    }
  }

  // 4b. Forbidden mobile background location permissions in Android/iOS manifests
  const manifestFiles = [
    ...walkFiles('apps', ['.xml', '.plist', '.xcprivacy', '.entitlements']),
    ...walkFiles('plugins', ['.xml', '.plist', '.xcprivacy', '.entitlements']),
  ];
  metrics.manifestFilesScanned = manifestFiles.length;

  const forbiddenPermTokens = [
    'ACCESS_BACKGROUND_LOCATION',
    'NSLocationAlwaysUsageDescription',
    'NSLocationAlwaysAndWhenInUseUsageDescription',
  ];

  for (const relFile of manifestFiles) {
    const src = readRel(relFile);
    const lines = src.split(/\r?\n/);
    for (let i = 0; i < lines.length; i++) {
      for (const token of forbiddenPermTokens) {
        if (lines[i].includes(token)) {
          violations.push({
            rule: 'FORBIDDEN_BACKGROUND_LOCATION_PERMISSION',
            file: relFile,
            line: i + 1,
            message: `Forbidden background location permission "${token}" detected.`,
          });
        }
      }
    }
    // Detect <key>UIBackgroundModes</key> ... <string>location</string>
    const bgBlockRe = /<key>\s*UIBackgroundModes\s*<\/key>\s*<array>([\s\S]*?)<\/array>/gi;
    let m;
    while ((m = bgBlockRe.exec(src)) !== null) {
      if (/<string>\s*location\s*<\/string>/i.test(m[1])) {
        const lineNo = src.slice(0, m.index).split(/\r?\n/).length;
        violations.push({
          rule: 'FORBIDDEN_IOS_UI_BACKGROUND_LOCATION',
          file: relFile,
          line: lineNo,
          message: 'Forbidden iOS UIBackgroundModes: location detected.',
        });
      }
    }
  }

  // 4c. Forbidden packages in any pubspec.yaml
  const pubspecs = [
    ...walkFiles('apps', ['pubspec.yaml']),
    ...walkFiles('packages', ['pubspec.yaml']),
    ...walkFiles('plugins', ['pubspec.yaml']),
  ];
  if (fs.existsSync(path.join(ROOT_DIR, 'pubspec.yaml'))) {
    pubspecs.unshift('pubspec.yaml');
  }
  metrics.pubspecsScanned = pubspecs.length;

  const forbiddenPackages = [
    { name: 'ffmpeg_kit_flutter', re: /^\s*ffmpeg_kit_flutter\s*:/ },
    { name: 'flutter_blue_plus', re: /^\s*flutter_blue_plus\s*:/ },
    { name: 'flutter_bloc', re: /^\s*flutter_bloc\s*:/ },
    { name: 'bloc', re: /^\s*bloc\s*:/ },
  ];

  for (const relFile of pubspecs) {
    const lines = readRel(relFile).split(/\r?\n/);
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      if (line.trim().startsWith('#')) continue;
      for (const pkg of forbiddenPackages) {
        if (pkg.re.test(line)) {
          violations.push({
            rule: 'FORBIDDEN_FLUTTER_PACKAGE',
            file: relFile,
            line: i + 1,
            message: `Forbidden package "${pkg.name}" declared in ${relFile}.`,
          });
        }
      }
    }
  }

  return {
    id: 'check_4_wont_have_and_permissions',
    name: "7 Won't-Have & Forbidden Permissions/Packages",
    passed: violations.length === 0,
    metrics,
    violations,
  };
}

// ============================================================================
// CHECK 5: Clean Architecture 4-Layer & Dual-Role Isolation
// ============================================================================
function runCheck5CleanArchAndDualRole() {
  const violations = [];
  const metrics = {
    cleanArchOutput: null,
    ownerStateProvidersChecked: 0,
    renterStateProvidersChecked: 0,
    dartFilesCheckedForBloc: 0,
  };

  // 5a. Run `dart run tool/check_clean_arch.dart`
  try {
    const out = execFileSync(
      process.platform === 'win32' ? 'dart.bat' : 'dart',
      ['run', 'tool/check_clean_arch.dart'],
      {
        cwd: ROOT_DIR,
        encoding: 'utf8',
        shell: process.platform === 'win32',
        stdio: ['ignore', 'pipe', 'pipe'],
      },
    );
    metrics.cleanArchOutput = out.trim();
  } catch (err) {
    const combined = `${err.stdout || ''}\n${err.stderr || ''}\n${err.message || ''}`.trim();
    metrics.cleanArchOutput = combined;
    violations.push({
      rule: 'CLEAN_ARCH_LINT_FAILED',
      file: 'tool/check_clean_arch.dart',
      line: 1,
      message: `dart run tool/check_clean_arch.dart failed: ${combined.slice(0, 400)}`,
    });
  }

  // 5b. Verify ZERO BLoC across apps/drivo_app/lib & packages/*/lib
  const dartFiles = [
    ...walkFiles('apps/drivo_app/lib', ['.dart']),
    ...walkFiles('packages', ['.dart']).filter((f) => f.includes('/lib/')),
  ];
  metrics.dartFilesCheckedForBloc = dartFiles.length;
  for (const relFile of dartFiles) {
    const lines = readRel(relFile).split(/\r?\n/);
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      if (isCommentLine(line.trim())) continue;
      if (
        /package:(?:flutter_)?bloc\//.test(line) ||
        /\b(?:BlocProvider|MultiBlocProvider|BlocBuilder|BlocConsumer|extends\s+Cubit<|extends\s+Bloc<)\b/.test(
          line,
        )
      ) {
        violations.push({
          rule: 'FORBIDDEN_BLOC_USAGE',
          file: relFile,
          line: i + 1,
          message: `BLoC is strictly forbidden (use flutter_riverpod 3.x only): "${line.trim().slice(0, 120)}"`,
        });
      }
    }
  }

  // 5c. Verify Riverpod autoDispose isolation on /r/* (renter) & /o/* (owner) application providers
  //     AND zero cross-role imports between features/owner/ and features/renter/
  const stateProviderRe =
    /\b(?:NotifierProvider|AsyncNotifierProvider|FutureProvider|StreamProvider|StateNotifierProvider|StateProvider)\b/;

  for (const role of ['owner', 'renter']) {
    const otherRole = role === 'owner' ? 'renter' : 'owner';
    const roleFiles = walkFiles(`apps/drivo_app/lib/features/${role}`, ['.dart']);
    for (const relFile of roleFiles) {
      const lines = readRel(relFile).split(/\r?\n/);

      // Check autoDispose on all application/ state providers
      if (relFile.includes('/application/')) {
        for (let i = 0; i < lines.length; i++) {
          const line = lines[i];
          if (isCommentLine(line.trim())) continue;
          if (stateProviderRe.test(line)) {
            if (role === 'owner') metrics.ownerStateProvidersChecked++;
            else metrics.renterStateProvidersChecked++;
            const windowText = lines.slice(i, i + 4).join(' ');
            if (!windowText.includes('autoDispose')) {
              violations.push({
                rule: 'DUAL_ROLE_PROVIDER_MISSING_AUTODISPOSE',
                file: relFile,
                line: i + 1,
                message: `Role-scoped ${role} provider must use .autoDispose for clean /r/* <-> /o/* teardown: "${line.trim()}"`,
              });
            }
          }
        }
      }

      // Check zero cross-role direct imports
      for (let i = 0; i < lines.length; i++) {
        const line = lines[i];
        if (/^\s*(?:import|export)\s+['"][^'"]+['"]/.test(line) && line.includes(`/features/${otherRole}/`)) {
          violations.push({
            rule: 'DUAL_ROLE_CROSS_IMPORT',
            file: relFile,
            line: i + 1,
            message: `Cross-role import between /${role}/ and /${otherRole}/ breaks Dual-Role isolation: "${line.trim()}"`,
          });
        }
      }
    }
  }

  return {
    id: 'check_5_clean_arch_and_dual_role',
    name: 'Clean Architecture 4-Layer & Dual-Role Isolation',
    passed: violations.length === 0,
    metrics,
    violations,
  };
}

// ============================================================================
// CHECK 6: .gitignore & Secret Hygiene
// ============================================================================
function runCheck6GitignoreAndSecrets() {
  const violations = [];
  const metrics = {
    gitVisibleFilesChecked: 0,
    configFilesScannedForPrivateKeys: 0,
  };

  let tracked = [];
  let untracked = [];
  try {
    tracked = execFileSync('git', ['ls-files'], {
      cwd: ROOT_DIR,
      encoding: 'utf8',
    })
      .split(/\r?\n/)
      .filter(Boolean);
    untracked = execFileSync('git', ['ls-files', '--others', '--exclude-standard'], {
      cwd: ROOT_DIR,
      encoding: 'utf8',
    })
      .split(/\r?\n/)
      .filter(Boolean);
  } catch (err) {
    violations.push({
      rule: 'GIT_INSPECTION_FAILED',
      file: '.gitignore',
      line: 1,
      message: `Unable to inspect git file status: ${err.message}`,
    });
    return {
      id: 'check_6_gitignore_and_secrets',
      name: '.gitignore & Secret Hygiene',
      passed: false,
      metrics,
      violations,
    };
  }

  const allGitVisible = [...new Set([...tracked, ...untracked].map(toPosix))];
  metrics.gitVisibleFilesChecked = allGitVisible.length;

  const forbiddenExtRe = /\.(?:sql|db|sqlite|sqlite3|dump|bak|jks|keystore|pem|key|p8|p12|mobileprovision)$/i;
  const forbiddenSecretNameRe =
    /(?:^|\/)(?:key\.properties|google-services\.json|GoogleService-Info\.plist|AuthKey_[^/]+\.p8|firebase-adminsdk[^/]*\.json|[^/]*service[-_]account[^/]*\.json)$/i;

  for (const relPath of allGitVisible) {
    const baseName = path.posix.basename(relPath);

    // Zero .sql, .db, .sqlite, keystores, .pem, .key, .p8, .p12
    if (forbiddenExtRe.test(relPath)) {
      violations.push({
        rule: 'GIT_FORBIDDEN_SENSITIVE_OR_DB_FILE',
        file: relPath,
        line: 1,
        message: `Forbidden database/secret/certificate file visible in git: ${relPath}`,
      });
    }

    // Zero .env files except *.env.example / .env.example
    if (
      (/^\.env(?:\..+)?$/i.test(baseName) || /\.env$/i.test(baseName)) &&
      baseName.toLowerCase() !== '.env.example'
    ) {
      violations.push({
        rule: 'GIT_FORBIDDEN_ENV_FILE',
        file: relPath,
        line: 1,
        message: `Forbidden .env file visible in git (only .env.example is allowed): ${relPath}`,
      });
    }

    // Zero credential / keystore config files
    if (forbiddenSecretNameRe.test(relPath)) {
      violations.push({
        rule: 'GIT_FORBIDDEN_CREDENTIAL_FILE',
        file: relPath,
        line: 1,
        message: `Forbidden secret/credential file visible in git: ${relPath}`,
      });
    }

    // Zero unauthorized .md files (ONLY root README.md is allowed)
    if (/\.(?:md|markdown)$/i.test(relPath) && relPath !== 'README.md') {
      violations.push({
        rule: 'GIT_UNAUTHORIZED_MARKDOWN_FILE',
        file: relPath,
        line: 1,
        message: `Unauthorized markdown file visible in git (only root README.md is allowed): ${relPath}`,
      });
    }
  }

  // Scan config/, deploy/, .github/workflows/, fastlane/ for embedded private keys
  const secretScanFiles = [
    ...walkFiles('config', ['.yaml', '.yml', '.json']),
    ...walkFiles('deploy', ['.yaml', '.yml', '.json']),
    ...walkFiles('.github/workflows', ['.yaml', '.yml']),
    ...walkFiles('apps/drivo_app/fastlane', null),
  ];
  metrics.configFilesScannedForPrivateKeys = secretScanFiles.length;

  const privateKeyRe = /-----BEGIN (?:RSA |EC |DSA |OPENSSH )?PRIVATE KEY-----/;
  for (const relFile of secretScanFiles) {
    const lines = readRel(relFile).split(/\r?\n/);
    for (let i = 0; i < lines.length; i++) {
      if (privateKeyRe.test(lines[i])) {
        violations.push({
          rule: 'EMBEDDED_PRIVATE_KEY_DETECTED',
          file: relFile,
          line: i + 1,
          message: `Embedded private key block detected in ${relFile}.`,
        });
      }
    }
  }

  return {
    id: 'check_6_gitignore_and_secrets',
    name: '.gitignore & Secret Hygiene',
    passed: violations.length === 0,
    metrics,
    violations,
  };
}

// ============================================================================
// MAIN RUNNER
// ============================================================================
function main() {
  const startedAt = Date.now();
  const checks = [
    runCheck1ApiParity(),
    runCheck2HardcodedConstants(),
    runCheck3BannedTerminology(),
    runCheck4WontHaveAndPermissions(),
    runCheck5CleanArchAndDualRole(),
    runCheck6GitignoreAndSecrets(),
  ];

  const totalViolations = checks.reduce((sum, c) => sum + c.violations.length, 0);
  const report = {
    scanner: 'drivo_compliance_audit',
    version: '2.0.0',
    timestamp: new Date().toISOString(),
    durationMs: Date.now() - startedAt,
    overallPassed: totalViolations === 0,
    totalViolations,
    checks,
  };

  if (JSON_ONLY) {
    process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);
  } else {
    console.log('========================================================================');
    console.log(' DRIVO AUTOMATED MONOREPO COMPLIANCE AUDIT (v2.0.0)');
    console.log('========================================================================');
    for (const check of checks) {
      const badge = check.passed ? 'PASS' : 'FAIL';
      console.log(`[${badge}] ${check.name} (${check.violations.length} violations)`);
      for (const v of check.violations) {
        console.log(`  - [${v.rule}] ${v.file}:${v.line} — ${v.message}`);
      }
    }
    console.log('------------------------------------------------------------------------');
    console.log(
      `SUMMARY: ${report.overallPassed ? 'ALL 6 CHECKS PASSED (0 violations)' : `FAILED (${totalViolations} total violations)`} in ${report.durationMs}ms`,
    );
    console.log('------------------------------------------------------------------------');
    console.log(
      JSON.stringify(
        {
          overallPassed: report.overallPassed,
          totalViolations: report.totalViolations,
          durationMs: report.durationMs,
          summary: checks.map((c) => ({
            id: c.id,
            passed: c.passed,
            violationCount: c.violations.length,
            metrics: c.metrics,
          })),
        },
        null,
        2,
      ),
    );
  }

  process.exit(totalViolations === 0 ? 0 : 1);
}

main();
