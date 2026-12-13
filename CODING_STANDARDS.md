# Coding standards

Mechanical rules (formatting, `go vet`, 80-column limit, `errors.AsType`)
are enforced by `just check`. Reviewers skip what `just check` catches.

## All languages

- Keep every line of code at 80 columns or fewer, counting a tab as 4
  columns. Markdown is exempt.
  Wrap long calls, signatures and literals; split a long expression into
  named parts when that reads better than a wrap.

## Go

- Match errors by type with `errors.AsType[T](err)`, not
  `errors.As(err, &target)` or a type assertion on the error:

  ```go
  if exit, ok := errors.AsType[*exec.ExitError](err); ok {
  	// use exit
  }
  ```

- Exit 2 only for flag or argument shape errors. Exit 1 for any failure that
  depends on repository, file or store state.
- Check git-only flags ("needs a git repository") before flag-shape checks.
- Put comment rules in `internal/project` methods. `cmd/revisa` only checks
  flag shape, formats output and maps errors to exit codes.

## Lua

- Lua locals and functions use camelCase.
- Measure display width with `vim.fn.strdisplaywidth`, never `#` or
  `string.len`.
- Document the public `require('revisa')` API. Comment an internal export only
  for a contract its signature cannot state. Keep comments that point to a
  recorded decision.

## Tests

- A test whose child process inherits `os.Environ()` sets or blanks every
  variable the code reads (`REX_BLOCK`, `REX_SESSION`, ...).
- Headless tests of virtual lines assert the rendered screen (`H.screen()`),
  not only the extmark.
