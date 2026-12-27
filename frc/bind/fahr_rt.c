/* fahr_rt: see fahr_rt.h. Over nanoFahr's nf_vm.h. */
#include "fahr_rt.h"
#include "nf_vm.h"

#include <pthread.h>
#include <stdlib.h>
#include <string.h>

/* What the bind entry asks with, and how it answers: the first word of its input says which. */
#define FAHR_ASK_PULL 0
#define FAHR_ASK_PUSH 1
#define FAHR_ANSWER_OK 0
#define FAHR_ANSWER_UNDEFINED 1
#define FAHR_ANSWER_REFUSED 2
#define FAHR_ANSWER_TOO_LARGE 3
#define FAHR_ANSWER_BAD_INPUT 4
#define FAHR_IN_ROOM 4088   /* the bind entry's buffer, as frc bind writes it, less the word that says how much is in it */

struct fahr_module {
    nf_instance *inst;
    uint64_t epoch;
    int closed;
    fahr_image img;
    fahr_options opts;
    fahr_error err;
    /* The call in progress, or the one that ran out of fuel */
    int pending;
    uint32_t export_no;
    const uint8_t *in;
    size_t in_len;
    uint8_t *out;
    size_t out_limit;
    size_t *out_len;
    int answered;
    uint64_t answer_status;
    uint64_t answer_word;
    int too_large;
    /* After init, for reset */
    uint8_t *mem0;
    uint64_t regs0[NF_NUM_REGS];
    nf_state state0;
};

static pthread_mutex_t fahr_lock = PTHREAD_MUTEX_INITIALIZER;
static int fahr_ready;
static uint64_t fahr_epoch = 1;
static _Thread_local int fahr_in_host;

void fahr_put64(uint8_t *at, uint64_t v)
{
    for (int i = 0; i < 8; i++) {
        at[i] = (uint8_t)(v >> (8 * i));
    }
}

uint64_t fahr_get64(const uint8_t *at)
{
    uint64_t v = 0;
    for (int i = 7; i >= 0; i--) {
        v = (v << 8) | at[i];
    }
    return v;
}

fahr_options fahr_defaults(void)
{
    fahr_options o;
    memset(&o, 0, sizeof o);
    o.fuel = (uint64_t)1 << 40;
    return o;
}

int fahr_grant(fahr_options *opts, uint32_t cap, fahr_host_io_fn fn, void *ctx)
{
    if (opts == NULL || fn == NULL || cap == FAHR_BIND_CAP || opts->grants >= FAHR_MAX_GRANTS) {
        return 1;
    }
    for (uint32_t i = 0; i < opts->grants; i++) {
        if (opts->grant[i].cap == cap) {
            opts->grant[i].fn = fn;
            opts->grant[i].ctx = ctx;
            return 0;
        }
    }
    opts->grant[opts->grants].cap = cap;
    opts->grant[opts->grants].fn = fn;
    opts->grant[opts->grants].ctx = ctx;
    opts->grants++;
    return 0;
}

const char *fahr_status_name(fahr_status s)
{
    switch (s) {
    case FAHR_OK: return "ok";
    case FAHR_UNDEFINED: return "the result is Undefined";
    case FAHR_THREW: return "the function threw";
    case FAHR_REFUSED: return "an argument was refused";
    case FAHR_OUT_OF_FUEL: return "out of fuel";
    case FAHR_NO_CAPABILITY: return "a capability that was not granted";
    case FAHR_TRAP: return "the machine trapped";
    case FAHR_ENDED: return "the program ended";
    case FAHR_TOO_LARGE: return "too large";
    case FAHR_BUSY: return "busy";
    case FAHR_STALE: return "opened before fahr_clear";
    case FAHR_CLOSED: return "closed";
    case FAHR_NO_ROOM: return "no room";
    case FAHR_BAD_MODULE: return "not a bound module";
    case FAHR_NOTHING_TO_RESUME: return "nothing to resume";
    case FAHR_BAD_INPUT: return "the encoded arguments are not what the export takes";
    }
    return "unknown";
}

/* With the lock held. */
static fahr_status ensure_init(uint64_t heap_bytes)
{
    if (fahr_ready) {
        return FAHR_OK;
    }
    if (nf_init(heap_bytes) == 2) {
        return FAHR_NO_ROOM;
    }
    fahr_ready = 1;
    return FAHR_OK;
}

