// Works out the "n" and "sig" values of YouTube's video addresses with the code of YouTube's own player.
// Plain C around QuickJS. The code runs without access to files, network or the app.
#include <stddef.h>

typedef struct Solver Solver;

// Finds the two functions in the player and saves them compiled at `path`. Takes over a minute on an iPad 1.
// Returns 0, or -1 with a reason in `error`. `progress` (0...1) may be NULL.
int SolverPrepare(const char *player, size_t length, const char *parser, const char *script, const char *path,
                  void (*progress)(double), char *error, size_t errorSize);
// Loads what SolverPrepare saved. NULL when the file does not fit.
Solver *SolverOpen(const char *path);
// kind is "n" or "sig". The caller frees the result. NULL when the player's code failed.
char *SolverRun(Solver *s, const char *kind, const char *input);
void SolverClose(Solver *s);
