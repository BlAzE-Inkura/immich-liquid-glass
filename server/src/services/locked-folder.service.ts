import { BadRequestException, Injectable, NotFoundException, UnauthorizedException } from '@nestjs/common';
import { BulkIdErrorReason, BulkIdResponseDto } from 'src/dtos/asset-ids.response.dto.js';
import { AuthDto } from 'src/dtos/auth.dto.js';
import {
  CreateLockedFolderDto,
  LockedFolderResponseDto,
  SetLockedFolderCoverDto,
  UpdateLockedFolderDto,
} from 'src/dtos/locked-folder.dto.js';
import { AssetVisibility } from 'src/enum.js';
import { AssetRepository } from 'src/repositories/asset.repository.js';
import { LockedFolderRepository } from 'src/repositories/locked-folder.repository.js';
import { requireElevatedPermission } from 'src/utils/access.js';
import { asDateTimeString } from 'src/utils/date.js';

@Injectable()
export class LockedFolderService {
  constructor(
    private repository: LockedFolderRepository,
    private assetRepository: AssetRepository,
  ) {}

  async list(auth: AuthDto): Promise<LockedFolderResponseDto[]> {
    this.requireElevated(auth);
    const rows = await this.repository.listByOwner(auth.user.id);
    return rows.map((row) => this.map(row));
  }

  async create(auth: AuthDto, dto: CreateLockedFolderDto): Promise<LockedFolderResponseDto> {
    this.requireElevated(auth);
    const created = await this.repository.create(auth.user.id, dto.name);
    return this.map({ ...created, assetCount: 0 });
  }

  async rename(auth: AuthDto, id: string, dto: UpdateLockedFolderDto): Promise<LockedFolderResponseDto> {
    this.requireElevated(auth);
    const updated = await this.repository.rename(id, auth.user.id, dto.name);
    if (!updated) {
      throw new NotFoundException('Locked folder not found');
    }
    const rows = await this.repository.listByOwner(auth.user.id);
    const row = rows.find((item) => item.id === id);
    return this.map(row ?? { ...updated, assetCount: 0 });
  }

  async setCover(auth: AuthDto, id: string, dto: SetLockedFolderCoverDto): Promise<LockedFolderResponseDto> {
    this.requireElevated(auth);
    const folder = await this.requireOwned(auth, id);
    if (dto.assetId && !(await this.repository.containsAsset(folder.id, dto.assetId))) {
      throw new BadRequestException('Cover asset must belong to this folder');
    }
    const updated = await this.repository.setCover(folder.id, auth.user.id, dto.assetId);
    if (!updated) {
      throw new NotFoundException('Locked folder not found');
    }
    const assetIds = await this.repository.listAssetIds(folder.id);
    const count = assetIds.length;
    return this.map({ ...updated, assetCount: count });
  }

  async delete(auth: AuthDto, id: string): Promise<void> {
    this.requireElevated(auth);
    const result = await this.repository.delete(id, auth.user.id);
    if (!result || Number(result.numDeletedRows) === 0) {
      throw new NotFoundException('Locked folder not found');
    }
  }

  async addAssets(auth: AuthDto, id: string, assetIds: string[]): Promise<BulkIdResponseDto[]> {
    this.requireElevated(auth);
    await this.requireOwned(auth, id);
    const { accepted, results } = await this.partitionLockedAssets(auth, assetIds);
    if (accepted.length > 0) {
      await this.repository.moveAssets(id, accepted);
    }
    return results;
  }

  async removeAssets(auth: AuthDto, id: string, assetIds: string[]): Promise<void> {
    this.requireElevated(auth);
    await this.requireOwned(auth, id);
    await this.repository.removeAssets(id, assetIds);
  }

  async listAssets(auth: AuthDto, id: string): Promise<string[]> {
    this.requireElevated(auth);
    await this.requireOwned(auth, id);
    return this.repository.listAssetIds(id);
  }

  async listUnassigned(auth: AuthDto): Promise<string[]> {
    this.requireElevated(auth);
    return this.repository.listUnassignedAssetIds(auth.user.id);
  }

  private requireElevated(auth: AuthDto) {
    try {
      requireElevatedPermission(auth);
    } catch {
      throw new UnauthorizedException('Elevated permission is required');
    }
  }

  private async requireOwned(auth: AuthDto, id: string) {
    const folder = await this.repository.getById(id, auth.user.id);
    if (!folder) {
      throw new NotFoundException('Locked folder not found');
    }
    return folder;
  }

  private async partitionLockedAssets(auth: AuthDto, assetIds: string[]) {
    const unique = [...new Set(assetIds)];
    const assets = unique.length === 0 ? [] : await this.assetRepository.getByIds(unique);
    const byId = new Map(assets.map((asset) => [asset.id, asset]));
    const accepted: string[] = [];
    const results: BulkIdResponseDto[] = [];

    for (const id of unique) {
      const asset = byId.get(id);
      const ownedLocked =
        asset &&
        asset.ownerId === auth.user.id &&
        asset.visibility === AssetVisibility.Locked &&
        asset.deletedAt === null;
      if (!ownedLocked) {
        results.push({
          id,
          success: false,
          error: asset ? BulkIdErrorReason.NO_PERMISSION : BulkIdErrorReason.NOT_FOUND,
        });
        continue;
      }
      accepted.push(id);
      results.push({ id, success: true });
    }

    return { accepted, results };
  }

  private map(row: {
    id: string;
    name: string;
    coverAssetId: string | null;
    assetCount: number;
    createdAt: Date | string;
    updatedAt: Date | string;
  }): LockedFolderResponseDto {
    return {
      id: row.id,
      name: row.name,
      coverAssetId: row.coverAssetId,
      assetCount: row.assetCount,
      createdAt: asDateTimeString(row.createdAt),
      updatedAt: asDateTimeString(row.updatedAt),
    };
  }
}
