import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'scan_controller.dart';

/// Main scan screen.
///
/// Displays scan controls, live progress, and top-directory results.
class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  // Default root path: external storage on Android.
  static const _defaultRootPath = '/storage/emulated/0';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Clear Storage')),
      body: Consumer<ScanController>(
        builder: (context, controller, _) {
          return _buildBody(context, controller);
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, ScanController controller) {
    final state = controller.state;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildControls(context, controller, state),
          const SizedBox(height: 16),
          Expanded(child: _buildContent(state)),
        ],
      ),
    );
  }

  Widget _buildControls(
      BuildContext context, ScanController controller, ScanState state) {
    final isScanning = state is ScanningState;
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: isScanning
                ? null
                : () => controller.startScan(_defaultRootPath),
            icon: const Icon(Icons.search),
            label: const Text('Start Scan'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: isScanning ? () => controller.cancelScan() : null,
            icon: const Icon(Icons.cancel),
            label: const Text('Cancel'),
          ),
        ),
      ],
    );
  }

  Widget _buildContent(ScanState state) {
    return switch (state) {
      IdleState() => const Center(
          child: Text(
            'Tap "Start Scan" to analyse storage.',
            textAlign: TextAlign.center,
          ),
        ),
      ScanningState(:final progress) => Column(
          children: [
            LinearProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              '${progress.scannedFiles} files  •  ${progress.scannedDirs} dirs  '
              '•  ${_formatBytes(progress.totalBytesFound)}',
            ),
            const SizedBox(height: 8),
            Text(
              progress.currentPath,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      CompletedState(:final topDirs) when topDirs.isEmpty => const Center(
          child: Text('Scan complete — no data found.'),
        ),
      CompletedState(:final topDirs) => ListView.builder(
          itemCount: topDirs.length,
          itemBuilder: (context, i) {
            final dir = topDirs[i];
            return ListTile(
              leading: const Icon(Icons.folder),
              title: Text(dir.name, overflow: TextOverflow.ellipsis),
              subtitle: Text(dir.path, overflow: TextOverflow.ellipsis),
              trailing: Text(_formatBytes(dir.totalSize)),
            );
          },
        ),
      FailedState(:final message) => Center(
          child: Text(
            'Scan failed: $message',
            style: const TextStyle(color: Colors.red),
            textAlign: TextAlign.center,
          ),
        ),
      CancelledState() => const Center(child: Text('Scan cancelled.')),
    };
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}
