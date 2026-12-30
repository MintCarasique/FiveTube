#include "remux.h"
#include <stdlib.h>
#include <string.h>

typedef struct { uint64_t offset; uint32_t size, duration; } Part;

struct Track {
    int video;
    uint32_t scale;                         // ticks per second
    int64_t shift;                          // media time shown at zero
    uint32_t duration, size, flags;         // defaults of samples
    uint8_t *sets; size_t setsLength;       // SPS and PPS with start codes
    int object, rate, channels;             // of AAC
    Part *parts; int count; uint32_t partScale;
};

#pragma mark Reading

typedef struct { const uint8_t *p, *end; int bad; } Reader;

static uint64_t Get(Reader *r, int bytes) {
    if (r->end - r->p < bytes) { r->bad = 1; r->p = r->end; return 0; }
    uint64_t v = 0;
    while (bytes--) v = v << 8 | *r->p++;
    return v;
}
static void Skip(Reader *r, size_t bytes) {
    if ((size_t)(r->end - r->p) < bytes) { r->bad = 1; r->p = r->end; } else r->p += bytes;
}

#define TYPE(a, b, c, d) ((uint32_t)(a) << 24 | (b) << 16 | (c) << 8 | (d))

// Takes the next box out of r.
static int Next(Reader *r, uint32_t *type, Reader *body) {
    if (r->end - r->p < 8) return 0;
    const uint8_t *start = r->p;
    uint64_t size = Get(r, 4);
    *type = (uint32_t)Get(r, 4);
    if (size == 1) size = Get(r, 8);
    if (r->bad || size < (uint64_t)(r->p - start) || size > (uint64_t)(r->end - start)) return 0;
    body->p = r->p;
    body->end = r->p = start + size;
    body->bad = 0;
    return 1;
}

static int Find(Reader in, uint32_t wanted, Reader *body) {
    uint32_t type;
    while (Next(&in, &type, body)) if (type == wanted) return 1;
    return 0;
}

static int ReadSets(Track *t, Reader r) {
    Skip(&r, 4);
    if ((Get(&r, 1) & 3) != 3) return 0;    // the length of a unit takes 4 bytes, as a start code does
    t->sets = malloc((size_t)(r.end - r.p) * 3 + 8);
    if (!t->sets) return 0;
    for (int kind = 0; kind < 2; kind++) {
        int n = (int)Get(&r, 1) & (kind ? 255 : 31);
        while (n--) {
            size_t length = (size_t)Get(&r, 2);
            const uint8_t *from = r.p;
            Skip(&r, length);
            if (r.bad) return 0;
            memcpy(t->sets + t->setsLength, "\0\0\0\1", 4);
            memcpy(t->sets + t->setsLength + 4, from, length);
            t->setsLength += 4 + length;
        }
    }
    return t->setsLength > 0;
}

// Descriptors nest: 3 { 4 { 5 = AudioSpecificConfig } }
static int ReadAudio(Track *t, Reader r) {
    Skip(&r, 4);
    while (r.end - r.p > 2) {
        int tag = (int)Get(&r, 1), length = 0, b;
        do { b = (int)Get(&r, 1); length = length << 7 | (b & 127); } while (b & 128 && !r.bad);
        if (tag == 3) Skip(&r, 3);
        else if (tag == 4) Skip(&r, 13);
        else if (tag == 5) {
            int v = (int)Get(&r, 2);
            t->object = v >> 11;
            t->rate = v >> 7 & 15;
            t->channels = v >> 3 & 15;
            return !r.bad && t->object >= 1 && t->object <= 4 && t->rate < 13 && t->channels > 0 && t->channels < 8;
        } else Skip(&r, (size_t)length);
    }
    return 0;
}

