import {
  BadRequestException,
  Injectable,
  InternalServerErrorException,
  Optional,
} from '@nestjs/common';
import {
  createCipheriv,
  createDecipheriv,
  createHmac,
  randomBytes,
  scryptSync,
} from 'node:crypto';
import { SensitivePiiFieldType } from '../../common/domain.enums';

export interface GeneratedDataKey {
  plaintextDek: Buffer;
  wrappedDekBase64: string;
  keyVersion: string;
  kekId: string;
}

export interface KmsHealthReport {
  healthy: boolean;
  provider: string;
  region: string;
  keyAlias: string;
  activeKeyVersion: string;
  checkedAt: string;
}

export interface KmsKeyProvider {
  readonly providerName: string;
  readonly region: string;
  readonly keyAlias: string;
  getActiveKeyVersion(): string;
  generateDataKey(tenantId: string, keyVersion?: string): GeneratedDataKey;
  decryptDataKey(wrappedDekBase64: string, keyVersion: string, tenantId: string): Buffer;
  healthCheck(): KmsHealthReport;
}

export interface CloudKmsTransport {
  wrapKey(plaintextDek: Buffer, context: { kekId: string; keyVersion: string; tenantId: string }): Buffer;
  unwrapKey(wrappedDek: Buffer, context: { kekId: string; keyVersion: string; tenantId: string }): Buffer;
  ping?(): boolean;
}

export interface EncryptedFieldEnvelope {
  algorithm: 'AES-256-GCM';
  keyVersion: string;
  kekId: string;
  wrappedDekBase64: string;
  ivBase64: string;
  authTagBase64: string;
  ciphertextBase64: string;
  serialized: string;
  blindIndex: string;
  fieldType: SensitivePiiFieldType;
}

export interface FieldEncryptionContext {
  fieldType: SensitivePiiFieldType;
  tenantId?: string;
  recordId?: string;
}

const AES_GCM_IV_BYTES = 12; // 96-bit IV
const AES_GCM_TAG_BYTES = 16; // 128-bit auth tag
const DEK_BYTES = 32; // 256-bit DEK
const ENVELOPE_PREFIX = 'kms:v1';

/**
 * Local Vietnam-region Dev/Staging KMS Provider implementing AES-256-GCM envelope wrapping
 * with per-tenant AAD binding and key version rotation support.
 */
export class LocalVnDevKmsProvider implements KmsKeyProvider {
  readonly providerName = 'LOCAL_VN_DEV_KMS';
  readonly region: string;
  readonly keyAlias: string;
  private activeKeyVersion: string;
  private readonly kekRing = new Map<string, Buffer>();

  constructor(options?: {
    region?: string;
    keyAlias?: string;
    activeKeyVersion?: string;
    masterSecretHex?: string;
  }) {
    this.region = options?.region ?? process.env.KMS_REGION ?? 'vn-hcm-1';
    this.keyAlias = options?.keyAlias ?? process.env.KMS_KEY_ALIAS ?? 'alias/drivo-vn-pii-kek';
    this.activeKeyVersion = options?.activeKeyVersion ?? process.env.KMS_ACTIVE_KEY_VERSION ?? 'v1';

    const envHex = options?.masterSecretHex ?? process.env.KMS_MASTER_KEK_HEX;
    const isProd = (process.env.NODE_ENV ?? '').toLowerCase() === 'production';
    if (isProd && (!envHex || !/^[a-f0-9]{64}$/i.test(envHex.trim()))) {
      throw new InternalServerErrorException({
        code: 'KMS_MASTER_KEK_MISSING',
        message: 'KMS_MASTER_KEK_HEX (64 hex chars / 256-bit) is mandatory in production.',
      });
    }

    const baseKey =
      envHex && /^[a-f0-9]{64}$/i.test(envHex.trim())
        ? Buffer.from(envHex.trim(), 'hex')
        : scryptSync(
            'drivo_vn_local_dev_kms_kek_seed_non_prod_only',
            `${this.region}:${this.keyAlias}`,
            DEK_BYTES,
          );

    this.kekRing.set('v1', baseKey);
    // Support rotated key versions (e.g. v2) derived deterministically for seamless rotation tests
    this.kekRing.set(
      'v2',
      createHmac('sha256', baseKey).update(`kek-rotation:${this.keyAlias}:v2`).digest(),
    );
  }

