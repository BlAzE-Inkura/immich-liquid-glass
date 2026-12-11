import { createZodDto } from 'nestjs-zod';
import z from 'zod';
import { BulkIdsSchema } from 'src/dtos/asset-ids.response.dto.js';

const LockedFolderResponseSchema = z
  .object({
    id: z.uuidv4().describe('Folder ID'),
    name: z.string().describe('Folder name'),
    coverAssetId: z.uuidv4().nullable().describe('Cover asset ID'),
    assetCount: z.number().int().describe('Number of assets in the folder'),
    createdAt: z.string().meta({ format: 'date-time' }).describe('Created at'),
    updatedAt: z.string().meta({ format: 'date-time' }).describe('Updated at'),
  })
  .meta({ id: 'LockedFolderResponseDto' });

const CreateLockedFolderSchema = z
  .object({
    name: z.string().trim().min(1).max(255).describe('Folder name'),
  })
  .meta({ id: 'CreateLockedFolderDto' });

const UpdateLockedFolderSchema = z
  .object({
    name: z.string().trim().min(1).max(255).describe('Folder name'),
  })
  .meta({ id: 'UpdateLockedFolderDto' });

const SetLockedFolderCoverSchema = z
  .object({
    assetId: z.uuidv4().nullable().describe('Cover asset ID, or null to clear it'),
  })
  .meta({ id: 'SetLockedFolderCoverDto' });

const LockedFolderAssetsSchema = z
  .object({
    assetIds: z.array(z.uuidv4()).describe('Asset IDs'),
  })
  .meta({ id: 'LockedFolderAssetsDto' });

export class LockedFolderResponseDto extends createZodDto(LockedFolderResponseSchema) {}
export class CreateLockedFolderDto extends createZodDto(CreateLockedFolderSchema) {}
export class UpdateLockedFolderDto extends createZodDto(UpdateLockedFolderSchema) {}
export class SetLockedFolderCoverDto extends createZodDto(SetLockedFolderCoverSchema) {}
export class LockedFolderAssetsDto extends createZodDto(LockedFolderAssetsSchema) {}
export class LockedFolderAssetIdsDto extends createZodDto(BulkIdsSchema) {}
