import { NotFoundException, UnauthorizedException } from '@nestjs/common';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { BulkIdErrorReason } from 'src/dtos/asset-ids.response.dto.js';
import { AssetVisibility } from 'src/enum.js';
import { AssetRepository } from 'src/repositories/asset.repository.js';
import { LockedFolderRepository } from 'src/repositories/locked-folder.repository.js';
import { LockedFolderService } from 'src/services/locked-folder.service.js';
import { AuthFactory } from 'test/factories/auth.factory.js';
import { newUuid } from 'test/small.factory.js';

const folderRow = (ownerId: string) => ({
  id: newUuid(),
  ownerId,
  name: 'Tresor',
  coverAssetId: null,
  createdAt: new Date('2026-12-10T12:00:00.000Z'),
  updatedAt: new Date('2026-12-10T12:00:00.000Z'),
  assetCount: 0,
});

describe(LockedFolderService.name, () => {
  let repository: {
    listByOwner: ReturnType<typeof vi.fn>;
    getById: ReturnType<typeof vi.fn>;
    create: ReturnType<typeof vi.fn>;
    rename: ReturnType<typeof vi.fn>;
    setCover: ReturnType<typeof vi.fn>;
    delete: ReturnType<typeof vi.fn>;
    listAssetIds: ReturnType<typeof vi.fn>;
    listUnassignedAssetIds: ReturnType<typeof vi.fn>;
    moveAssets: ReturnType<typeof vi.fn>;
    removeAssets: ReturnType<typeof vi.fn>;
    containsAsset: ReturnType<typeof vi.fn>;
  };
  let assetRepository: { getByIds: ReturnType<typeof vi.fn> };
  let sut: LockedFolderService;

  beforeEach(() => {
    repository = {
      listByOwner: vi.fn(),
      getById: vi.fn(),
      create: vi.fn(),
      rename: vi.fn(),
      setCover: vi.fn(),
      delete: vi.fn(),
      listAssetIds: vi.fn(),
      listUnassignedAssetIds: vi.fn(),
      moveAssets: vi.fn(),
      removeAssets: vi.fn(),
      containsAsset: vi.fn(),
    };
    assetRepository = { getByIds: vi.fn() };
    sut = new LockedFolderService(
      repository as unknown as LockedFolderRepository,
      assetRepository as unknown as AssetRepository,
    );
  });

  it('refuses an unelevated session before reading any folder', async () => {
    const auth = AuthFactory.from().session({ hasElevatedPermission: false }).build();

    await expect(sut.list(auth)).rejects.toBeInstanceOf(UnauthorizedException);
    await expect(sut.listUnassigned(auth)).rejects.toBeInstanceOf(UnauthorizedException);
    await expect(sut.create(auth, { name: 'Geheim' })).rejects.toBeInstanceOf(UnauthorizedException);

    expect(repository.listByOwner).not.toHaveBeenCalled();
    expect(repository.listUnassignedAssetIds).not.toHaveBeenCalled();
    expect(repository.create).not.toHaveBeenCalled();
  });

  it('creates a folder for the elevated owner', async () => {
    const auth = AuthFactory.from().session({ hasElevatedPermission: true }).build();
    const created = folderRow(auth.user.id);
    repository.create.mockResolvedValue(created);

    await expect(sut.create(auth, { name: 'Tresor' })).resolves.toMatchObject({
      id: created.id,
      name: 'Tresor',
      assetCount: 0,
      coverAssetId: null,
    });
    expect(repository.create).toHaveBeenCalledWith(auth.user.id, 'Tresor');
  });

  it('moves only locked assets owned by the user', async () => {
    const auth = AuthFactory.from().session({ hasElevatedPermission: true }).build();
    const folder = folderRow(auth.user.id);
    const lockedId = newUuid();
    const foreignId = newUuid();
    const timelineId = newUuid();
    const missingId = newUuid();
    repository.getById.mockResolvedValue(folder);
    assetRepository.getByIds.mockResolvedValue([
      { id: lockedId, ownerId: auth.user.id, visibility: AssetVisibility.Locked, deletedAt: null },
      { id: foreignId, ownerId: newUuid(), visibility: AssetVisibility.Locked, deletedAt: null },
      { id: timelineId, ownerId: auth.user.id, visibility: AssetVisibility.Timeline, deletedAt: null },
    ]);

    const results = await sut.addAssets(auth, folder.id, [lockedId, foreignId, timelineId, missingId]);

    expect(repository.moveAssets).toHaveBeenCalledWith(folder.id, [lockedId]);
    expect(results).toEqual([
      { id: lockedId, success: true },
      { id: foreignId, success: false, error: BulkIdErrorReason.NO_PERMISSION },
      { id: timelineId, success: false, error: BulkIdErrorReason.NO_PERMISSION },
      { id: missingId, success: false, error: BulkIdErrorReason.NOT_FOUND },
    ]);
  });

  it('does not reveal another user folder name', async () => {
    const auth = AuthFactory.from().session({ hasElevatedPermission: true }).build();
    repository.getById.mockResolvedValue(undefined);

    await expect(sut.listAssets(auth, newUuid())).rejects.toBeInstanceOf(NotFoundException);
    expect(repository.listAssetIds).not.toHaveBeenCalled();
  });

  it('deletes the folder without changing asset visibility', async () => {
    const auth = AuthFactory.from().session({ hasElevatedPermission: true }).build();
    repository.delete.mockResolvedValue({ numDeletedRows: 1n });

    await expect(sut.delete(auth, 'folder-1')).resolves.toBeUndefined();
    expect(repository.delete).toHaveBeenCalledWith('folder-1', auth.user.id);
    expect(assetRepository.getByIds).not.toHaveBeenCalled();
  });
});
