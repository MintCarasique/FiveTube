#include "solver.h"
#include "quickjs.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>

#define STACK (700 * 1024)          // the calling thread needs at least 1 MB
#define MEMORY (110u * 1024 * 1024)

struct Solver { JSRuntime *rt; JSContext *cx; JSValue result; double deadline; };

static double Now(void) { struct timeval t; gettimeofday(&t, NULL); return t.tv_sec + t.tv_usec / 1e6; }
static int Late(JSContext *cx, void *deadline) { return Now() > *(double *)deadline; }

static JSRuntime *Runtime(double *deadline, double seconds) {
    JSRuntime *rt = JS_NewRuntime();
    if (!rt) return NULL;
    JS_SetMaxStackSize(rt, STACK);
    JS_SetMemoryLimit(rt, MEMORY);
    *deadline = Now() + seconds;
    JS_SetInterruptHandler(rt, Late, deadline);
    return rt;
}

#pragma mark Cutting the player into statements

typedef struct { const char *text; size_t *cuts; size_t count, room; size_t bodyStart, bodyEnd, length; } Pieces;

static int Word(int c) { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_' || c == '$' || c & 0x80; }

// A slash starts a regular expression after an operator or a keyword, and divides after a value.
static int StartsRegex(const char *s, size_t i) {
    while (i && strchr(" \n\r\t", s[i - 1])) i--;
    if (!i) return 1;
    int c = (unsigned char)s[i - 1];
    if (!Word(c)) return c != ')' && c != ']' && c != '}' && c != '"' && c != '\'' && c != '`';
    size_t e = i;
    while (i && Word((unsigned char)s[i - 1])) i--;
    if (i && s[i - 1] == '.') return 0;
    static const char *keys[] = {"return", "typeof", "case", "in", "of", "delete", "void", "throw", "new", "else", "do", "instanceof", "yield", "await"};
    for (size_t k = 0; k < sizeof keys / sizeof *keys; k++) if (strlen(keys[k]) == e - i && !memcmp(s + i, keys[k], e - i)) return 1;
    return 0;
}

static int AddCut(Pieces *p, size_t at) {
    if (p->count == p->room) {
        size_t room = p->room ? p->room * 2 : 4096, *more = realloc(p->cuts, room * sizeof *more);
        if (!more) return -1;
        p->cuts = more;
        p->room = room;
    }
    p->cuts[p->count++] = at;
    return 0;
}

// The player is one big function that is called at once. Cuts its body after every ";" that is not inside brackets
// and after every function declaration.
static int Cut(Pieces *p) {
    const char *s = p->text, *f = strstr(s, "(function(");
    if (!f || f - s > 4096) return -1;
    const char *b = strchr(f, '{');
    if (!b) return -1;
    p->bodyStart = (size_t)(b + 1 - s);
    char stack[4096];               // open brackets; '`' stands for a ${ inside a template
    int depth = 0, template = 0;
    size_t i = p->bodyStart;
    while (i < p->length) {
        char c = s[i];
        if (template) {
            if (c == '\\') i++;
            else if (c == '`') template = 0;
            else if (c == '$' && s[i + 1] == '{') { if (depth == sizeof stack) return -1; stack[depth++] = '`'; template = 0; i++; }
            i++;
            continue;
        }
        switch (c) {
            case '"': case '\'':
                for (i++; i < p->length && s[i] != c; i++) if (s[i] == '\\') i++;
                break;
            case '`': template = 1; break;
            case '/':
                if (s[i + 1] == '/') { while (i < p->length && s[i] != '\n') i++; break; }
                if (s[i + 1] == '*') { const char *e = strstr(s + i + 2, "*/"); if (!e) return -1; i = (size_t)(e + 1 - s); break; }
                if (StartsRegex(s, i)) {
                    int set = 0;
                    for (i++; i < p->length && (s[i] != '/' || set); i++) {
                        if (s[i] == '\\') i++;
                        else if (s[i] == '[') set = 1;
                        else if (s[i] == ']') set = 0;
                        else if (s[i] == '\n') return -1;
                    }
                }
                break;
            case '(': case '[': case '{': if (depth == sizeof stack) return -1; stack[depth++] = c; break;
            case ')': case ']': depth--; break;
            case '}':
                if (!depth) { p->bodyEnd = i; goto end; }
                if (stack[--depth] == '`') { template = 1; break; }
                if (!depth) {
                    size_t from = p->count ? p->cuts[p->count - 1] : p->bodyStart;
                    from += strspn(s + from, " \n\r\t");
                    if (!strncmp(s + from, "function", 8) && !Word((unsigned char)s[from + 8]) && AddCut(p, i + 1)) return -1;
                }
                break;
            case ';': {
                if (depth) break;
                size_t next = i + 1 + strspn(s + i + 1, " \n\r\t");
                if (!strncmp(s + next, "else", 4) && !Word((unsigned char)s[next + 4])) break;     // if (a) b; else c;
                if (AddCut(p, i + 1)) return -1;
                break;
            }
        }
        if (depth < 0) return -1;
        i++;
    }
    return -1;
end:
    if (!p->count) return -1;
    return p->cuts[p->count - 1] == p->bodyEnd ? 0 : AddCut(p, p->bodyEnd);
}

#pragma mark Preparing

typedef struct { Pieces pieces; char *out; size_t length, room; int full; void (*progress)(double); } Job;

static JSValue Piece(JSContext *cx, JSValueConst this, int n, JSValueConst *v) {
    Pieces *p = &((Job *)JS_GetContextOpaque(cx))->pieces;
    int32_t i = 0;
    if (JS_ToInt32(cx, &i, v[0]) || i < 0 || (size_t)i >= p->count) return JS_UNDEFINED;
    size_t a = i ? p->cuts[i - 1] : p->bodyStart;
    return JS_NewStringLen(cx, p->text + a, p->cuts[i] - a);
}

static void Append(Job *j, const char *s, size_t n) {
    if (j->full) return;
    if (j->length + n + 1 > j->room) {
        size_t room = j->room + n + 1024 * 1024;
        char *more = realloc(j->out, room);
        if (!more) { j->full = 1; return; }
        j->out = more;
        j->room = room;
    }
    memcpy(j->out + j->length, s, n);
    j->length += n;
    j->out[j->length] = 0;
}

static JSValue Emit(JSContext *cx, JSValueConst this, int n, JSValueConst *v) {
    size_t l;
    const char *s = JS_ToCStringLen(cx, &l, v[0]);
    if (!s) return JS_EXCEPTION;
    Append(JS_GetContextOpaque(cx), s, l);
    JS_FreeCString(cx, s);
    return JS_UNDEFINED;
}

static JSValue Progress(JSContext *cx, JSValueConst this, int n, JSValueConst *v) {
    Job *j = JS_GetContextOpaque(cx);
    double x = 0;
    if (j->progress && !JS_ToFloat64(cx, &x, v[0])) j->progress(x);
    return JS_UNDEFINED;
}

static void Reason(JSContext *cx, char *error, size_t size) {
    JSValue e = JS_GetException(cx);
    const char *s = JS_ToCString(cx, e);
    snprintf(error, size, "%s", s ? s : "unknown error");
    JS_FreeCString(cx, s);
    JS_FreeValue(cx, e);
}

static int Save(const char *path, const uint8_t *bytes, size_t length) {
    char part[1024];
    if (snprintf(part, sizeof part, "%s.part", path) >= (int)sizeof part) return -1;
    FILE *f = fopen(part, "wb");
    if (!f) return -1;
    int ok = fwrite(bytes, 1, length, f) == length;
    ok = !fclose(f) && ok;
    if (ok && !rename(part, path)) return 0;
    remove(part);
    return -1;
}

int SolverPrepare(const char *player, size_t length, const char *parser, const char *script, const char *path,
                  void (*progress)(double), char *error, size_t errorSize) {
    Job job = {{.text = player, .length = length}};
    job.progress = progress;
    int status = -1;
    double deadline;
    if (Cut(&job.pieces)) { snprintf(error, errorSize, "unexpected structure"); goto done; }

    JSRuntime *rt = Runtime(&deadline, 600);
    JSContext *cx = JS_NewContext(rt);
    JS_SetContextOpaque(cx, &job);
    JSValue g = JS_GetGlobalObject(cx);
    JS_SetPropertyStr(cx, g, "count", JS_NewInt32(cx, (int)job.pieces.count));
    JS_SetPropertyStr(cx, g, "piece", JS_NewCFunction(cx, Piece, "piece", 1));
    JS_SetPropertyStr(cx, g, "emit", JS_NewCFunction(cx, Emit, "emit", 1));
    JS_SetPropertyStr(cx, g, "progress", JS_NewCFunction(cx, Progress, "progress", 1));
    JS_FreeValue(cx, g);
    JSValue r = JS_Eval(cx, parser, strlen(parser), "parser", JS_EVAL_TYPE_GLOBAL);
    int failed = JS_IsException(r);
    JS_FreeValue(cx, r);
    if (!failed) {
        r = JS_Eval(cx, script, strlen(script), "solver", JS_EVAL_TYPE_GLOBAL);
        failed = JS_IsException(r);
        JS_FreeValue(cx, r);
    }
    if (failed) Reason(cx, error, errorSize);
    JS_FreeContext(cx);
    JS_FreeRuntime(rt);
    if (failed) goto done;
    if (job.full) { snprintf(error, errorSize, "out of memory"); goto done; }

    // A fresh engine compiles the result, so the parser's memory is already gone.
    rt = Runtime(&deadline, 120);
    cx = JS_NewContext(rt);
    r = JS_Eval(cx, job.out, job.length, "player", JS_EVAL_TYPE_GLOBAL | JS_EVAL_FLAG_COMPILE_ONLY);
    free(job.out);
    job.out = NULL;
    if (JS_IsException(r)) {
        Reason(cx, error, errorSize);
    } else {
        size_t n = 0;
        uint8_t *bytes = JS_WriteObject(cx, &n, r, JS_WRITE_OBJ_BYTECODE | JS_WRITE_OBJ_STRIP_SOURCE | JS_WRITE_OBJ_STRIP_DEBUG);
        if (bytes && !Save(path, bytes, n)) status = 0; else snprintf(error, errorSize, "could not save");
        js_free(cx, bytes);
    }
    JS_FreeValue(cx, r);
    JS_FreeContext(cx);
    JS_FreeRuntime(rt);
done:
    free(job.out);
    free(job.pieces.cuts);
    return status;
}

#pragma mark Solving

Solver *SolverOpen(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    rewind(f);
    uint8_t *bytes = n > 0 ? malloc((size_t)n) : NULL;
    size_t got = bytes ? fread(bytes, 1, (size_t)n, f) : 0;
    fclose(f);
    Solver *s = got && got == (size_t)n ? calloc(1, sizeof *s) : NULL;
    if (!s) { free(bytes); return NULL; }
    s->rt = Runtime(&s->deadline, 60);
    s->cx = JS_NewContext(s->rt);
    JSValue code = JS_ReadObject(s->cx, bytes, got, JS_READ_OBJ_BYTECODE);
    free(bytes);
    JSValue start = JS_IsException(code) ? code : JS_EvalFunction(s->cx, code);
    s->result = JS_NewObject(s->cx);
    JSValue r = JS_IsException(start) ? JS_EXCEPTION : JS_Call(s->cx, start, JS_UNDEFINED, 1, &s->result);
    int ok = !JS_IsException(r);
    JS_FreeValue(s->cx, r);
    JS_FreeValue(s->cx, start);
    if (ok) return s;
    SolverClose(s);
    return NULL;
}

char *SolverRun(Solver *s, const char *kind, const char *input) {
    JS_UpdateStackTop(s->rt);
    s->deadline = Now() + 20;
    JSValue f = JS_GetPropertyStr(s->cx, s->result, kind), in = JS_NewString(s->cx, input);
    JSValue r = JS_Call(s->cx, f, JS_UNDEFINED, 1, &in);
    char *out = NULL;
    if (JS_IsString(r)) {
        const char *t = JS_ToCString(s->cx, r);
        if (t) out = strdup(t);
        JS_FreeCString(s->cx, t);
    } else if (JS_IsException(r)) {
        JS_FreeValue(s->cx, JS_GetException(s->cx));
    }
    JS_FreeValue(s->cx, r);
    JS_FreeValue(s->cx, in);
    JS_FreeValue(s->cx, f);
    return out;
}

void SolverClose(Solver *s) {
    if (!s) return;
    JS_FreeValue(s->cx, s->result);
    JS_FreeContext(s->cx);
    JS_FreeRuntime(s->rt);
    free(s);
}
