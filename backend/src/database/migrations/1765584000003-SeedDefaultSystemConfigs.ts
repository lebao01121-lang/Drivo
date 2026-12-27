import { MigrationInterface, QueryRunner } from 'typeorm';
import { DEFAULT_SYSTEM_CONFIGS } from '../../modules/system-config/system-config.defaults';

export class SeedDefaultSystemConfigs1765584000003 implements MigrationInterface {
  name = 'SeedDefaultSystemConfigs1765584000003';

  public async up(queryRunner: QueryRunner): Promise<void> {
    for (const cfg of DEFAULT_SYSTEM_CONFIGS) {
      await queryRunner.query(
        `
        INSERT INTO system_configs (key, value_json, value_type, category, description, is_public)
        VALUES ($1, $2::jsonb, $3, $4, $5, $6)
        ON CONFLICT (key) DO NOTHING;
        `,
        [
          cfg.key,
          JSON.stringify(cfg.value),
          cfg.valueType,
          cfg.category,
          cfg.description,
          cfg.isPublic,
        ],
      );
    }
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    const keys = DEFAULT_SYSTEM_CONFIGS.map((item) => item.key);
    await queryRunner.query(`DELETE FROM system_configs WHERE key = ANY($1::text[])`, [keys]);
  }
}
