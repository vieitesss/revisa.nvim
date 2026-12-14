package main_test

import (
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
