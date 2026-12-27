/* fahr_rt: what every module bound by frc bind shares. docs/design/bindings.md says how it works.

   A bound module is a Fahr program that frc built with one more entry, bind. A call sets the instance's pc to it, gives it fuel, and runs
   it; the instance asks for the export and its arguments, and gives back the result, through one capability, FAHR_BIND_CAP, by hostio.
   The host never writes into the instance's memory to make a call.

   Rules:

   1. One VM per process. This runtime owns it: call fahr_init first if the default heap is not right, and nothing else in the process may
      call nf_init or nf_clear. fahr_clear frees every instance, and every module opened before it is then FAHR_STALE.
   2. The calls are safe from any thread, one at a time: a lock is held around each.
   3. A host handler must not call into a module. One that does gets FAHR_BUSY.

   This code is not proved. It moves bytes between the host and the instance, and checks every length it is given. */
#ifndef FAHR_RT_H
#define FAHR_RT_H

#include <stddef.h>
#include <stdint.h>

#define FAHR_RT_VERSION 1

/* The capability the bind entry uses, and the codes it halts with. frc/README.md lists them. */
#define FAHR_BIND_CAP 32
#define FAHR_HALT_READY 0
#define FAHR_HALT_ANSWERED 1
#define FAHR_HALT_NO_EXPORT 3

/* An export whose arguments take as many bytes as the call gives, a str or a T[] among them; the bind entry checks them */
#define FAHR_IN_ANY UINT64_MAX

typedef enum fahr_status {
    FAHR_OK = 0,
    FAHR_UNDEFINED = 1,      /* the function gave back Undefined */
    FAHR_THREW = 2,          /* the function threw */
    FAHR_REFUSED = 3,        /* an argument failed its type's range or the function's requires: error.param says which */
    FAHR_OUT_OF_FUEL = 4,    /* resume with more fuel */
    FAHR_NO_CAPABILITY = 5,  /* it called a capability that was not granted: error.cap */
    FAHR_TRAP = 6,           /* the machine trapped: error.trap and error.pc */
    FAHR_ENDED = 7,          /* the program ended, as an assertive number that does not fit does: error.code */
    FAHR_TOO_LARGE = 8,      /* the arguments or the result do not fit */
    FAHR_BUSY = 9,           /* called from a host handler */
    FAHR_STALE = 10,         /* the module was opened before fahr_clear */
    FAHR_CLOSED = 11,        /* the module was closed */
    FAHR_NO_ROOM = 12,       /* the VM's memory has no room for the instance, or the host has none for the runtime */
    FAHR_BAD_MODULE = 13,    /* the module did not answer as a bound module does */
    FAHR_NOTHING_TO_RESUME = 14,
    FAHR_BAD_INPUT = 15      /* the bytes layer: the encoded arguments are not what the export takes */
} fahr_status;

typedef struct fahr_error {
    fahr_status status;
    uint32_t param;   /* FAHR_REFUSED: the argument, from 0 */
    uint32_t cap;     /* FAHR_NO_CAPABILITY */
    uint32_t trap;    /* FAHR_TRAP: nanoFahr's NF_TRAP_ value */
    uint64_t pc;      /* FAHR_TRAP, FAHR_NO_CAPABILITY: where */
    uint64_t code;    /* FAHR_ENDED: the program's exit code */
} fahr_error;

/* A host handler for a capability, in its byte form: the input bytes, room for out_limit bytes of output, which it writes to out and
   counts in *out_len. It answers one word. */
typedef uint64_t (*fahr_host_io_fn)(void *ctx, uint32_t cap, uint64_t arg, const uint8_t *in, uint64_t in_len, uint8_t *out,
                                    uint64_t out_limit, uint64_t *out_len);

#define FAHR_MAX_GRANTS 32

typedef struct fahr_grant_entry {
    uint32_t cap;
    fahr_host_io_fn fn;
    void *ctx;
} fahr_grant_entry;

/* What a module is opened with. Nothing is granted unless it is named here. */
typedef struct fahr_options {
    uint64_t fuel;   /* for each call */
    uint32_t grants;
    fahr_grant_entry grant[FAHR_MAX_GRANTS];
} fahr_options;

fahr_options fahr_defaults(void);

/* Grants capability cap, answered by fn. Returns 0, or 1 when the options are full, cap is FAHR_BIND_CAP, or fn is NULL. */
int fahr_grant(fahr_options *opts, uint32_t cap, fahr_host_io_fn fn, void *ctx);

/* Sets up the VM's memory, heap_bytes for every instance. Optional: the first open sets up 64 MiB. FAHR_OK, or FAHR_NO_ROOM. */
fahr_status fahr_init(uint64_t heap_bytes);

/* Frees every instance. Every module opened before it is then FAHR_STALE. */
void fahr_clear(void);

/* A str the glue gives back: len bytes of UTF-8 in data, and a 0 after them, in memory the glue allocated. */
typedef struct fahr_str {
    char *data;
    size_t len;
} fahr_str;

/* Frees what the glue allocated, such as a fahr_str's data. NULL is all right. */
void fahr_free(void *p);

/* What frc bind writes for a module. */
typedef struct fahr_image {
    const uint8_t *code;
    uint64_t code_len;   /* instructions */
    const uint8_t *data;
    uint64_t data_len;
    uint64_t mem_size;
    uint64_t io_cap;
    const uint32_t *caps;  /* the capabilities the module asks for, the bind capability among them */
    uint64_t caps_len;
    uint64_t modules;
    uint64_t bind_pc;
    uint64_t exports;
    const uint64_t *in_bytes;  /* for each export, how many bytes its encoded arguments take, or FAHR_IN_ANY */
} fahr_image;

typedef struct fahr_module fahr_module;

/* The generated open and functions use these; a language binding over the bytes layer uses them too. */
fahr_status fahr_open(const fahr_image *img, const fahr_options *opts, fahr_module **out);
void fahr_close(fahr_module *m);
fahr_status fahr_reset(fahr_module *m);
const fahr_error *fahr_last_error(const fahr_module *m);
const char *fahr_status_name(fahr_status s);

/* The bytes layer: export number, the encoded arguments, room for the encoded result. On FAHR_OK, *out_len bytes of out are the result. */
fahr_status fahr_call(fahr_module *m, uint32_t export_no, const uint8_t *in, size_t in_len, uint8_t *out, size_t out_limit,
                      size_t *out_len);

/* Whether this thread is inside a host handler, where every call is FAHR_BUSY. */
int fahr_busy(void);

/* The fuel each call after this one gets. */
void fahr_set_fuel(fahr_module *m, uint64_t fuel);

/* After FAHR_OUT_OF_FUEL: run on with fuel more, and finish the call into the same out, out_limit and out_len it was given. */
fahr_status fahr_resume(fahr_module *m, uint64_t fuel);

/* The encoding: 8 bytes a word, little-endian. */
void fahr_put64(uint8_t *at, uint64_t v);
uint64_t fahr_get64(const uint8_t *at);

#endif
