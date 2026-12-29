# API reference - file.ifahr

Byte-level access to files and folders. Every call goes through the one `fs` host capability, number 10,
so a program reaches only the paths its `access` block, or the host, grants. Paths and data are bytes, a
handle is a small number from `open`, and an operation that can fail gives a `result` carrying a `FileError`.

Capabilities: `fs` (10).

## Enums

### FileError
Why a file operation failed. Under `fileerror obstruct`, the default, a path that is absent, outside
`access`, or refused by the system is `notFound` alike. `other` carries a code the library does not name.

```fahr
enum FileError {
    notFound, denied, permission, alreadyExists, isDir, notDir, closed, eof, tooMany, tooLarge, badText, other(panic i64 code);
}
```

## Functions

### open
Opens `path` and gives its handle. `mode` adds up the bits 1 read, 2 write, 4 append, 8 create,
16 truncate and 32 new (fail if it is there).

```fahr
ngc result<i64 in 0..256, FileError> open(read modulo u8[] path, i64 in 0..64 mode)
```

### readH
Reads into `buf` from the open handle `h` and gives how many bytes came, at most the length of `buf`.

```fahr
ngc result<panic u64, FileError> readH(i64 in 0..256 h, edit modulo u8[] buf)
```

### writeH
Writes `b` to the open handle `h` and gives how many bytes were written.

```fahr
ngc result<panic u64, FileError> writeH(i64 in 0..256 h, read modulo u8[] b)
```

### closeH
Closes the handle `h`.

```fahr
ngc result<panic u64, FileError> closeH(i64 in 0..256 h)
```

### mkdir
Makes the folder `path`.

```fahr
ngc result<panic u64, FileError> mkdir(read modulo u8[] path)
```

### present
Whether `path` is there and granted. It follows `fileerror obstruct` whatever the project's mode is.

```fahr
ngc bool present(read modulo u8[] path)
```

### remove
Removes `path`.

```fahr
ngc result<panic u64, FileError> remove(read modulo u8[] path)
```

### writeFileBytes
Writes `data` as the whole of the file `path`, making it or cutting it to nothing first, and gives
how many bytes were written.

```fahr
ngc result<panic u64, FileError> writeFileBytes(read modulo u8[] path, read modulo u8[] data)
```

### appendFile
Adds `data` at the end of the file `path`, making it if it is not there, and gives how many bytes were written.

```fahr
ngc result<panic u64, FileError> appendFile(read modulo u8[] path, read modulo u8[] data)
```

