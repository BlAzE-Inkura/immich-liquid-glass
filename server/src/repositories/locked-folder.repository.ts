import { Injectable } from '@nestjs/common';
import { Kysely, sql } from 'kysely';
import { InjectKysely } from 'nestjs-kysely';
import { AssetVisibility } from 'src/enum.js';
import { DB } from 'src/schema/index.js';

export type LockedFolderRow = {
  id: string;
  ownerId: string;
  name: string;
  coverAssetId: string | null;
  createdAt: Date;
  updatedAt: Date;
  assetCount: number;
};

@Injectable()
export class LockedFolderRepository {
  constructor(@InjectKysely() private db: Kysely<DB>) {}

  listByOwner(ownerId: string): Promise<LockedFolderRow[]> {
    return this.db
      .selectFrom('locked_folder')
      .leftJoin('locked_folder_asset', 'locked_folder_asset.folderId', 'locked_folder.id')
      .select([
        'locked_folder.id',
        'locked_folder.ownerId',
        'locked_folder.name',
        'locked_folder.coverAssetId',
        'locked_folder.createdAt',
        'locked_folder.updatedAt',
      ])
      .select((eb) => eb.fn.count('locked_folder_asset.assetId').as('assetCount'))
      .where('locked_folder.ownerId', '=', ownerId)
      .groupBy('locked_folder.id')
      .orderBy('locked_folder.name', 'asc')
      .execute()
      .then((rows) => rows.map((row) => ({ ...row, assetCount: Number(row.assetCount) })));
  }

  getById(id: string, ownerId: string) {
    return this.db
      .selectFrom('locked_folder')
      .selectAll()
      .where('id', '=', id)
      .where('ownerId', '=', ownerId)
      .executeTakeFirst();
  }

  create(ownerId: string, name: string) {
    return this.db.insertInto('locked_folder').values({ ownerId, name }).returningAll().executeTakeFirstOrThrow();
  }

  rename(id: string, ownerId: string, name: string) {
    return this.db
      .updateTable('locked_folder')
      .set({ name })
      .where('id', '=', id)
      .where('ownerId', '=', ownerId)
      .returningAll()
      .executeTakeFirst();
  }

  setCover(id: string, ownerId: string, coverAssetId: string | null) {
    return this.db
      .updateTable('locked_folder')
      .set({ coverAssetId })
      .where('id', '=', id)
      .where('ownerId', '=', ownerId)
      .returningAll()
      .executeTakeFirst();
  }

  delete(id: string, ownerId: string) {
    return this.db.deleteFrom('locked_folder').where('id', '=', id).where('ownerId', '=', ownerId).executeTakeFirst();
  }

  listAssetIds(folderId: string): Promise<string[]> {
    return this.db
      .selectFrom('locked_folder_asset')
      .select('assetId')
      .where('folderId', '=', folderId)
      .orderBy('assetId', 'asc')
      .execute()
      .then((rows) => rows.map((row) => row.assetId));
  }

  listUnassignedAssetIds(ownerId: string): Promise<string[]> {
    return this.db
      .selectFrom('asset')
      .leftJoin('locked_folder_asset', 'locked_folder_asset.assetId', 'asset.id')
      .select('asset.id')
      .where('asset.ownerId', '=', ownerId)
      .where('asset.visibility', '=', AssetVisibility.Locked)
      .where('asset.deletedAt', 'is', null)
      .where('locked_folder_asset.assetId', 'is', null)
      .orderBy('asset.fileCreatedAt', 'desc')
      .execute()
      .then((rows) => rows.map((row) => row.id));
  }

  async moveAssets(folderId: string, assetIds: string[]): Promise<void> {
    if (assetIds.length === 0) {
      return;
    }
    await this.db.transaction().execute(async (tx) => {
      await tx
        .updateTable('locked_folder')
        .set({ coverAssetId: null })
        .where('coverAssetId', 'in', assetIds)
        .where('id', '!=', folderId)
        .execute();
      await tx.deleteFrom('locked_folder_asset').where('assetId', 'in', assetIds).execute();
      await tx
        .insertInto('locked_folder_asset')
        .values(assetIds.map((assetId) => ({ folderId, assetId })))
        .execute();
    });
  }

  removeAssets(folderId: string, assetIds: string[]) {
    if (assetIds.length === 0) {
      return Promise.resolve();
    }
    return this.db.transaction().execute(async (tx) => {
      await tx
        .updateTable('locked_folder')
        .set({ coverAssetId: null })
        .where('id', '=', folderId)
        .where('coverAssetId', 'in', assetIds)
        .execute();
      await tx
        .deleteFrom('locked_folder_asset')
        .where('folderId', '=', folderId)
        .where('assetId', 'in', assetIds)
        .execute();
    });
  }

  async containsAsset(folderId: string, assetId: string): Promise<boolean> {
    const row = await this.db
      .selectFrom('locked_folder_asset')
      .select(sql`1`.as('one'))
      .where('folderId', '=', folderId)
      .where('assetId', '=', assetId)
      .executeTakeFirst();
    return !!row;
  }
}
