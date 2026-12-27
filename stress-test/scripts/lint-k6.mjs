import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const stressRoot = path.resolve(__dirname, '..');
const k6Dir = path.join(stressRoot, 'k6');

const require = createRequire(import.meta.url);
let ts;
try {
  ts = require('typescript');
} catch {
  ts = require(path.resolve(stressRoot, '..', 'backend', 'node_modules', 'typescript'));
}

const REQUIRED_HELPER = 'lib/drivo-helpers.js';
const REQUIRED_SCENARIOS = [
  {
    file: '01_search_and_quote_storm.js',
    requiredTokens: ['SGN', 'HAN', '/vehicles/search', '/pricing/quotes', 'thresholds', 'scenarios'],
  },
  {
    file: '02_hot_vehicle_booking_and_multi_rtb.js',
    requiredTokens: ['500', 'Idempotency-Key', '/bookings', 'thresholds', 'scenarios'],
  },
  {
    file: '03_ipn_preauth_retry_storm.js',
    requiredTokens: ['X-Drivo-Signature', '/webhooks/psp/ipn', '/admin/ledger/reconciliation', 'thresholds', 'scenarios'],
  },
  {
    file: '04_iot_gps_1500_vehicles_telemetry.js',
    requiredTokens: ['1500', 'L3', 'L4', 'thresholds', 'scenarios'],
  },
];

