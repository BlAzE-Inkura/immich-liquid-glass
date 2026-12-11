class GlassLockedFolder {
  const GlassLockedFolder({
    required this.id,
    required this.name,
    required this.assetCount,
    this.coverAssetId,
    this.unassigned = false,
  });

  final String id;
  final String name;
  final int assetCount;
  final String? coverAssetId;
  final bool unassigned;
}

enum LockedFolderFailure { missing, sessionExpired, rejected, other }

LockedFolderFailure classifyLockedFolderStatus(int statusCode) {
  if (statusCode == 404) {
    return LockedFolderFailure.missing;
  }
  if (statusCode == 401 || statusCode == 403) {
    return LockedFolderFailure.sessionExpired;
  }
  return LockedFolderFailure.other;
}

class LockedFolderRequestException implements Exception {
  const LockedFolderRequestException(this.failure);

  final LockedFolderFailure failure;
}
