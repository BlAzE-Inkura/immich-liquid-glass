import { ForeignKeyColumn, Table, Unique } from '@immich/sql-tools';
import { AssetTable } from 'src/schema/tables/asset.table.js';
import { LockedFolderTable } from 'src/schema/tables/locked-folder.table.js';

/** An asset belongs to at most one locked folder. Deleting the folder drops the link, not the photo. */
@Table('locked_folder_asset')
@Unique({ columns: ['assetId'] })
export class LockedFolderAssetTable {
  @ForeignKeyColumn(() => LockedFolderTable, { onDelete: 'CASCADE', onUpdate: 'CASCADE', primary: true })
  folderId!: string;

  @ForeignKeyColumn(() => AssetTable, { onDelete: 'CASCADE', onUpdate: 'CASCADE', primary: true })
  assetId!: string;
}
