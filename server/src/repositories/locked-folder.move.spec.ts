import { Kysely, sql } from 'kysely';
import { PostgresJSDialect } from 'kysely-postgres-js';
import postgres from 'postgres';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { LockedFolderRepository } from 'src/repositories/locked-folder.repository.js';
import { DB } from 'src/schema/index.js';

const databaseUrl = process.env.GLASS_TEST_DATABASE_URL;

describe.skipIf(!databaseUrl)('locked folder moves on postgres', () => {
  let db: Kysely<DB>;
  let repository: LockedFolderRepository;
  const userId = '11111111-1111-4111-8111-111111111111';
  const unassignedId = '22222222-2222-4222-8222-222222222222';
  const movingId = '22222222-2222-4222-8222-222222222223';
  const coverId = '22222222-2222-4222-8222-222222222224';
  const sourceId = '33333333-3333-4333-8333-333333333333';
  const targetId = '33333333-3333-4333-8333-333333333334';

  beforeAll(async () => {
    db = new Kysely<DB>({
      dialect: new PostgresJSDialect({ postgres: postgres(databaseUrl!, { max: 1 }) }),
    });
    repository = new LockedFolderRepository(db);
    await sql`TRUNCATE locked_folder_asset, locked_folder, asset, "user", cluster_group CASCADE`.execute(db);
    await sql`INSERT INTO cluster_group (id, name) VALUES ('44444444-4444-4444-8444-444444444444', 'group')`.execute(db);
    await sql`
      INSERT INTO "user" (id, email, name, password, "clusterGroupId")
      VALUES (${userId}::uuid, 'locked@example.test', 'locked', 'x', '44444444-4444-4444-8444-444444444444')
    `.execute(db);
    for (const [id, checksum] of [
      [unassignedId, '11'],
      [movingId, '12'],
      [coverId, '13'],
    ] as const) {
      await sql`
        INSERT INTO asset (
          id, "ownerId", "originalPath", type, checksum, visibility,
          "fileCreatedAt", "fileModifiedAt", "originalFileName", "localDateTime", "checksumAlgorithm"
        ) VALUES (
          ${id}::uuid, ${userId}::uuid, ${'/locked/' + id}, 'IMAGE', decode(${checksum}, 'hex'), 'locked',
          now(), now(), 'photo.jpg', now(), 'sha1'
        )
      `.execute(db);
    }
    await sql`
      INSERT INTO locked_folder (id, "ownerId", name, "coverAssetId") VALUES
        (${sourceId}::uuid, ${userId}::uuid, 'Quelle', ${coverId}::uuid),
        (${targetId}::uuid, ${userId}::uuid, 'Ziel', null)
    `.execute(db);
    await sql`
      INSERT INTO locked_folder_asset ("folderId", "assetId") VALUES
        (${sourceId}::uuid, ${movingId}::uuid),
        (${sourceId}::uuid, ${coverId}::uuid)
    `.execute(db);
  });

  afterAll(async () => {
    await db?.destroy();
  });

  it('moves an unassigned locked photo into a folder', async () => {
    await repository.moveAssets(targetId, [unassignedId]);

    await expect(repository.listUnassignedAssetIds(userId)).resolves.not.toContain(unassignedId);
    await expect(repository.listAssetIds(targetId)).resolves.toContain(unassignedId);
  });

  it('moves a photo from one folder into another and clears a cover', async () => {
    await repository.moveAssets(targetId, [movingId, coverId]);

    await expect(repository.listAssetIds(sourceId)).resolves.toEqual([]);
    const target = await repository.listAssetIds(targetId);
    expect(target).toEqual(expect.arrayContaining([movingId, coverId, unassignedId]));
    const source = await repository.getById(sourceId, userId);
    expect(source?.coverAssetId).toBeNull();
  });
});
