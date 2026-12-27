import { Injectable, NotFoundException } from '@nestjs/common';
import { SystemConfigCategory, SystemConfigValueType } from '../../common/domain.enums';
import { DEFAULT_SYSTEM_CONFIGS } from './system-config.defaults';

export interface SystemConfigRecord {
  key: string;
  value: unknown;
  valueType: SystemConfigValueType;
  category: SystemConfigCategory;
  description: string;
  isPublic: boolean;
  updatedAt: string;
}

@Injectable()
export class SystemConfigService {
  private readonly store = new Map<string, SystemConfigRecord>();

  constructor() {
    this.seedDefaults();
  }

  seedDefaults(): void {
    const now = new Date().toISOString();
    for (const item of DEFAULT_SYSTEM_CONFIGS) {
      if (!this.store.has(item.key)) {
        this.store.set(item.key, {
          key: item.key,
          value: item.value,
          valueType: item.valueType,
          category: item.category,
          description: item.description,
          isPublic: item.isPublic,
          updatedAt: now,
        });
      }
    }
  }

  listAll(): SystemConfigRecord[] {
    return Array.from(this.store.values()).sort((a, b) => a.key.localeCompare(b.key));
  }

  getPublicMap(): { version: string; updatedAt: string; configs: Record<string, unknown> } {
    const configs: Record<string, unknown> = {};
    let latestUpdatedAt = new Date(0).toISOString();
    for (const item of this.store.values()) {
      if (item.isPublic) {
        configs[item.key] = item.value;
        if (item.updatedAt > latestUpdatedAt) {
          latestUpdatedAt = item.updatedAt;
        }
      }
    }
    return {
      version: 'v0-dynamic',
      updatedAt: latestUpdatedAt,
      configs,
    };
  }

  getRecord(key: string): SystemConfigRecord {
    const record = this.store.get(key);
    if (!record) {
      throw new NotFoundException({
        code: 'SYSTEM_CONFIG_NOT_FOUND',
        message: `System config key "${key}" does not exist.`,
      });
    }
    return record;
  }

  getNumber(key: string): number {
    const record = this.getRecord(key);
    const num = Number(record.value);
    if (!Number.isFinite(num)) {
      throw new Error(`System config "${key}" is not a valid finite number.`);
    }
    return num;
  }

  getInteger(key: string): number {
    return Math.round(this.getNumber(key));
  }

  getBoolean(key: string): boolean {
    const record = this.getRecord(key);
    return Boolean(record.value);
  }

  updateConfig(key: string, value: unknown, description?: string): SystemConfigRecord {
    const existing = this.getRecord(key);
    if (
      (existing.valueType === SystemConfigValueType.NUMBER ||
        existing.valueType === SystemConfigValueType.INTEGER) &&
      (typeof value !== 'number' || !Number.isFinite(value))
    ) {
      throw new Error(`Invalid numeric value for system config "${key}".`);
    }
    const updated: SystemConfigRecord = {
      ...existing,
      value:
        existing.valueType === SystemConfigValueType.INTEGER
          ? Math.round(Number(value))
          : value,
      description: description ?? existing.description,
      updatedAt: new Date().toISOString(),
    };
    this.store.set(key, updated);
    return updated;
  }
}
