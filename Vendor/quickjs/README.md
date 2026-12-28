QuickJS-NG v0.19.0 (https://github.com/quickjs-ng/quickjs, MIT license, see `LICENSE`): only the engine, without its tools.

One change in `quickjs.c`: `DIRECT_DISPATCH` is 0 on 32-bit ARM, because the current linker breaks its jump tables. `ios5.c` is ours.
