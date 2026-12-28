// Not part of QuickJS: a function it calls that appeared only in iOS 10.
// Declared by hand, because the current SDK marks it as newer than iOS 5.
#if defined(__arm__)
struct Seconds { long s, ns; };
struct Micro { long s; int us; };
int gettimeofday(struct Micro *, void *);
int clock_gettime(int clock, struct Seconds *t) {
    struct Micro m;
    gettimeofday(&m, 0);
    t->s = m.s;
    t->ns = m.us * 1000;
    return 0;
}
#endif
