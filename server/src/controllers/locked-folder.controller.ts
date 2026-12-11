import { Body, Controller, Delete, Get, HttpCode, HttpStatus, Param, Patch, Post, Put } from '@nestjs/common';
import { ApiTags } from '@nestjs/swagger';
import { Endpoint, HistoryBuilder } from 'src/decorators.js';
import { BulkIdResponseDto } from 'src/dtos/asset-ids.response.dto.js';
import type { AuthDto } from 'src/dtos/auth.dto.js';
import {
  CreateLockedFolderDto,
  LockedFolderAssetIdsDto,
  LockedFolderAssetsDto,
  LockedFolderResponseDto,
  SetLockedFolderCoverDto,
  UpdateLockedFolderDto,
} from 'src/dtos/locked-folder.dto.js';
import { ApiTag } from 'src/enum.js';
import { Auth, Authenticated } from 'src/middleware/auth.guard.js';
import { LockedFolderService } from 'src/services/locked-folder.service.js';
import { UUIDParamDto } from 'src/validation.js';

const history = new HistoryBuilder().added('v3.4.2');

@ApiTags(ApiTag.LockedFolders)
@Controller('locked-folders')
export class LockedFolderController {
  constructor(private service: LockedFolderService) {}

  @Get()
  @Authenticated()
  @Endpoint({
    summary: 'List locked folders',
    description:
      "List the authenticated user's locked folders, including asset counts and covers. Requires an elevated session. Folder names are not returned otherwise.",
    history,
  })
  list(@Auth() auth: AuthDto): Promise<LockedFolderResponseDto[]> {
    return this.service.list(auth);
  }

  @Post()
  @Authenticated()
  @Endpoint({
    summary: 'Create a locked folder',
    description: 'Create a folder for locked assets. Requires an elevated session.',
    history,
  })
  create(@Auth() auth: AuthDto, @Body() dto: CreateLockedFolderDto): Promise<LockedFolderResponseDto> {
    return this.service.create(auth, dto);
  }

  @Get('unassigned')
  @Authenticated()
  @Endpoint({
    summary: 'List locked assets without a folder',
    description: 'Locked assets owned by the user that are not in any locked folder. Requires an elevated session.',
    history,
  })
  listUnassigned(@Auth() auth: AuthDto): Promise<LockedFolderAssetsDto> {
    return this.service.listUnassigned(auth).then((assetIds) => ({ assetIds }));
  }

  @Patch(':id')
  @Authenticated()
  @Endpoint({
    summary: 'Rename a locked folder',
    description: 'Rename a locked folder owned by the user. Requires an elevated session.',
    history,
  })
  rename(
    @Auth() auth: AuthDto,
    @Param() { id }: UUIDParamDto,
    @Body() dto: UpdateLockedFolderDto,
  ): Promise<LockedFolderResponseDto> {
    return this.service.rename(auth, id, dto);
  }

  @Put(':id/cover')
  @Authenticated()
  @Endpoint({
    summary: 'Set a locked folder cover',
    description: 'Set or clear the cover. The asset must already be in the folder. Requires an elevated session.',
    history,
  })
  setCover(
    @Auth() auth: AuthDto,
    @Param() { id }: UUIDParamDto,
    @Body() dto: SetLockedFolderCoverDto,
  ): Promise<LockedFolderResponseDto> {
    return this.service.setCover(auth, id, dto);
  }

  @Delete(':id')
  @Authenticated()
  @HttpCode(HttpStatus.NO_CONTENT)
  @Endpoint({
    summary: 'Delete a locked folder',
    description:
      'Delete the folder and its assignments. The photos stay locked and become unassigned. Requires an elevated session.',
    history,
  })
  delete(@Auth() auth: AuthDto, @Param() { id }: UUIDParamDto): Promise<void> {
    return this.service.delete(auth, id);
  }

  @Get(':id/assets')
  @Authenticated()
  @Endpoint({
    summary: 'List assets in a locked folder',
    description: 'List asset IDs in a locked folder owned by the user. Requires an elevated session.',
    history,
  })
  listAssets(@Auth() auth: AuthDto, @Param() { id }: UUIDParamDto): Promise<LockedFolderAssetsDto> {
    return this.service.listAssets(auth, id).then((assetIds) => ({ assetIds }));
  }

  @Put(':id/assets')
  @Authenticated()
  @Endpoint({
    summary: 'Add assets to a locked folder',
    description:
      'Move locked assets owned by the user into this folder, including assets that already belong to another locked folder. Requires an elevated session.',
    history,
  })
  addAssets(
    @Auth() auth: AuthDto,
    @Param() { id }: UUIDParamDto,
    @Body() dto: LockedFolderAssetIdsDto,
  ): Promise<BulkIdResponseDto[]> {
    return this.service.addAssets(auth, id, dto.ids);
  }

  @Delete(':id/assets')
  @Authenticated()
  @HttpCode(HttpStatus.NO_CONTENT)
  @Endpoint({
    summary: 'Remove assets from a locked folder',
    description: 'Remove assets from the folder. The photos stay locked. Requires an elevated session.',
    history,
  })
  removeAssets(
    @Auth() auth: AuthDto,
    @Param() { id }: UUIDParamDto,
    @Body() dto: LockedFolderAssetIdsDto,
  ): Promise<void> {
    return this.service.removeAssets(auth, id, dto.ids);
  }
}