fahr_status fahr_init(uint64_t heap_bytes)
{
    fahr_status s;
    if (fahr_in_host) {
        return FAHR_BUSY;
    }
    pthread_mutex_lock(&fahr_lock);
    s = ensure_init(heap_bytes);
    pthread_mutex_unlock(&fahr_lock);
    return s;
}

void fahr_free(void *p)
{
    free(p);
}

void fahr_clear(void)
{
    if (fahr_in_host) {
        return;
    }
    pthread_mutex_lock(&fahr_lock);
    if (fahr_ready) {
        nf_clear();
    }
    fahr_epoch++;
    pthread_mutex_unlock(&fahr_lock);
}

/* The instance's host: the bind capability here, every other one to the handler it was granted to. The VM traps a capability that was
   not granted before it gets here. */
static uint64_t host_io(void *ctx, uint32_t cap, uint64_t arg, const uint8_t *in, uint64_t in_len, uint8_t *out, uint64_t out_limit,
                        uint64_t *out_len)
{
    fahr_module *m = ctx;
    *out_len = 0;
    if (cap == FAHR_BIND_CAP) {
        uint64_t ask;
        if (in_len < 8) {
            return 0;
        }
        ask = fahr_get64(in);
        if (ask == FAHR_ASK_PULL) {
            if (!m->pending) {
                return 0;   /* init: no export, so the entry halts ready */
            }
            /* How many bytes the arguments take, then the arguments */
            if (m->in_len + 8 > out_limit) {
                m->too_large = 1;
                return 0;
            }
            fahr_put64(out, m->in_len);
            if (m->in_len > 0) {
                memcpy(out + 8, m->in, m->in_len);
            }
            *out_len = m->in_len + 8;
            return m->export_no;
        }
        if (ask == FAHR_ASK_PUSH && in_len >= 16) {
            m->answered = 1;
            m->answer_status = fahr_get64(in + 8);
            m->answer_word = 0;
            if (m->answer_status == FAHR_ANSWER_REFUSED && in_len >= 24) {
                m->answer_word = fahr_get64(in + 16);
            }
            if (m->answer_status == FAHR_ANSWER_OK) {
                uint64_t n = in_len - 16;
                if (n > m->out_limit) {
                    m->too_large = 1;
                } else {
                    if (n > 0) {
                        memcpy(m->out, in + 16, n);
                    }
                    *m->out_len = n;
                }
            }
        }
        return 0;
    }
    for (uint32_t i = 0; i < m->opts.grants; i++) {
        if (m->opts.grant[i].cap == cap) {
            uint64_t r;
            fahr_in_host = 1;
            r = m->opts.grant[i].fn(m->opts.grant[i].ctx, cap, arg, in, in_len, out, out_limit, out_len);
            fahr_in_host = 0;
            return r;
        }
    }
    return 0;
}

static uint64_t host_word(void *ctx, uint32_t cap, uint64_t a0, uint64_t a1)
{
    uint64_t out_len;
    uint8_t none[1];
    (void)a1;
    return host_io(ctx, cap, a0, none, 0, none, 0, &out_len);
}

static fahr_status fail(fahr_module *m, fahr_status s)
{
    m->err.status = s;
    return s;
}

