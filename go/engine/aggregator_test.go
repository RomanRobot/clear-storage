package engine

import (
	"testing"
)

// buildTestEntries returns a small flat entry list representing:
//
//	/root/          (dir)
//	  a/            (dir, 100 bytes of files inside)
//	    file1.txt   (50 bytes)
//	    file2.txt   (50 bytes)
//	  b/            (dir, 300 bytes of files inside)
//	    file3.txt   (300 bytes)
//	  top.txt       (10 bytes)
func buildTestEntries() ([]Entry, string) {
	root := "/root"
	entries := []Entry{
		{Path: "/root", Name: "root", IsDir: true, ParentPath: ""},
		{Path: "/root/a", Name: "a", IsDir: true, ParentPath: "/root"},
		{Path: "/root/b", Name: "b", IsDir: true, ParentPath: "/root"},
		{Path: "/root/a/file1.txt", Name: "file1.txt", IsDir: false, SizeBytes: 50, ParentPath: "/root/a"},
		{Path: "/root/a/file2.txt", Name: "file2.txt", IsDir: false, SizeBytes: 50, ParentPath: "/root/a"},
		{Path: "/root/b/file3.txt", Name: "file3.txt", IsDir: false, SizeBytes: 300, ParentPath: "/root/b"},
		{Path: "/root/top.txt", Name: "top.txt", IsDir: false, SizeBytes: 10, ParentPath: "/root"},
	}
	return entries, root
}

func TestAggregate_TotalSize(t *testing.T) {
	entries, root := buildTestEntries()
	tree := Aggregate(entries, root)

	if tree == nil {
		t.Fatal("expected non-nil tree")
	}

	// Root total should be 50+50+300+10 = 410
	const wantTotal int64 = 410
	if tree.TotalSize != wantTotal {
		t.Errorf("root TotalSize = %d, want %d", tree.TotalSize, wantTotal)
	}
}

func TestAggregate_ChildSizes(t *testing.T) {
	entries, root := buildTestEntries()
	tree := Aggregate(entries, root)

	childSizes := make(map[string]int64)
	for _, c := range tree.Children {
		childSizes[c.Name] = c.TotalSize
	}

	if got := childSizes["a"]; got != 100 {
		t.Errorf("dir a TotalSize = %d, want 100", got)
	}
	if got := childSizes["b"]; got != 300 {
		t.Errorf("dir b TotalSize = %d, want 300", got)
	}
}

func TestTopNDirs_Order(t *testing.T) {
	entries, root := buildTestEntries()
	tree := Aggregate(entries, root)
	top := TopNDirs(tree, 2)

	if len(top) != 2 {
		t.Fatalf("expected 2 top dirs, got %d", len(top))
	}
	// Largest is root (410), second is b (300).
	if top[0].Path != "/root" {
		t.Errorf("top[0] = %s, want /root", top[0].Path)
	}
	if top[1].Path != "/root/b" {
		t.Errorf("top[1] = %s, want /root/b", top[1].Path)
	}
}

func TestTopNDirs_LimitExceedsTotal(t *testing.T) {
	entries, root := buildTestEntries()
	tree := Aggregate(entries, root)
	top := TopNDirs(tree, 100)

	// There are 3 directory nodes: root, a, b
	if len(top) != 3 {
		t.Errorf("expected 3 dirs, got %d", len(top))
	}
}

func TestBuildSummary(t *testing.T) {
	entries, root := buildTestEntries()
	summary := BuildSummary(entries, root, 2)

	if len(summary.TopDirs) != 2 {
		t.Fatalf("expected 2 top dirs in summary, got %d", len(summary.TopDirs))
	}
}

func TestAggregate_EmptyEntries(t *testing.T) {
	tree := Aggregate(nil, "/empty")
	if tree == nil {
		t.Fatal("expected non-nil tree even for empty entries")
	}
	if tree.TotalSize != 0 {
		t.Errorf("expected 0 total size for empty entries, got %d", tree.TotalSize)
	}
}

func TestPathBase(t *testing.T) {
	cases := []struct{ in, want string }{
		{"/foo/bar", "bar"},
		{"/foo/bar/", "bar"},
		{"/foo", "foo"},
		{"foo", "foo"},
		{"", "."},
	}
	for _, c := range cases {
		got := pathBase(c.in)
		if got != c.want {
			t.Errorf("pathBase(%q) = %q, want %q", c.in, got, c.want)
		}
	}
}
