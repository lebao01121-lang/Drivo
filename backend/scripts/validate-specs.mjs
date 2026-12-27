import fs from 'node:fs';
import path from 'node:path';
import yaml from 'js-yaml';

const rootDir = path.resolve(import.meta.dirname, '..', '..');

function validateOpenApiFile(fileName, expectedVersion, minPaths) {
  const openApiPath = path.join(rootDir, 'openapi', fileName);
  const raw = fs.readFileSync(openApiPath, 'utf8');
  const doc = yaml.load(raw);
  if (!doc || typeof doc !== 'object') {
    throw new Error(`${fileName} did not parse to an object`);
  }
  if (!String(doc.openapi || '').startsWith('3.0.')) {
    throw new Error(`Expected OpenAPI 3.0.x in ${fileName}, got: ${doc.openapi}`);
  }
  if (!doc.info?.title || !doc.info?.version) {
    throw new Error(`Missing info.title or info.version in ${fileName}`);
  }
  if (doc.info.version !== expectedVersion) {
    throw new Error(`Expected info.version ${expectedVersion} in ${fileName}, got: ${doc.info.version}`);
  }
  const pathKeys = Object.keys(doc.paths || {});
  if (pathKeys.length < minPaths) {
    throw new Error(`Expected >= ${minPaths} API paths in ${fileName}, found ${pathKeys.length}`);
  }
  const lower = raw.toLowerCase();
  if (lower.includes('ví chủ xe') || lower.includes('nạp ví') || /\bwallet\b/.test(lower)) {
    throw new Error(`Banned wallet terminology detected in ${fileName}`);
  }
  console.log(
    `OK: openapi/${fileName} valid (OpenAPI ${doc.openapi}, v${doc.info.version}, ${pathKeys.length} paths)`,
  );
}

function validateOpenApi() {
  validateOpenApiFile('openapi.yaml', '2.0.0', 195);
  validateOpenApiFile('openapi-v0.yaml', '1.0.0', 55);
  validateOpenApiFile('openapi-v1.5.yaml', '1.5.0', 110);
  validateOpenApiFile('openapi-v2.0.yaml', '2.0.0', 170);
}

function validateDockerCompose() {
  const composePath = path.join(rootDir, 'docker-compose.yml');
  const raw = fs.readFileSync(composePath, 'utf8');
  const doc = yaml.load(raw);
  if (!doc || typeof doc !== 'object' || !doc.services) {
    throw new Error('docker-compose.yml missing services block');
  }
  const requiredServices = ['postgres', 'redis', 'minio', 'minio-init'];
  for (const svc of requiredServices) {
    if (!doc.services[svc]) {
      throw new Error(`docker-compose.yml missing required service: ${svc}`);
    }
  }
  if (!String(doc.services.postgres.image).includes('postgis/postgis:16-3.4')) {
    throw new Error('postgres service must use postgis/postgis:16-3.4');
  }
  console.log(`OK: docker-compose.yml valid (${Object.keys(doc.services).join(', ')})`);
}

validateOpenApi();
validateDockerCompose();