  getActiveKeyVersion(): string {
    return this.activeKeyVersion;
  }

  rotateKeyVersion(nextVersion: string): void {
    if (!this.kekRing.has(nextVersion)) {
      const rootKey = this.kekRing.get('v1');
      if (!rootKey) {
        throw new InternalServerErrorException('Primary KEK v1 missing');
      }
      this.kekRing.set(
        nextVersion,
        createHmac('sha256', rootKey).update(`kek-rotation:${this.keyAlias}:${nextVersion}`).digest(),
      );
    }
    this.activeKeyVersion = nextVersion;
  }

  generateDataKey(tenantId: string, keyVersion?: string): GeneratedDataKey {
    const resolvedVersion = keyVersion ?? this.activeKeyVersion;
    const kek = this.resolveKek(resolvedVersion);
    const plaintextDek = randomBytes(DEK_BYTES);
    const wrapIv = randomBytes(AES_GCM_IV_BYTES);
    const cipher = createCipheriv('aes-256-gcm', kek, wrapIv, {
      authTagLength: AES_GCM_TAG_BYTES,
    });
    cipher.setAAD(Buffer.from(`drivo-dek-wrap|${this.region}|${tenantId}|${resolvedVersion}`, 'utf8'));
    const encryptedDek = Buffer.concat([cipher.update(plaintextDek), cipher.final()]);
    const wrapTag = cipher.getAuthTag();
    const wrappedBuffer = Buffer.concat([wrapIv, wrapTag, encryptedDek]);

    return {
      plaintextDek,
      wrappedDekBase64: wrappedBuffer.toString('base64'),
      keyVersion: resolvedVersion,
      kekId: `${this.region}:${this.keyAlias}`,
    };
  }

  decryptDataKey(wrappedDekBase64: string, keyVersion: string, tenantId: string): Buffer {
    const kek = this.resolveKek(keyVersion);
    const wrapped = Buffer.from(wrappedDekBase64, 'base64');
    if (wrapped.length <= AES_GCM_IV_BYTES + AES_GCM_TAG_BYTES) {
      throw new BadRequestException({
        code: 'KMS_WRAPPED_DEK_CORRUPTED',
        message: 'Wrapped DEK envelope is malformed or truncated.',
      });
    }
    const wrapIv = wrapped.subarray(0, AES_GCM_IV_BYTES);
    const wrapTag = wrapped.subarray(AES_GCM_IV_BYTES, AES_GCM_IV_BYTES + AES_GCM_TAG_BYTES);
    const encryptedDek = wrapped.subarray(AES_GCM_IV_BYTES + AES_GCM_TAG_BYTES);

    const decipher = createDecipheriv('aes-256-gcm', kek, wrapIv, {
      authTagLength: AES_GCM_TAG_BYTES,
    });
    decipher.setAAD(Buffer.from(`drivo-dek-wrap|${this.region}|${tenantId}|${keyVersion}`, 'utf8'));
    decipher.setAuthTag(wrapTag);
    return Buffer.concat([decipher.update(encryptedDek), decipher.final()]);
  }

  healthCheck(): KmsHealthReport {
    const activeKek = this.kekRing.get(this.activeKeyVersion);
    return {
      healthy: Boolean(activeKek && activeKek.length === DEK_BYTES),
      provider: this.providerName,
      region: this.region,
      keyAlias: this.keyAlias,
      activeKeyVersion: this.activeKeyVersion,
      checkedAt: new Date().toISOString(),
    };
  }

  private resolveKek(keyVersion: string): Buffer {
    const kek = this.kekRing.get(keyVersion);
    if (!kek) {
      throw new BadRequestException({
        code: 'KMS_KEY_VERSION_NOT_FOUND',
        message: `KMS KEK version "${keyVersion}" is not registered.`,
      });
    }
    return kek;
  }
}

/**
 * Cloud KMS Adapter Hook enabling drop-in wiring to VN Cloud HSM / AWS KMS / GCP Cloud KMS.
 */
export class CloudKmsAdapterProvider implements KmsKeyProvider {
  readonly providerName = 'CLOUD_KMS_ADAPTER';
  readonly region: string;
  readonly keyAlias: string;
  private readonly activeKeyVersion: string;