static int ReadMovie(Track *t, Reader moov) {
    Reader b, trak, mdia, minf, stbl, stsd, entry;
    uint32_t type;
    if (Find(moov, TYPE('m','v','e','x'), &b) && Find(b, TYPE('t','r','e','x'), &b)) {
        Skip(&b, 12);
        t->duration = (uint32_t)Get(&b, 4);
        t->size = (uint32_t)Get(&b, 4);
        t->flags = (uint32_t)Get(&b, 4);
    }
    if (!Find(moov, TYPE('t','r','a','k'), &trak) || !Find(trak, TYPE('m','d','i','a'), &mdia)) return 0;
    if (Find(trak, TYPE('e','d','t','s'), &b) && Find(b, TYPE('e','l','s','t'), &b)) {
        int version = (int)Get(&b, 1);
        Skip(&b, 3);
        if (Get(&b, 4) == 1) {
            Skip(&b, version ? 8 : 4);
            t->shift = version ? (int64_t)Get(&b, 8) : (int32_t)Get(&b, 4);
            if (b.bad || t->shift < 0) t->shift = 0;
        }
    }
    if (!Find(mdia, TYPE('m','d','h','d'), &b)) return 0;
    Skip(&b, *b.p ? 20 : 12);
    t->scale = (uint32_t)Get(&b, 4);
    if (b.bad || !t->scale) return 0;
    if (!Find(mdia, TYPE('m','i','n','f'), &minf) || !Find(minf, TYPE('s','t','b','l'), &stbl) || !Find(stbl, TYPE('s','t','s','d'), &stsd)) return 0;
    Skip(&stsd, 8);
    if (!Next(&stsd, &type, &entry)) return 0;
    if (type == TYPE('a','v','c','1')) {
        t->video = 1;
        Skip(&entry, 78);
        return Find(entry, TYPE('a','v','c','C'), &b) && ReadSets(t, b);
    }
    if (type != TYPE('m','p','4','a')) return 0;
    Skip(&entry, 28);
    return Find(entry, TYPE('e','s','d','s'), &b) && ReadAudio(t, b);
}

static int ReadIndex(Track *t, Reader r, uint64_t end) {
    int version = (int)Get(&r, 1);
    Skip(&r, 7);
    t->partScale = (uint32_t)Get(&r, 4);
    Skip(&r, version ? 8 : 4);
    uint64_t offset = end + Get(&r, version ? 8 : 4);
    Skip(&r, 2);
    int count = (int)Get(&r, 2);
    if (r.bad || !count || !t->partScale || r.end - r.p < count * 12) return 0;
    t->parts = calloc((size_t)count, sizeof(Part));
    if (!t->parts) return 0;
    for (int i = 0; i < count; i++) {
        uint32_t size = (uint32_t)Get(&r, 4);
        if (size >> 31) return 0;           // an index of indexes
        t->parts[i].offset = offset;
        t->parts[i].size = size;
        t->parts[i].duration = (uint32_t)Get(&r, 4);
        Skip(&r, 4);
        offset += size;
    }
    t->count = count;
    return 1;
}

Track *TrackOpen(const uint8_t *data, size_t length) {
    Track *t = calloc(1, sizeof *t);
    if (!t) return NULL;
    Reader file = {data, data + length, 0}, body;
    uint32_t type;
    int movie = 0;
    while (Next(&file, &type, &body)) {
        if (type == TYPE('m','o','o','v')) movie = ReadMovie(t, body);
        else if (type == TYPE('s','i','d','x') && movie && ReadIndex(t, body, (uint64_t)(file.p - data))) return t;
    }
    TrackClose(t);
    return NULL;
}

void TrackClose(Track *t) {
    if (!t) return;
    free(t->sets);
    free(t->parts);
    free(t);
}

int TrackIsVideo(const Track *t) { return t->video; }
int TrackCount(const Track *t) { return t->count; }
void TrackPart(const Track *t, int i, uint64_t *offset, uint32_t *size, double *duration) {
    *offset = t->parts[i].offset;
    *size = t->parts[i].size;
    *duration = (double)t->parts[i].duration / t->partScale;
}

#pragma mark Writing

typedef struct { uint32_t size, duration, flags; int32_t delay; } Sample;

enum { kPacket = 188, kPackets = 64, kVideoPid = 0x100, kMapPid = 0x1000 };

struct Remux {
    const Track *t;
    int part, place, stopped, tagged, counter;
    uint64_t later;                         // at 90 kHz
    int (*write)(void *, const void *, size_t);
    void *context;
    uint8_t *in; size_t have, room;         // what has arrived and is not used yet
    uint64_t used;                          // bytes of the part before `in`
    Sample *samples; int count, next;       // of the current fragment
    uint64_t time;                          // decoding time of samples[next]
    uint64_t skip;                          // bytes to pass over
    uint8_t out[kPacket * kPackets]; size_t filled;
};

