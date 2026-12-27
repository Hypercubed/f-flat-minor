# F♭m interpreter in Blood

A basic F♭m (f-flat-minor) source interpreter written in [Blood](https://blood-lang.org).
It is a port of the Python reference interpreter in [`python/execute.py`](../python/execute.py).

## Use

Run F♭m source (`.ff`) from standard input:

```sh
cd blood
blood run < ../ff/example.ff
```

Or build a native binary first:

```sh
blood build
./fbm < ../ff/example.ff
```

Example:

```sh
printf '3 2 + .' | blood run      # prints: [ 5 ]
```

## What it supports

It follows `python/execute.py`:

- Arbitrary-precision integers (`std.bigint.BigInt`): decimal, `0x` hex, `0o` octal,
  `0b` binary, `_` separators, and a leading `-`.
- Words: `name: ... ;` definitions, `[ ... ]` quotations, `[name]` word references,
  and `name:` keys.
- Strings: `'abc'` pushes code points; escapes `\0 \b \t \n \v \f \r \s \' \" \\`
  and `\uXXXX` / `\UXXXXXXXX`.
- Comments: `/* ... */` block comments (no line comments).
- All system words, in the same id order as the Python interpreter:
  `nop eval putc putn drop q< q> clock clr rand dup depth swap % ( ) * + cons - . / : << >> < = > ? ^ | & ~`.
- `.` dumps the stack in `[ a b c ]` form, `putn` prints a number, `putc` prints a code point.
- Errors (undefined word, division by zero, duplicate definition) print a message and set exit code 1.

## Limits of this basic version

- `clock` uses the wall clock in whole seconds. `rand` uses a small internal
  pseudo-random generator, so it does not match Python's `random.randint` output.
- Escape `\u`/`\U` pushes the Unicode code point directly (Python pushes UTF-16
  surrogates for code points above `U+FFFF`).
- `e`-notation numbers such as `1e3` are not parsed.
- Very large shifts or exponents are bounded by `std.bigint` limits and can trap.

## Test

```sh
blood test
blood check
blood lint
```