  constructor(
    private readonly transport: CloudKmsTransport,
    options?: { region?: string; keyAlias?: string; activeKeyVersion?: string },
  ) {
    this.region = options?.region ?? process.env.KMS_REGION ?? 'vn-hcm-1';
    this.keyAlias = options?.keyAlias ?? process.env.KMS_KEY_ALIAS ?? 'alias/drivo-vn-cloud-kms';
    this.activeKeyVersion = options?.activeKeyVersion ?? 'v1';
  }

  getActiveKeyVersion(): string {
    return this.activeKeyVersion;
  }

  generateDataKey(tenantId: string, keyVersion?: string): GeneratedDataKey {
    const resolvedVersion = keyVersion ?? this.activeKeyVersion;
    const kekId = `${this.region}:${this.keyAlias}`;
    const plaintextDek = randomBytes(DEK_BYTES);
    const wrapped = this.transport.wrapKey(plaintextDek, {
      kekId,
      keyVersion: resolvedVersion,
      tenantId,
    });
    return {
      plaintextDek,
      wrappedDekBase64: wrapped.toString('base64'),
      keyVersion: resolvedVersion,
      kekId,
    };
  }

  decryptDataKey(wrappedDekBase64: string, keyVersion: string, tenantId: string): Buffer {
    const kekId = `${this.region}:${this.keyAlias}`;
    return this.transport.unwrapKey(Buffer.from(wrappedDekBase64, 'base64'), {
      kekId,
      keyVersion,
      tenantId,
    });
  }

  healthCheck(): KmsHealthReport {
    return {
      healthy: this.transport.ping ? this.transport.ping() : true,
      provider: this.providerName,
      region: this.region,
      keyAlias: this.keyAlias,
      activeKeyVersion: this.activeKeyVersion,
      checkedAt: new Date().toISOString(),
    };
  }
}

export const KMS_KEY_PROVIDER_TOKEN = 'DRIVO_KMS_KEY_PROVIDER';

@Injectable()
export class KmsFieldEncryptionService {
  private readonly kmsProvider: KmsKeyProvider;
  private readonly blindIndexKey: Buffer;
  private encryptOpsByField = new Map<SensitivePiiFieldType, number>();

  constructor(@Optional() provider?: KmsKeyProvider) {
    this.kmsProvider = provider ?? new LocalVnDevKmsProvider();
    const pepperHex = process.env.PII_BLIND_INDEX_HMAC_KEY_HEX;
    const isProd = (process.env.NODE_ENV ?? '').toLowerCase() === 'production';
    if (isProd && (!pepperHex || !/^[a-f0-9]{64}$/i.test(pepperHex.trim()))) {
      throw new InternalServerErrorException({
        code: 'PII_BLIND_INDEX_KEY_MISSING',
        message: 'PII_BLIND_INDEX_HMAC_KEY_HEX (64 hex chars) is mandatory in production.',
      });
    }
    this.blindIndexKey =
      pepperHex && /^[a-f0-9]{64}$/i.test(pepperHex.trim())
        ? Buffer.from(pepperHex.trim(), 'hex')
        : scryptSync(
            'drivo_vn_blind_index_hmac_pepper_non_prod_only',
            'drivo-law-91-2025-blind-index',
            DEK_BYTES,
          );
  }

  getProvider(): KmsKeyProvider {
    return this.kmsProvider;
  }

  healthCheck(): KmsHealthReport {
    return this.kmsProvider.healthCheck();
  }

  getEncryptOperationCounts(): Record<string, number> {
    const out: Record<string, number> = {};
    for (const [k, v] of this.encryptOpsByField.entries()) {
      out[k] = v;
    }
    return out;
  }

  computeBlindIndex(plaintext: string, fieldType: SensitivePiiFieldType): string {
    const normalized = this.normalizeForBlindIndex(plaintext);
    if (!normalized) {
      throw new BadRequestException({
        code: 'EMPTY_PII_PLAINTEXT',
        message: `Cannot compute blind_index for empty ${fieldType}.`,
      });
    }
    return createHmac('sha256', this.blindIndexKey)
      .update(`${fieldType}:${normalized}`)
      .digest('hex');
  }

