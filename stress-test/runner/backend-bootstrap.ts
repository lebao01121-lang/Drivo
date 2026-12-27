import { ChildProcess, spawn, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import path from 'node:path';
import { StressHttpClient } from './http-client';

export interface BootstrappedBackend {
  baseUrl: string;
  hmacSecret: string;
  managed: boolean;
  stop: () => Promise<void>;
}

async function allocateFreePort(): Promise<number> {
  return new Promise<number>((resolve, reject) => {
    const server = net.createServer();
    server.unref();
    server.on('error', reject);
    server.listen(0, '127.0.0.1', () => {
      const address = server.address();
      if (!address || typeof address === 'string') {
        server.close(() => reject(new Error('Failed to allocate free TCP port')));
        return;
      }
      const { port } = address;
      server.close(() => resolve(port));
    });
  });
}

async function waitForHealth(
  baseUrl: string,
  timeoutMs: number,
  child?: ChildProcess,
): Promise<void> {
  const client = new StressHttpClient({ baseUrl, maxSockets: 4 });
  const deadline = Date.now() + timeoutMs;
  let lastError = 'no response';

  try {
    while (Date.now() < deadline) {
      if (child && child.exitCode !== null) {
        throw new Error(`Backend process exited prematurely with code ${child.exitCode}`);
      }
      try {
        const res = await client.get<{ status?: string }>('/health', { timeoutMs: 2000 });
        if (res.status === 200 && res.body?.status === 'ok') {
          return;
        }
        lastError = `HTTP ${res.status}`;
      } catch (err) {
        lastError = err instanceof Error ? err.message : String(err);
      }
      await new Promise((r) => setTimeout(r, 150));
    }
    throw new Error(`Timed out waiting for ${baseUrl}/health (${lastError})`);
  } finally {
    client.destroy();
  }
}

export async function bootstrapBackend(): Promise<BootstrappedBackend> {
  const hmacSecret =
    process.env.PSP_WEBHOOK_HMAC_KEY ?? 'local_dev_psp_hmac_placeholder_change_me';

  const externalUrl = process.env.TARGET_BASE_URL?.trim();
  if (externalUrl) {
    const normalized = externalUrl.replace(/\/+$/, '');
    await waitForHealth(normalized, 15_000);
    return {
      baseUrl: normalized,
      hmacSecret,
      managed: false,
      stop: async () => {},
    };
  }

  const repoRoot = path.resolve(__dirname, '..', '..');
  const backendDir = path.join(repoRoot, 'backend');
  const distMain = path.join(backendDir, 'dist', 'main.js');

  if (!fs.existsSync(distMain)) {
    const npmCmd = process.platform === 'win32' ? 'npm.cmd' : 'npm';
    const buildResult = spawnSync(npmCmd, ['run', 'build'], {
      cwd: backendDir,
      stdio: 'pipe',
      encoding: 'utf8',
    });
    if (buildResult.status !== 0 || !fs.existsSync(distMain)) {
      throw new Error(
        `Failed to build backend before stress verification:\n${buildResult.stdout}\n${buildResult.stderr}`,
      );
    }
  }

  const port = await allocateFreePort();
  const baseUrl = `http://127.0.0.1:${port}/v1`;
  const logs: string[] = [];

  const child = spawn(process.execPath, [distMain], {
    cwd: backendDir,
    env: {
      ...process.env,
      PORT: String(port),
      API_PREFIX: 'v1',
      NODE_ENV: 'test',
      ENABLE_SANDBOX_IPN: 'true',
      PSP_WEBHOOK_HMAC_KEY: hmacSecret,
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  });

  child.stdout?.on('data', (chunk: Buffer) => {
    if (logs.length < 40) {
      logs.push(chunk.toString('utf8').trim());
    }
  });
  child.stderr?.on('data', (chunk: Buffer) => {
    if (logs.length < 40) {
      logs.push(`[stderr] ${chunk.toString('utf8').trim()}`);
    }
  });

  const stop = async (): Promise<void> => {
    if (child.exitCode !== null || child.killed) {
      return;
    }
    await new Promise<void>((resolve) => {
      const killTimer = setTimeout(() => {
        try {
          child.kill('SIGKILL');
        } catch {
          // ignore
        }
        resolve();
      }, 3000);
      child.once('exit', () => {
        clearTimeout(killTimer);
        resolve();
      });
      try {
        child.kill('SIGTERM');
      } catch {
        clearTimeout(killTimer);
        resolve();
      }
    });
  };

  try {
    await waitForHealth(baseUrl, 20_000, child);
  } catch (err) {
    await stop();
    const tail = logs.slice(-10).join('\n');
    throw new Error(
      `${err instanceof Error ? err.message : String(err)}\nBackend startup logs:\n${tail}`,
    );
  }

  return {
    baseUrl,
    hmacSecret,
    managed: true,
    stop,
  };
}