/* Runs the instance from where its state says, and says how it ended. With the lock held. */
static fahr_status run(fahr_module *m)
{
    nf_state *k = nf_state_of(m->inst);
    if (nf_run(m->inst) != NF_API_OK) {
        return fail(m, FAHR_BUSY);
    }
    memset(&m->err, 0, sizeof m->err);
    if (k->status == NF_OUT_OF_FUEL) {
        return fail(m, FAHR_OUT_OF_FUEL);
    }
    m->pending = 0;
    if (m->too_large) {
        return fail(m, FAHR_TOO_LARGE);
    }
    if (k->status == NF_HALTED) {
        if (k->halt_code == FAHR_HALT_ANSWERED && m->answered) {
            if (m->answer_status == FAHR_ANSWER_OK) {
                return fail(m, FAHR_OK);
            }
            if (m->answer_status == FAHR_ANSWER_UNDEFINED) {
                return fail(m, FAHR_UNDEFINED);
            }
            if (m->answer_status == FAHR_ANSWER_REFUSED) {
                m->err.param = (uint32_t)m->answer_word;
                return fail(m, FAHR_REFUSED);
            }
            if (m->answer_status == FAHR_ANSWER_TOO_LARGE) {
                return fail(m, FAHR_TOO_LARGE);
            }
            if (m->answer_status == FAHR_ANSWER_BAD_INPUT) {
                return fail(m, FAHR_BAD_INPUT);
            }
            return fail(m, FAHR_BAD_MODULE);
        }
        if (k->halt_code == FAHR_HALT_ANSWERED || k->halt_code == FAHR_HALT_NO_EXPORT) {
            return fail(m, FAHR_BAD_MODULE);
        }
        m->err.code = k->halt_code;
        return fail(m, FAHR_ENDED);
    }
    m->err.pc = k->pc;
    if (k->status == NF_TRAP_BAD_CAP) {
        if (k->pc < m->img.code_len) {
            m->err.cap = (uint32_t)(fahr_get64(nf_code(m->inst) + k->pc * NF_INSTR_BYTES) >> 32);
        }
        return fail(m, FAHR_NO_CAPABILITY);
    }
    if (k->status == NF_TRAP_IO_TOO_LARGE) {
        return fail(m, FAHR_TOO_LARGE);
    }
    m->err.trap = (uint32_t)k->status;
    return fail(m, FAHR_TRAP);
}

static void start_at(fahr_module *m, uint64_t pc, uint64_t fuel)
{
    nf_state *k = nf_state_of(m->inst);
    k->pc = pc;
    k->fuel = fuel;
    k->status = NF_RUNNING;
    k->halt_code = 0;
    /* What the bind entry says is kept over a run that is out of fuel and resumed, and cleared only here */
    m->answered = 0;
    m->too_large = 0;
}

/* With the lock held: FAHR_OK when m can take a call. */
static fahr_status usable(fahr_module *m)
{
    if (m->closed) {
        return fail(m, FAHR_CLOSED);
    }
    if (m->epoch != fahr_epoch) {
        return fail(m, FAHR_STALE);
    }
    return FAHR_OK;
}

fahr_status fahr_open(const fahr_image *img, const fahr_options *opts, fahr_module **out)
{
    fahr_module *m;
    uint32_t caps[FAHR_MAX_GRANTS + 1];
    uint64_t ncaps = 0;
    fahr_status s;
    nf_state *k;

    *out = NULL;
    if (fahr_in_host) {
        return FAHR_BUSY;
    }
    m = calloc(1, sizeof *m);
    if (m == NULL) {
        return FAHR_NO_ROOM;
    }
    m->img = *img;
    m->opts = opts != NULL ? *opts : fahr_defaults();
    /* The table the instance is made with: what the module asks for and the host granted, and the bind capability. Strictly
       increasing, as the module's own list is. */
    for (uint64_t i = 0; i < img->caps_len; i++) {
        int granted = img->caps[i] == FAHR_BIND_CAP;
        for (uint32_t j = 0; j < m->opts.grants; j++) {
            if (m->opts.grant[j].cap == img->caps[i]) {
                granted = 1;
            }
        }
        if (granted && ncaps < FAHR_MAX_GRANTS + 1) {
            caps[ncaps++] = img->caps[i];
        }
    }
    m->mem0 = malloc(img->mem_size > 0 ? img->mem_size : 1);
    if (m->mem0 == NULL) {
        free(m);
        return FAHR_NO_ROOM;
    }
    pthread_mutex_lock(&fahr_lock);
    s = ensure_init((uint64_t)64 << 20);
    if (s == FAHR_OK) {
        m->inst = nf_new(img->code_len, img->mem_size, caps, ncaps, img->io_cap, img->modules);
        if (m->inst == NULL) {
            s = FAHR_NO_ROOM;
        }
    }
    if (s != FAHR_OK) {
        pthread_mutex_unlock(&fahr_lock);
        free(m->mem0);
        free(m);
        return s;
    }
    m->epoch = fahr_epoch;
    memcpy(nf_code(m->inst), img->code, img->code_len * NF_INSTR_BYTES);
    if (img->data_len > 0) {
        memcpy(nf_mem(m->inst), img->data, img->data_len);
    }
    nf_set_host(m->inst, host_word, host_io, m);
    /* Init: the program's start, which sets up its globals and asks for an export; there is none, so it halts ready. */
    start_at(m, 0, m->opts.fuel);
    s = run(m);
    k = nf_state_of(m->inst);
    if (s == FAHR_ENDED && k->halt_code == FAHR_HALT_READY) {
        s = FAHR_OK;
        memset(&m->err, 0, sizeof m->err);
        memcpy(m->mem0, nf_mem(m->inst), img->mem_size);
        memcpy(m->regs0, nf_regs(m->inst), sizeof m->regs0);
        m->state0 = *k;
    } else if (s == FAHR_OK || s == FAHR_ENDED) {
        s = FAHR_BAD_MODULE;
    }
    pthread_mutex_unlock(&fahr_lock);
    if (s != FAHR_OK) {
        free(m->mem0);
        free(m);
        return s;
    }
    *out = m;
    return FAHR_OK;
}