  encryptField(plaintext: string, context: FieldEncryptionContext): EncryptedFieldEnvelope {
    const clean = plaintext.trim();
    if (!clean) {
      throw new BadRequestException({
        code: 'EMPTY_PII_PLAINTEXT',
        message: `Cannot encrypt empty ${context.fieldType}.`,
      });
    }

    const tenantId = context.tenantId ?? 'drivo-vn';
    const recordId = context.recordId ?? 'global';
    const dataKey = this.kmsProvider.generateDataKey(tenantId);

    try {
      const iv = randomBytes(AES_GCM_IV_BYTES);
      const cipher = createCipheriv('aes-256-gcm', dataKey.plaintextDek, iv, {
        authTagLength: AES_GCM_TAG_BYTES,
      });
      cipher.setAAD(
        Buffer.from(
          `${tenantId}|${context.fieldType}|${recordId}|${dataKey.keyVersion}`,
          'utf8',
        ),
      );
      const ciphertext = Buffer.concat([cipher.update(clean, 'utf8'), cipher.final()]);
      const authTag = cipher.getAuthTag();

      const ivBase64 = iv.toString('base64');
      const authTagBase64 = authTag.toString('base64');
      const ciphertextBase64 = ciphertext.toString('base64');
      const serialized = [
        ENVELOPE_PREFIX,
        dataKey.keyVersion,
        Buffer.from(dataKey.kekId, 'utf8').toString('base64url'),
        dataKey.wrappedDekBase64,
        ivBase64,
        authTagBase64,
        ciphertextBase64,
      ].join(':');

      const blindIndex = this.computeBlindIndex(clean, context.fieldType);
      this.encryptOpsByField.set(
        context.fieldType,
        (this.encryptOpsByField.get(context.fieldType) ?? 0) + 1,
      );

      return {
        algorithm: 'AES-256-GCM',
        keyVersion: dataKey.keyVersion,
        kekId: dataKey.kekId,
        wrappedDekBase64: dataKey.wrappedDekBase64,
        ivBase64,
        authTagBase64,
        ciphertextBase64,
        serialized,
        blindIndex,
        fieldType: context.fieldType,
      };
    } finally {
      dataKey.plaintextDek.fill(0);
    }
  }

  decryptField(serializedEnvelope: string, context: FieldEncryptionContext): string {
    const parts = serializedEnvelope.split(':');
    // Format: kms : v1 : keyVersion : kekIdB64Url : wrappedDekB64 : ivB64 : authTagB64 : ciphertextB64
    if (parts.length !== 8 || `${parts[0]}:${parts[1]}` !== ENVELOPE_PREFIX) {
      throw new BadRequestException({
        code: 'INVALID_ENCRYPTED_ENVELOPE',
        message: 'Field ciphertext does not match KMS AES-256-GCM envelope format.',
      });
    }

    const keyVersion = parts[2];
    const wrappedDekBase64 = parts[4];
    const iv = Buffer.from(parts[5], 'base64');
    const authTag = Buffer.from(parts[6], 'base64');
    const ciphertext = Buffer.from(parts[7], 'base64');

    if (iv.length !== AES_GCM_IV_BYTES || authTag.length !== AES_GCM_TAG_BYTES) {
      throw new BadRequestException({
        code: 'INVALID_AES_GCM_PARAMETERS',
        message: 'AES-256-GCM requires a 96-bit IV and 128-bit authentication tag.',
      });
    }

    const tenantId = context.tenantId ?? 'drivo-vn';
    const recordId = context.recordId ?? 'global';
    const plaintextDek = this.kmsProvider.decryptDataKey(wrappedDekBase64, keyVersion, tenantId);

    try {
      const decipher = createDecipheriv('aes-256-gcm', plaintextDek, iv, {
        authTagLength: AES_GCM_TAG_BYTES,
      });
      decipher.setAAD(
        Buffer.from(`${tenantId}|${context.fieldType}|${recordId}|${keyVersion}`, 'utf8'),
      );
      decipher.setAuthTag(authTag);
      const decrypted = Buffer.concat([decipher.update(ciphertext), decipher.final()]);
      return decrypted.toString('utf8');
    } catch {
      throw new BadRequestException({
        code: 'KMS_FIELD_DECRYPTION_OR_TAMPER_ERROR',
        message: 'Failed to decrypt or authenticate KMS AES-256-GCM field envelope.',
      });
    } finally {
      plaintextDek.fill(0);
    }
  }

  private normalizeForBlindIndex(raw: string): string {
    return raw.trim().toUpperCase().replace(/[\s.-]+/g, '');
  }
}
