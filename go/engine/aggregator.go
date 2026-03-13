package engine

import "sort"

// Aggregate builds a directory tree from the given flat list of entries and
// rolls up sizes from leaf files to parent directories.
// Returns the root DirectoryNode for the given rootPath.
func Aggregate(entries []Entry, rootPath string) *DirectoryNode {
	// Build a map from path -> node for all directory entries.
	nodes := make(map[string]*DirectoryNode)

	// Ensure root exists.
	nodes[rootPath] = &DirectoryNode{
		Path: rootPath,
		Name: pathBase(rootPath),
	}

	// First pass: create nodes for all directories.
	for _, e := range entries {
		if e.IsDir {
			if _, ok := nodes[e.Path]; !ok {
				nodes[e.Path] = &DirectoryNode{
					Path: e.Path,
					Name: e.Name,
				}
			}
		}
	}

	// Second pass: accumulate file sizes into immediate parent dirs,
	// and link directory nodes into the tree.
	for _, e := range entries {
		parent := e.ParentPath
		if parent == "" {
			parent = rootPath
		}
		parentNode, ok := nodes[parent]
		if !ok {
			parentNode = &DirectoryNode{
				Path: parent,
				Name: pathBase(parent),
			}
			nodes[parent] = parentNode
		}

		if e.IsDir {
			// Skip self-referential root (root's parent defaults to itself).
			if e.Path == parent {
				continue
			}
			childNode := nodes[e.Path]
			// Avoid duplicate children.
			found := false
			for _, c := range parentNode.Children {
				if c.Path == e.Path {
					found = true
					break
				}
			}
			if !found {
				parentNode.Children = append(parentNode.Children, childNode)
			}
		} else {
			// Add file size directly to parent.
			parentNode.TotalSize += e.SizeBytes
		}
	}

	// Third pass: roll up child directory sizes to parents bottom-up.
	rollUp(nodes[rootPath])

	return nodes[rootPath]
}

// rollUp recursively adds child directory sizes to parent.
func rollUp(node *DirectoryNode) int64 {
	if node == nil {
		return 0
	}
	for _, child := range node.Children {
		node.TotalSize += rollUp(child)
	}
	return node.TotalSize
}

// TopNDirs returns the top n directories by total size from the tree,
// performing a breadth-first traversal.
func TopNDirs(root *DirectoryNode, n int) []*DirectoryNode {
	if root == nil || n <= 0 {
		return nil
	}

	var all []*DirectoryNode
	collectAll(root, &all)

	sort.Slice(all, func(i, j int) bool {
		return all[i].TotalSize > all[j].TotalSize
	})

	if n > len(all) {
		n = len(all)
	}
	return all[:n]
}

// collectAll appends node and all descendants to the slice.
func collectAll(node *DirectoryNode, out *[]*DirectoryNode) {
	if node == nil {
		return
	}
	*out = append(*out, node)
	for _, child := range node.Children {
		collectAll(child, out)
	}
}

// pathBase returns the last path component (equivalent to filepath.Base)
// without importing os/filepath to keep the package minimal.
func pathBase(p string) string {
	if p == "" {
		return "."
	}
	// Strip trailing slashes.
	for len(p) > 1 && p[len(p)-1] == '/' {
		p = p[:len(p)-1]
	}
	i := len(p) - 1
	for i >= 0 && p[i] != '/' {
		i--
	}
	if i < 0 {
		return p
	}
	return p[i+1:]
}

// BuildSummary aggregates entries and returns a Summary with the top-N dirs.
// This is the primary exported API for use from the platform boundary.
func BuildSummary(entries []Entry, rootPath string, topN int) Summary {
	root := Aggregate(entries, rootPath)
	return Summary{TopDirs: TopNDirs(root, topN)}
}
