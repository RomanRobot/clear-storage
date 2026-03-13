/// Represents incremental progress reported during an active scan.
class ScanProgress {
  final int scannedFiles;
  final int scannedDirs;
  final int totalBytesFound;
  final String currentPath;

  const ScanProgress({
    required this.scannedFiles,
    required this.scannedDirs,
    required this.totalBytesFound,
    required this.currentPath,
  });

  ScanProgress copyWith({
    int? scannedFiles,
    int? scannedDirs,
    int? totalBytesFound,
    String? currentPath,
  }) =>
      ScanProgress(
        scannedFiles: scannedFiles ?? this.scannedFiles,
        scannedDirs: scannedDirs ?? this.scannedDirs,
        totalBytesFound: totalBytesFound ?? this.totalBytesFound,
        currentPath: currentPath ?? this.currentPath,
      );

  static const empty = ScanProgress(
    scannedFiles: 0,
    scannedDirs: 0,
    totalBytesFound: 0,
    currentPath: '',
  );
}