Remux *RemuxOpen(const Track *t, int part, double later, int place, int (*write)(void *, const void *, size_t), void *context) {
    if (part < 0 || part >= t->count) return NULL;
    Remux *r = calloc(1, sizeof *r);
    if (!r) return NULL;
    r->t = t;
    r->part = part;
    r->place = place;
    r->later = (uint64_t)(later * 90000 + 0.5);
    r->write = write;
    r->context = context;
    return r;
}

void RemuxClose(Remux *r) {
    if (!r) return;
    free(r->in);
    free(r->samples);
    free(r);
}

static void Flush(Remux *r) {
    if (r->filled && !r->stopped && !r->write(r->context, r->out, r->filled)) r->stopped = 1;
    r->filled = 0;
}

static void Put(Remux *r, const void *bytes, size_t length) {
    const uint8_t *p = bytes;
    while (length) {
        if (r->filled == sizeof r->out) Flush(r);
        size_t n = sizeof r->out - r->filled;
        if (n > length) n = length;
        memcpy(r->out + r->filled, p, n);
        r->filled += n;
        p += n;
        length -= n;
    }
}

// 90 kHz. Ten seconds are added so that nothing is negative.
static uint64_t Clock(const Remux *r, int64_t time) {
    const Track *t = r->t;
    time -= t->shift;
    int64_t whole = time / t->scale, rest = time % t->scale;
    return ((uint64_t)(900000 + whole * 90000 + rest * 90000 / t->scale) + r->later) & 0x1FFFFFFFFull;
}

static void PutTable(Remux *r, int pid, const uint8_t *section, size_t length) {
    uint8_t p[kPacket];
    memset(p, 0xFF, sizeof p);
    p[0] = 0x47;
    p[1] = (uint8_t)(0x40 | pid >> 8);
    p[2] = (uint8_t)pid;
    p[3] = (uint8_t)(0x10 | (r->place & 15));    // there is one in each segment
    p[4] = 0;
    memcpy(p + 5, section, length);
    uint32_t crc = 0xFFFFFFFF;
    for (size_t i = 0; i < length; i++) {
        crc ^= (uint32_t)section[i] << 24;
        for (int b = 0; b < 8; b++) crc = crc >> 31 ? crc << 1 ^ 0x04C11DB7 : crc << 1;
    }
    for (int i = 0; i < 4; i++) p[5 + length + (size_t)i] = (uint8_t)(crc >> (24 - 8 * i));
    Put(r, p, sizeof p);
}

static void PutTime(uint8_t *p, int mark, uint64_t t) {
    p[0] = (uint8_t)(mark << 4 | (t >> 29 & 14) | 1);
    p[1] = (uint8_t)(t >> 22);
    p[2] = (uint8_t)(t >> 14 | 1);
    p[3] = (uint8_t)(t >> 7);
    p[4] = (uint8_t)(t << 1 | 1);
}

// One picture. head goes before body. last: the segment ends here.
static void PutPicture(Remux *r, const uint8_t *head, size_t headLength, const uint8_t *body, size_t length, uint64_t dts, int key, int last) {
    size_t left = headLength + length, done = 0, start = kPacket - 4 - 8;
    size_t packets = 1 + (left > start ? (left - start + kPacket - 5) / (kPacket - 4) : 0);
    // Packets of all segments are counted together modulo 16, and a segment does not know the count of the
    // previous one. So each has a multiple of 16: the missing ones are made by leaving some almost empty.
    // There are always enough bytes, because the head alone has 19.
    if (last) while (((size_t)r->counter + packets) % 16) packets++;
    int first = 1;
    while (left) {
        uint8_t p[kPacket];
        p[0] = 0x47;
        p[1] = (uint8_t)((first ? 0x40 : 0) | kVideoPid >> 8);
        p[2] = (uint8_t)kVideoPid;
        size_t field = first ? 8 : 0, room = kPacket - 4 - field, take = room;
        packets--;
        if (take > left - packets) take = left - packets;       // a byte for each of the others
        field += room - take;
        p[3] = (uint8_t)((field ? 0x30 : 0x10) | (r->counter++ & 15));
        if (field) {
            p[4] = (uint8_t)(field - 1);
            if (field > 1) { p[5] = 0; memset(p + 6, 0xFF, field - 2); }
            if (first) {
                uint64_t c = (dts - 63000) & 0x1FFFFFFFFull;
                p[5] = (uint8_t)(key ? 0x50 : 0x10);
                p[6] = (uint8_t)(c >> 25);
                p[7] = (uint8_t)(c >> 17);
                p[8] = (uint8_t)(c >> 9);
                p[9] = (uint8_t)(c >> 1);
                p[10] = (uint8_t)(c << 7 | 0x7E);
                p[11] = 0;
            }
        }
        uint8_t *to = p + 4 + field;
        for (size_t n = take; n;) {
            const uint8_t *from = done < headLength ? head + done : body + (done - headLength);
            size_t m = done < headLength ? headLength - done : n;
            if (m > n) m = n;
            memcpy(to, from, m);
            to += m;
            done += m;
            n -= m;
        }
        left -= take;
        first = 0;
        Put(r, p, sizeof p);
    }
}

