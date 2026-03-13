# clear-storage

Local-only Android storage analyser — V1.

---

## Architecture Summary

Clear-storage follows a clean, layered architecture that is intentionally minimal for V1 while remaining cross-platform-ready.

```
Presentation  →  Application  →  Domain
                      ↓
              Ports (interfaces)
                      ↓
             Infrastructure (adapters)
```

### Layers

| Layer | Location | Responsibility |
|---|---|---|
| Domain | `mobile/lib/domain/` | Core models + TreeAggregator |
| Ports | `mobile/lib/ports/` | Abstract interfaces (scanner, repos) |
| Application | `mobile/lib/application/` | Use cases |
| Infrastructure | `mobile/lib/infrastructure/` | AndroidScannerAdapter, SqliteStorage |
| Presentation | `mobile/lib/presentation/` | ScanController, ScanScreen |
| DI | `mobile/lib/di/` | CompositionRoot |
| Go engine | `go/engine/` | Aggregation logic + tests |

---

## Dependency Graph

```
ScanScreen
  └─ ScanController
       ├─ RunScanUseCase
       │    ├─ ScannerPort  ──► AndroidScannerAdapter
       │    ├─ ScanRepository ─┐
       │    ├─ EntryRepository ├─► SqliteStorage
       │    ├─ AggregateRepository ─┘
       │    └─ TreeAggregator
       ├─ ObserveProgressUseCase
       │    └─ ScannerPort
       ├─ GetResultsUseCase
       │    └─ AggregateRepository ──► SqliteStorage
       └─ CancelScanUseCase
            ├─ ScannerPort
            └─ ScanRepository ──► SqliteStorage
```

---

## Setup & Run

### Prerequisites

- [Flutter](https://flutter.dev/docs/get-started/install) ≥ 3.19
- Android SDK with API 24+ emulator or physical device
- [Go](https://go.dev/dl/) ≥ 1.21 (for engine tests only)

### Flutter app

```bash
cd mobile
flutter pub get
flutter run
```

### Go engine tests

```bash
cd go/engine
go test ./... -v
```

---

## SQLite Schema

| Table | Purpose |
|---|---|
| `scan_sessions` | Scan metadata (id, status, root path, timestamps) |
| `entries` | Raw file/directory entries per session |
| `directory_aggregates` | Rolled-up directory sizes per session |

Migration is handled automatically by `SqliteStorage.open()` on first launch.

---

## Android Storage Limitations (V1)

1. **Scoped storage (API 29+)**: Apps can only access their own sandboxed files
   and media via `MediaStore` without special permissions.

2. **READ_EXTERNAL_STORAGE** is deprecated on API 33+; replaced by granular
   `READ_MEDIA_*` permissions which only cover media files.

3. **MANAGE_EXTERNAL_STORAGE**: Grants full file-system access but requires the
   user to manually enable "All files access" in device Settings. The app
   requests this at runtime. Without it, only the app's own directories and
   `/storage/emulated/0` visible media are accessible.

4. **System directories** (`/data`, `/proc`, `/sys`, etc.) are always
   inaccessible without root access.

**V1 approach**: Scan `/storage/emulated/0` (primary external storage) with
`MANAGE_EXTERNAL_STORAGE` requested. Prompt the user to grant it via the
Settings deep-link method in `MainActivity.requestManageStoragePermission()`.

---

## How to Replace the Scanner Adapter for iOS

1. Create `mobile/lib/infrastructure/ios_scanner_adapter.dart` implementing
   `ScannerPort` using `NSFileManager` / POSIX APIs via a Flutter platform
   channel (see `AndroidScannerAdapter` as the template).

2. In `mobile/lib/di/composition_root.dart`, replace:
   ```dart
   final scanner = AndroidScannerAdapter();
   ```
   with:
   ```dart
   import '../infrastructure/ios_scanner_adapter.dart';
   // ...
   final scanner = IosScannerAdapter();
   ```

3. Add the Swift/ObjC Flutter plugin in `mobile/ios/Runner/` implementing the
   same three channel names:
   - `com.example.clearstorage/scanner`
   - `com.example.clearstorage/scanner_progress`
   - `com.example.clearstorage/scanner_entries`

No other code changes are required — the architecture fully isolates the
platform adapter behind `ScannerPort`.

---

## Go Engine

`go/engine/` contains pure Go aggregation logic mirroring the Dart
`TreeAggregator`. It includes:

- `models.go` — `Entry`, `DirectoryNode`, `Summary`
- `aggregator.go` — `Aggregate()`, `TopNDirs()`, `BuildSummary()` (public API)
- `aggregator_test.go` — unit tests

**TODO**: Wire Go aggregation into Dart via `dart:ffi` / `gomobile` binding.
The interface boundary is `BuildSummary(entries, rootPath, topN)` — once the
binding is set up, swap the Dart `TreeAggregator` body to call through FFI.

---

## Test Suite

| Test file | Covers |
|---|---|
| `mobile/test/tree_aggregator_test.dart` | TreeAggregator size rollup + topN |
| `mobile/test/run_scan_use_case_test.dart` | RunScanUseCase orchestration (mocked ports) |
| `go/engine/aggregator_test.go` | Go aggregation correctness |

Run Flutter tests:
```bash
cd mobile && flutter test
```

Run Go tests:
```bash
cd go/engine && go test ./... -v
```