const FORBIDDEN_NODE_IMPORTS = [
  /from\s+['"]node:/,
  /from\s+['"](fs|path|http|https|crypto|child_process|net)['"]/,
  /\brequire\s*\(/,
];

const FORBIDDEN_EXTENSIONS = ['.md', '.sql', '.db', '.sqlite', '.env'];

function collectFilesRecursive(dir) {
  const results = [];
  if (!fs.existsSync(dir)) return results;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (entry.name === 'node_modules' || entry.name === 'dist') continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      results.push(...collectFilesRecursive(full));
    } else {
      results.push(full);
    }
  }
  return results;
}

function parseAndCheckSyntax(filePath, sourceText) {
  const errors = [];
  const sourceFile = ts.createSourceFile(
    filePath,
    sourceText,
    ts.ScriptTarget.ES2022,
    true,
    ts.ScriptKind.JS,
  );

  // Extract parse diagnostics produced by the TypeScript parser
  const parseDiagnostics = sourceFile.parseDiagnostics ?? [];
  for (const diag of parseDiagnostics) {
    const pos = diag.start !== undefined ? sourceFile.getLineAndCharacterOfPosition(diag.start) : null;
    const loc = pos ? `:${pos.line + 1}:${pos.character + 1}` : '';
    errors.push(`Syntax error${loc}: ${ts.flattenDiagnosticMessageText(diag.messageText, '\n')}`);
  }

  const transpile = ts.transpileModule(sourceText, {
    fileName: filePath,
    reportDiagnostics: true,
    compilerOptions: {
      allowJs: true,
      target: ts.ScriptTarget.ES2022,
      module: ts.ModuleKind.ESNext,
    },
  });
  for (const diag of transpile.diagnostics ?? []) {
    if (diag.category === ts.DiagnosticCategory.Error) {
      errors.push(`Transpile error: ${ts.flattenDiagnosticMessageText(diag.messageText, '\n')}`);
    }
  }

  return { sourceFile, errors };
}

function analyzeExportsAndImports(sourceFile) {
  const imports = [];
  const exportedNames = new Set();
  let hasDefaultExport = false;

  ts.forEachChild(sourceFile, (node) => {
    if (ts.isImportDeclaration(node) && ts.isStringLiteral(node.moduleSpecifier)) {
      imports.push(node.moduleSpecifier.text);
    }
    const modifiers = ts.canHaveModifiers(node) ? ts.getModifiers(node) : undefined;
    const isExported = Boolean(modifiers?.some((m) => m.kind === ts.SyntaxKind.ExportKeyword));
    const isDefault = Boolean(modifiers?.some((m) => m.kind === ts.SyntaxKind.DefaultKeyword));

    if (ts.isExportAssignment(node)) {
      hasDefaultExport = true;
    } else if (isExported) {
      if (isDefault) {
        hasDefaultExport = true;
      }
      if (ts.isFunctionDeclaration(node) && node.name) {
        exportedNames.add(node.name.text);
      } else if (ts.isVariableStatement(node)) {
        for (const decl of node.declarationList.declarations) {
          if (ts.isIdentifier(decl.name)) {
            exportedNames.add(decl.name.text);
          }
        }
      }
    }
  });

  return { imports, exportedNames, hasDefaultExport };
}

function extractScenarioExecs(sourceText) {
  const execs = [];
  const regex = /\bexec\s*:\s*['"]([A-Za-z0-9_]+)['"]/g;
  let match;
  while ((match = regex.exec(sourceText)) !== null) {
    execs.push(match[1]);
  }
  return execs;
}

function main() {
  const failures = [];

  // 1. Repository hygiene check inside stress-test/
  for (const file of collectFilesRecursive(stressRoot)) {
    const lower = path.basename(file).toLowerCase();
    for (const ext of FORBIDDEN_EXTENSIONS) {
      if (lower.endsWith(ext) || lower === '.env' || lower.startsWith('.env.')) {
        failures.push(`Forbidden file found in stress-test/: ${path.relative(stressRoot, file)}`);
      }
    }
  }

  // 2. Validate helper library
  const helperPath = path.join(k6Dir, REQUIRED_HELPER);
  if (!fs.existsSync(helperPath)) {
    failures.push(`Missing required k6 helper: k6/${REQUIRED_HELPER}`);
  } else {
    const helperSource = fs.readFileSync(helperPath, 'utf8');
    const { errors } = parseAndCheckSyntax(helperPath, helperSource);
    for (const err of errors) {
      failures.push(`k6/${REQUIRED_HELPER}: ${err}`);
    }
    for (const pattern of FORBIDDEN_NODE_IMPORTS) {
      if (pattern.test(helperSource)) {
        failures.push(`k6/${REQUIRED_HELPER}: contains forbidden Node.js import (${pattern})`);
      }
    }
  }

  // 3. Validate all 4 k6 load test scripts
  for (const spec of REQUIRED_SCENARIOS) {
    const fullPath = path.join(k6Dir, spec.file);
    if (!fs.existsSync(fullPath)) {
      failures.push(`Missing required k6 script: k6/${spec.file}`);
      continue;
    }

    const sourceText = fs.readFileSync(fullPath, 'utf8');
    const { sourceFile, errors } = parseAndCheckSyntax(fullPath, sourceText);
    for (const err of errors) {
      failures.push(`k6/${spec.file}: ${err}`);
    }

    for (const pattern of FORBIDDEN_NODE_IMPORTS) {
      if (pattern.test(sourceText)) {
        failures.push(`k6/${spec.file}: contains forbidden Node.js import (${pattern})`);
      }
    }

    const { imports, exportedNames, hasDefaultExport } = analyzeExportsAndImports(sourceFile);
    if (!imports.includes('k6/http')) {
      failures.push(`k6/${spec.file}: must import 'k6/http'`);
    }
    if (!imports.includes('k6')) {
      failures.push(`k6/${spec.file}: must import from 'k6' (check/sleep/group)`);
    }
    if (!exportedNames.has('options')) {
      failures.push(`k6/${spec.file}: must export 'options' with scenarios & thresholds`);
    }

    const execHandlers = extractScenarioExecs(sourceText);
    if (execHandlers.length === 0 && !hasDefaultExport) {
      failures.push(`k6/${spec.file}: must export default function or named scenario exec functions`);
    }
    for (const handlerName of execHandlers) {
      if (!exportedNames.has(handlerName)) {
        failures.push(
          `k6/${spec.file}: scenario references exec '${handlerName}', which is not exported`,
        );
      }
    }

    for (const token of spec.requiredTokens) {
      if (!sourceText.includes(token)) {
        failures.push(`k6/${spec.file}: missing required V1.5 load-test marker '${token}'`);
      }
    }
  }

  if (failures.length > 0) {
    console.error(`[lint:k6] FAILED with ${failures.length} issue(s):`);
    for (const item of failures) {
      console.error(`  - ${item}`);
    }
    process.exit(1);
  }

  console.log(
    `[lint:k6] PASS: Validated k6/${REQUIRED_HELPER} + ${REQUIRED_SCENARIOS.length} k6 Tet-20x scripts (ESNext AST, k6 Goja imports, exported options/scenarios/thresholds, Drivo V1.5 markers, zero forbidden files).`,
  );
}

main();
