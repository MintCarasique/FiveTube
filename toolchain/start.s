@ Entry point for iOS 5 (LC_UNIXTHREAD). Xcode no longer ships crt1.o for armv7.
@ On entry sp points at argc, followed by argv, NULL, envp, NULL, apple.
.syntax unified
.text
.thumb
.globl start
.thumb_func start
.p2align 2
start:
    ldr  r0, [sp]
    add  r1, sp, #4
    adds r2, r0, #1
    add  r2, r1, r2, lsl #2
    mov  r3, r2
1:  ldr  r4, [r3], #4
    cmp  r4, #0
    bne  1b
    mov  r4, sp
    bic  r4, r4, #7
    mov  sp, r4
    mov  r7, #0
    bl   _main
    bl   _exit