static int PutVideo(Remux *r, uint8_t *data, const Sample *s, int last) {
    static const uint8_t programs[] = {0, 0xB0, 13, 0, 1, 0xC1, 0, 0, 0, 1, 0xE0 | kMapPid >> 8, kMapPid & 255};
    static const uint8_t map[] = {2, 0xB0, 18, 0, 1, 0xC1, 0, 0, 0xE0 | kVideoPid >> 8, kVideoPid & 255, 0xF0, 0, 0x1B, 0xE0 | kVideoPid >> 8, kVideoPid & 255, 0xF0, 0};
    if (!r->tagged) {
        PutTable(r, 0, programs, sizeof programs);
        PutTable(r, kMapPid, map, sizeof map);
        r->tagged = 1;
    }
    // Lengths of units become start codes of the same size.
    int key = 0, delimiter = 0, first = 1;
    for (size_t at = 0; at < s->size;) {
        if (s->size - at < 5) return 0;
        size_t length = (size_t)data[at] << 24 | (size_t)data[at + 1] << 16 | (size_t)data[at + 2] << 8 | data[at + 3];
        if (!length || length > s->size - at - 4) return 0;
        int kind = data[at + 4] & 31;
        if (kind == 5) key = 1;
        if (first && kind == 9) delimiter = 1;
        first = 0;
        memcpy(data + at, "\0\0\0\1", 4);
        at += 4 + length;
    }
    uint64_t dts = Clock(r, (int64_t)r->time), pts = Clock(r, (int64_t)r->time + s->delay);
    size_t sets = key ? r->t->setsLength : 0;
    uint8_t *head = malloc(19 + 6 + sets);
    if (!head) return 0;
    static const uint8_t start[] = {0, 0, 1, 0xE0, 0, 0, 0x80, 0xC0, 10};
    memcpy(head, start, sizeof start);
    PutTime(head + 9, 3, pts);
    PutTime(head + 14, 1, dts);
    size_t n = 19;
    if (!delimiter) { memcpy(head + n, "\0\0\0\1\x09\xF0", 6); n += 6; }
    memcpy(head + n, r->t->sets, sets);
    PutPicture(r, head, n + sets, data, s->size, dts, key, last);
    free(head);
    return 1;
}

static int PutAudio(Remux *r, const uint8_t *data, const Sample *s) {
    const Track *t = r->t;
    if (!r->tagged) {
        // HLS wants the time of the first frame in an ID3 tag.
        static const char owner[] = "com.apple.streaming.transportStreamTimestamp";
        uint8_t tag[20 + sizeof owner + 8] = {'I', 'D', '3', 4, 0, 0, 0, 0, 0, 10 + sizeof owner + 8, 'P', 'R', 'I', 'V', 0, 0, 0, sizeof owner + 8, 0, 0};
        memcpy(tag + 20, owner, sizeof owner);
        uint64_t time = Clock(r, (int64_t)r->time);
        for (int i = 0; i < 8; i++) tag[20 + (int)sizeof owner + i] = (uint8_t)(time >> (56 - 8 * i));
        Put(r, tag, sizeof tag);
        r->tagged = 1;
    }
    uint32_t length = s->size + 7;
    if (length > 0x1FFF) return 0;
    uint8_t h[7] = {0xFF, 0xF1, (uint8_t)((t->object - 1) << 6 | t->rate << 2 | t->channels >> 2), (uint8_t)(t->channels << 6 | length >> 11),
                    (uint8_t)(length >> 3), (uint8_t)(length << 5 | 31), 0xFC};
    Put(r, h, sizeof h);
    Put(r, data, s->size);
    return 1;
}