void fahr_close(fahr_module *m)
{
    if (m == NULL) {
        return;
    }
    pthread_mutex_lock(&fahr_lock);
    m->closed = 1;
    free(m->mem0);
    m->mem0 = NULL;
    pthread_mutex_unlock(&fahr_lock);
    /* The handle itself is kept, so a call through it after close says FAHR_CLOSED; the instance is freed with the others by
       fahr_clear, as nanoFahr frees no instance alone. */
}

fahr_status fahr_reset(fahr_module *m)
{
    fahr_status s;
    if (fahr_in_host) {
        return FAHR_BUSY;
    }
    pthread_mutex_lock(&fahr_lock);
    s = usable(m);
    if (s == FAHR_OK) {
        memcpy(nf_mem(m->inst), m->mem0, m->img.mem_size);
        memcpy(nf_regs(m->inst), m->regs0, sizeof m->regs0);
        *nf_state_of(m->inst) = m->state0;
        m->pending = 0;
    }
    pthread_mutex_unlock(&fahr_lock);
    return s;
}

int fahr_busy(void)
{
    return fahr_in_host;
}

void fahr_set_fuel(fahr_module *m, uint64_t fuel)
{
    pthread_mutex_lock(&fahr_lock);
    m->opts.fuel = fuel;
    pthread_mutex_unlock(&fahr_lock);
}

const fahr_error *fahr_last_error(const fahr_module *m)
{
    return &m->err;
}

fahr_status fahr_call(fahr_module *m, uint32_t export_no, const uint8_t *in, size_t in_len, uint8_t *out, size_t out_limit,
                      size_t *out_len)
{
    fahr_status s;
    if (fahr_in_host) {
        return FAHR_BUSY;
    }
    pthread_mutex_lock(&fahr_lock);
    s = usable(m);
    if (s == FAHR_OK && (export_no == 0 || export_no > m->img.exports)) {
        s = fail(m, FAHR_BAD_MODULE);
    }
    if (s == FAHR_OK && m->img.in_bytes[export_no - 1] != FAHR_IN_ANY && in_len != m->img.in_bytes[export_no - 1]) {
        s = fail(m, FAHR_BAD_INPUT);
    }
    if (s == FAHR_OK && in_len > FAHR_IN_ROOM) {
        s = fail(m, FAHR_TOO_LARGE);
    }
    if (s == FAHR_OK) {
        *out_len = 0;
        m->pending = 1;
        m->export_no = export_no;
        m->in = in;
        m->in_len = in_len;
        m->out = out;
        m->out_limit = out_limit;
        m->out_len = out_len;
        start_at(m, m->img.bind_pc, m->opts.fuel);
        s = run(m);
    }
    pthread_mutex_unlock(&fahr_lock);
    return s;
}

fahr_status fahr_resume(fahr_module *m, uint64_t fuel)
{
    fahr_status s;
    if (fahr_in_host) {
        return FAHR_BUSY;
    }
    pthread_mutex_lock(&fahr_lock);
    s = usable(m);
    if (s == FAHR_OK && !m->pending) {
        s = fail(m, FAHR_NOTHING_TO_RESUME);
    }
    if (s == FAHR_OK) {
        nf_state *k = nf_state_of(m->inst);
        k->fuel = fuel;
        k->status = NF_RUNNING;
        s = run(m);
    }
    pthread_mutex_unlock(&fahr_lock);
    return s;
}
