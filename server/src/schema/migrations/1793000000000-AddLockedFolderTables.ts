import { Kysely, sql } from 'kysely';

// Locked-folder tables are not part of upstream Immich v3.4.2.
// Official images refuse to start while this row exists in kysely_migrations
// (Kysely: "corrupted migrations: previously executed migration ... is missing"),
// because production does not set allowUnorderedMigrations.
// Roll back with down(), or run that SQL plus:
// DELETE FROM kysely_migrations WHERE name = '1793000000000-AddLockedFolderTables';
export async function up(db: Kysely<any>): Promise<void> {
  await sql`CREATE TABLE "locked_folder" (
  "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
  "ownerId" uuid NOT NULL,
  "name" character varying NOT NULL,
  "coverAssetId" uuid,
  "createdAt" timestamp with time zone NOT NULL DEFAULT now(),
  "updatedAt" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "locked_folder_ownerId_fkey" FOREIGN KEY ("ownerId") REFERENCES "user" ("id") ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT "locked_folder_coverAssetId_fkey" FOREIGN KEY ("coverAssetId") REFERENCES "asset" ("id") ON UPDATE CASCADE ON DELETE SET NULL,
  CONSTRAINT "locked_folder_pkey" PRIMARY KEY ("id")
)`.execute(db);
  await sql`CREATE INDEX "locked_folder_ownerId_idx" ON "locked_folder" ("ownerId")`.execute(db);
  await sql`CREATE INDEX "locked_folder_coverAssetId_idx" ON "locked_folder" ("coverAssetId")`.execute(db);
  await sql`CREATE OR REPLACE TRIGGER "locked_folder_updatedAt"
  BEFORE UPDATE ON "locked_folder"
  FOR EACH ROW
  EXECUTE FUNCTION updated_at()`.execute(db);

  await sql`CREATE TABLE "locked_folder_asset" (
  "folderId" uuid NOT NULL,
  "assetId" uuid NOT NULL,
  CONSTRAINT "locked_folder_asset_folderId_fkey" FOREIGN KEY ("folderId") REFERENCES "locked_folder" ("id") ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT "locked_folder_asset_assetId_fkey" FOREIGN KEY ("assetId") REFERENCES "asset" ("id") ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT "locked_folder_asset_pkey" PRIMARY KEY ("folderId", "assetId"),
  CONSTRAINT "locked_folder_asset_assetId_uq" UNIQUE ("assetId")
)`.execute(db);
  await sql`CREATE INDEX "locked_folder_asset_assetId_idx" ON "locked_folder_asset" ("assetId")`.execute(db);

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
  await sql`CREATE TRIGGER "locked_folder_asset_on_unlock"
  AFTER UPDATE OF visibility ON "asset"
  FOR EACH ROW
  WHEN (OLD.visibility = 'locked' AND NEW.visibility IS DISTINCT FROM 'locked')
  EXECUTE FUNCTION locked_folder_asset_on_unlock()`.execute(db);
}

export async function down(db: Kysely<any>): Promise<void> {
  await sql`DROP TRIGGER IF EXISTS "locked_folder_asset_on_unlock" ON "asset"`.execute(db);
  await sql`DROP FUNCTION IF EXISTS locked_folder_asset_on_unlock()`.execute(db);
  await sql`DROP TABLE IF EXISTS "locked_folder_asset"`.execute(db);
  await sql`DROP TABLE IF EXISTS "locked_folder"`.execute(db);
}