// moof: where the samples are. The data of the only track goes right after it in mdat.
static int ReadFragment(Remux *r, Reader moof) {
    Reader traf, b;
    uint32_t type;
    uint32_t duration = r->t->duration, size = r->t->size, flags = r->t->flags;
    free(r->samples);
    r->samples = NULL;
    r->count = r->next = 0;
    if (!Find(moof, TYPE('t','r','a','f'), &traf) || !Find(traf, TYPE('t','f','h','d'), &b)) return 0;
    uint32_t f = (uint32_t)Get(&b, 4);
    Skip(&b, 4);
    if (f & 1) Skip(&b, 8);
    if (f & 2) Skip(&b, 4);
    if (f & 8) duration = (uint32_t)Get(&b, 4);
    if (f & 16) size = (uint32_t)Get(&b, 4);
    if (f & 32) flags = (uint32_t)Get(&b, 4);
    if (!Find(traf, TYPE('t','f','d','t'), &b)) return 0;
    int version = (int)(Get(&b, 4) >> 24);
    r->time = Get(&b, version ? 8 : 4);
    while (Next(&traf, &type, &b)) {
        if (type != TYPE('t','r','u','n')) continue;
        f = (uint32_t)Get(&b, 4);
        uint32_t n = (uint32_t)Get(&b, 4);
        if (f & 1) Skip(&b, 4);
        uint32_t firstFlags = f & 4 ? (uint32_t)Get(&b, 4) : flags;
        if (b.bad || n > 100000) return 0;
        Sample *more = realloc(r->samples, ((size_t)r->count + n + 1) * sizeof *more);
        if (!more) return 0;
        r->samples = more;
        for (uint32_t i = 0; i < n; i++) {
            Sample *s = &more[r->count++];
            s->duration = f & 0x100 ? (uint32_t)Get(&b, 4) : duration;
            s->size = f & 0x200 ? (uint32_t)Get(&b, 4) : size;
            s->flags = f & 0x400 ? (uint32_t)Get(&b, 4) : i ? flags : firstFlags;
            s->delay = f & 0x800 ? (int32_t)Get(&b, 4) : 0;
            if (b.bad || s->size > 8 << 20) return 0;
        }
    }
    return r->count > 0;
}

int RemuxFeed(Remux *r, const uint8_t *bytes, size_t length) {
    if (r->stopped) return 0;
    if (r->have + length > r->room) {
        size_t room = (r->have + length) * 3 / 2;
        uint8_t *in = realloc(r->in, room);
        if (!in) { r->stopped = 1; return 0; }
        r->in = in;
        r->room = room;
    }
    memcpy(r->in + r->have, bytes, length);
    r->have += length;
    size_t at = 0;
    while (!r->stopped) {
        size_t left = r->have - at;
        if (r->skip) {
            size_t n = r->skip < left ? (size_t)r->skip : left;
            if (!n) break;
            r->skip -= n;
            at += n;
        } else if (r->next < r->count) {
            const Sample *s = &r->samples[r->next];
            if (left < s->size) break;
            int last = r->used + at + s->size >= r->t->parts[r->part].size;
            if (!(r->t->video ? PutVideo(r, r->in + at, s, last) : PutAudio(r, r->in + at, s))) { r->stopped = 1; break; }
            r->time += s->duration;
            r->next++;
            at += s->size;
        } else {
            // Between fragments.
            if (left < 8) break;
            Reader h = {r->in + at, r->in + at + 8, 0};
            uint32_t size = (uint32_t)Get(&h, 4), type = (uint32_t)Get(&h, 4);
            if (size < 8) { r->stopped = 1; break; }
            if (type == TYPE('m','d','a','t')) {
                if (!r->count) { r->stopped = 1; break; }
                r->next = 0;
                uint64_t total = 0;
                for (int i = 0; i < r->count; i++) total += r->samples[i].size;
                if (total != size - 8) { r->stopped = 1; break; }
                at += 8;
            } else if (type == TYPE('m','o','o','f')) {
                if (size > 4 << 20) { r->stopped = 1; break; }
                if (left < size) break;
                Reader body = {r->in + at + 8, r->in + at + size, 0};
                if (!ReadFragment(r, body)) { r->stopped = 1; break; }
                at += size;
                r->next = r->count;                 // they start in mdat
            } else {
                r->skip = size;
            }
        }
    }
    r->used += at;
    r->have -= at;
    memmove(r->in, r->in + at, r->have);
    Flush(r);
    return !r->stopped;
}

int RemuxFinish(Remux *r) {
    return !r->stopped && r->tagged && !r->have && !r->skip && r->next == r->count;
}
