// Package engine provides core storage analysis logic for the clear-storage app.
// It is designed to be callable from the platform boundary (Flutter/Dart) via
// direct Go FFI or gomobile bindings in a future iteration.
//
// TODO: Wire Go aggregation into Dart via gomobile or dart:ffi binding.
//       Currently the Dart TreeAggregator mirrors this logic and can be swapped
//       once the binding layer is set up.
package engine

// Entry represents a single file or directory discovered during a scan.
type Entry struct {
	Path     string
	Name     string
	SizeBytes int64
	IsDir    bool
	ParentPath string
}

// DirectoryNode represents an aggregated directory with total size rolled up
// from all descendant files.
type DirectoryNode struct {
	Path      string
	Name      string
	TotalSize int64
	Children  []*DirectoryNode
}

// Summary holds the top-N largest directories produced after aggregation.
type Summary struct {
	TopDirs []*DirectoryNode
}
