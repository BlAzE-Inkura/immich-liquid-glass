import 'package:immich_mobile/domain/models/locked_folder.model.dart';
import 'package:immich_mobile/services/api.service.dart';
import 'package:logging/logging.dart';
import 'package:openapi/api.dart';

class LockedFolderApiRepository {
  LockedFolderApiRepository(this._api);

  final ApiService _api;
  static final _log = Logger('LockedFolderApiRepository');

  Future<List<GlassLockedFolder>> list() async {
    final rows = await _guard(_api.lockedFoldersApi.listLockedFolders());
    return (rows ?? const <LockedFolderResponseDto>[])
        .map(
          (row) =>
              GlassLockedFolder(id: row.id, name: row.name, assetCount: row.assetCount, coverAssetId: row.coverAssetId),
        )
        .toList(growable: false);
  }

  Future<GlassLockedFolder> create(String name) async {
    final row = await _guard(_api.lockedFoldersApi.createLockedFolder(CreateLockedFolderDto(name: name)));
    return GlassLockedFolder(id: row?.id ?? '', name: row?.name ?? name, assetCount: row?.assetCount ?? 0);
  }

  Future<void> rename(String id, String name) {
    return _guard(_api.lockedFoldersApi.renameLockedFolder(id, UpdateLockedFolderDto(name: name)));
  }

  Future<void> setCover(String id, String? assetId) {
    return _guard(_api.lockedFoldersApi.setLockedFolderCover(id, SetLockedFolderCoverDto(assetId: assetId)));
  }

  Future<void> delete(String id) => _guard(_api.lockedFoldersApi.deleteLockedFolder(id));

  Future<List<String>> assetIds(String id) async {
    final dto = await _guard(_api.lockedFoldersApi.listLockedFolderAssets(id));
    return dto?.assetIds ?? const [];
  }

  Future<List<String>> unassignedIds() async {
    final dto = await _guard(_api.lockedFoldersApi.listUnassignedLockedAssets());
    return dto?.assetIds ?? const [];
  }

  Future<void> move(String folderId, List<String> assetIds) async {
    final rows = await _guard(_api.lockedFoldersApi.addLockedFolderAssets(folderId, BulkIdsDto(ids: assetIds)));
    final rejected = rows == null || rows.any((row) => !row.success);
    if (rejected) {
      throw const LockedFolderRequestException(LockedFolderFailure.rejected);
    }
  }

  Future<void> remove(String folderId, List<String> assetIds) {
    return _guard(_api.lockedFoldersApi.removeLockedFolderAssets(folderId, BulkIdsDto(ids: assetIds)));
  }

  Future<T> _guard<T>(Future<T> request) async {
    try {
      return await request;
    } on ApiException catch (error) {
      final failure = classifyLockedFolderStatus(error.code);
      _log.warning('locked folder request failed with status ${error.code}');
      throw LockedFolderRequestException(failure);
    }
  }
}
