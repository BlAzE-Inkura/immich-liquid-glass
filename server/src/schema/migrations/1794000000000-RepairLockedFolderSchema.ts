import { Kysely, sql } from 'kysely';

// 1793000000000 already ran on the NAS and must stay unchanged.
// sql-tools treats a function as drift when its pg_get_functiondef text differs
// from the decorator SQL and migration_overrides has no matching row. The same
// check expects an override for every trigger, a foreign-key index named
// locked_folder_asset_folderId_idx, and updateId because updated_at() writes it.
// This migration adds those, idempotently.
const lockedFolderUnlockFunctionSql = `CREATE OR REPLACE FUNCTION locked_folder_asset_on_unlock()
  RETURNS TRIGGER
  LANGUAGE PLPGSQL
  AS $$
    BEGIN
      DELETE FROM locked_folder_asset WHERE "assetId" = NEW.id;
      UPDATE locked_folder SET "coverAssetId" = NULL WHERE "coverAssetId" = NEW.id;
      RETURN NULL;
    END
  $$;`;

const lockedFolderUpdatedAtTriggerSql = `CREATE OR REPLACE TRIGGER "locked_folder_updatedAt"
  BEFORE UPDATE ON "locked_folder"
  FOR EACH ROW
  EXECUTE FUNCTION updated_at();`;

export async function up(db: Kysely<any>): Promise<void> {
  await sql`ALTER TABLE "locked_folder" ADD COLUMN IF NOT EXISTS "updateId" uuid NOT NULL DEFAULT immich_uuid_v7()`.execute(
    db,
  );
  await sql`CREATE INDEX IF NOT EXISTS "locked_folder_updateId_idx" ON "locked_folder" ("updateId")`.execute(db);
  await sql`CREATE INDEX IF NOT EXISTS "locked_folder_asset_folderId_idx" ON "locked_folder_asset" ("folderId")`.execute(
    db,
  );
  await sql.raw(lockedFolderUnlockFunctionSql).execute(db);
  await sql`CREATE OR REPLACE TRIGGER "locked_folder_asset_on_unlock"
  AFTER UPDATE OF visibility ON "asset"
  FOR EACH ROW
  WHEN (OLD.visibility = 'locked' AND NEW.visibility IS DISTINCT FROM 'locked')
  EXECUTE FUNCTION locked_folder_asset_on_unlock()`.execute(db);
  await sql`INSERT INTO "migration_overrides" ("name", "value") VALUES (
    'function_locked_folder_asset_on_unlock',
    jsonb_build_object('type', 'function', 'name', 'locked_folder_asset_on_unlock', 'sql', ${lockedFolderUnlockFunctionSql}::text)
  ) ON CONFLICT ("name") DO UPDATE SET "value" = EXCLUDED."value"`.execute(db);
  await sql`INSERT INTO "migration_overrides" ("name", "value") VALUES (
    'trigger_locked_folder_updatedAt',
    jsonb_build_object('type', 'trigger', 'name', 'locked_folder_updatedAt', 'sql', ${lockedFolderUpdatedAtTriggerSql}::text)
  ) ON CONFLICT ("name") DO UPDATE SET "value" = EXCLUDED."value"`.execute(db);
}

export async function down(db: Kysely<any>): Promise<void> {
  await sql`DELETE FROM "migration_overrides" WHERE "name" IN ('function_locked_folder_asset_on_unlock', 'trigger_locked_folder_updatedAt')`.execute(
    db,
  );
  await sql`DROP INDEX IF EXISTS "locked_folder_asset_folderId_idx"`.execute(db);
  await sql`DROP INDEX IF EXISTS "locked_folder_updateId_idx"`.execute(db);
  await sql`ALTER TABLE "locked_folder" DROP COLUMN IF EXISTS "updateId"`.execute(db);
  await sql`CREATE OR REPLACE FUNCTION locked_folder_asset_on_unlock()
  RETURNS trigger
  LANGUAGE plpgsql
  AS $$
  BEGIN
    DELETE FROM locked_folder_asset WHERE "assetId" = NEW.id;
    UPDATE locked_folder SET "coverAssetId" = NULL WHERE "coverAssetId" = NEW.id;
    RETURN NULL;
  END;
  $$`.execute(db);
}
