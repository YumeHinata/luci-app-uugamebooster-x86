.section .head,"a"
    .ascii "UUHK"
    .long 1
.global uu_tramp_ptr
.hidden uu_tramp_ptr
uu_tramp_ptr:
    .quad 0
