package main_test

import (
	"path/filepath"
	"testing"
)

func TestDeleteRemovesTheComment(t *testing.T) {
	p, _ := reviewProject(t)
	wt := p.worktrees[1]
	id := addOK(t, wt, "--path", "src/a.lua", "--lines", "2", "--body", "b")
	out, stderr, code := run(t, wt, "delete", id)
	if code != 0 || stderr != "" || out != "deleted "+id+"\n" {
		t.Fatalf("exit %d, stdout %q, stderr %q", code, out, stderr)
	}
	if got := listJSON(t, wt); len(got) != 0 {
		t.Errorf("got %v", got)
	}
}

func TestDeleteErrors(t *testing.T) {
	p, _ := reviewProject(t)
	wt := p.worktrees[1]
	id := addOK(t, wt, "--path", "src/a.lua", "--lines", "1", "--body", "b")
	cases := []struct {
		name string
		args []string
		msg  string
		code int
	}{
		{"no id", nil, "pass exactly one comment id", 2},
		{"two ids", []string{id, id}, "pass exactly one comment id", 2},
		{"unknown id", []string{"01JC8Z7K3M9QX2V5T1R4N6P8WY"},
			"no comment with this id", 1},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			args := append([]string{"delete"}, c.args...)
			fails(t, wt, c.msg, c.code, args...)
		})
	}
	if got := listJSON(t, wt); len(got) != 1 || got[0]["body"] != "b" {
		t.Errorf("comment changed: %v", got)
	}
}

func TestBufferDeleteConfirmed(t *testing.T) {
	p, _ := reviewProject(t)
	linked := p.worktrees[1]
	addOK(t, linked, "--path", "src/a.lua", "--lines", "2",
		"--body", "Handle nil")
	headless(t, linked, "delete.lua",
		"REVISA_FILE="+filepath.Join(linked, "src/a.lua"),
		"REVISA_WORKTREE="+linked)
	if got := listJSON(t, linked); len(got) != 0 {
		t.Errorf("got %v", got)
	}
}

func TestBufferDeletePicksTheOutdatedComment(t *testing.T) {
	p, _ := reviewProject(t)
	linked := p.worktrees[1]
	addOK(t, linked, "--path", "src/a.lua", "--lines", "5",
		"--body", "This text is gone")
	addOK(t, linked, "--path", "src/a.lua", "--lines", "2", "--body", "Kept")
	writeFile(t, linked, "src/a.lua", "local a = 1\nlocal x = y\nif x then\n"+
		"  run(x)\n")
	headless(t, linked, "delete-picker.lua",
		"REVISA_FILE="+filepath.Join(linked, "src/a.lua"),
		"REVISA_WORKTREE="+linked)
	got := listJSON(t, linked)
	if len(got) != 1 || got[0]["body"] != "Kept" {
		t.Errorf("got %v", got)
	}
}

func TestBufferEditEmptySaveDeletes(t *testing.T) {
	p, _ := reviewProject(t)
	linked := p.worktrees[1]
	addOK(t, linked, "--path", "src/a.lua", "--lines", "2",
		"--body", "Original")
	headless(t, linked, "edit-empty-delete.lua",
		"REVISA_FILE="+filepath.Join(linked, "src/a.lua"),
		"REVISA_WORKTREE="+linked)
	if got := listJSON(t, linked); len(got) != 0 {
		t.Errorf("got %v", got)
	}
}

func TestBufferPickerCancelChangesNothing(t *testing.T) {
	p, _ := reviewProject(t)
	linked := p.worktrees[1]
	addOK(t, linked, "--path", "src/a.lua", "--lines", "2",
		"--body", "Handle nil")
	addOK(t, linked, "--path", "src/a.lua", "--lines", "2",
		"--body", "And the error")
	headless(t, linked, "picker-cancel.lua",
		"REVISA_FILE="+filepath.Join(linked, "src/a.lua"),
		"REVISA_WORKTREE="+linked)
	if got := listJSON(t, linked); len(got) != 2 {
		t.Errorf("got %v", got)
	}
}
