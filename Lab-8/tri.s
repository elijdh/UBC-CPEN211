# System call numbers I'll need
.equ LX_WRITE, 64
.equ LX_EXIT, 93

# Program entry point
.global _start

# tri(NX, NY)
# a0 = NX (initial width increment)
# a1 = NY (height + also used as the step size for x)

tri:
        # I can't keep NX and NY in a0/a1 because syscalls overwrite them,
        # so I move them to temp registers.
        mv      t4, a0      # save NX
        mv      t5, a1      # save NY

        # x_max starts off as NX (this grows every row)
        mv      t2, t4

        # y = 0 (outer loop counter)
        addi    t3, x0, 0

# outer loop: runs NY times
outer_loop:
        # stop when y >= NY
        bge     t3, t5, tri_done

        # inner loop always starts x = 0
        addi    t0, x0, 0


# inner loop: x goes from 0 to x_max, stepping by NY
inner_loop:
        # if x >= x_max -> break
        bge     t0, t2, inner_done

        # print one star
        addi    a0, x0, 1      # stdout
        la      a1, star
        addi    a2, x0, 1      # 1 byte
        addi    a7, x0, LX_WRITE
        ecall

        # x += NY (weird loop from the lab C code)
        add     t0, t0, t5
        j       inner_loop

# finished printing stars for this row
inner_done:
        # print a newline
        addi    a0, x0, 1
        la      a1, newline
        addi    a2, x0, 1
        addi    a7, x0, LX_WRITE
        ecall

        # increase x_max by NX for the next row
        add     t2, t2, t4

        # y++
        addi    t3, t3, 1
        j       outer_loop

# return from the function
tri_done:
        jr      ra

# _start (main)
# I call tri() twice with different arguments.

_start:
        # First call: tri(5, 10)
        addi    a0, x0, 5     # NX = 5
        addi    a1, x0, 10    # NY = 10
        jal     ra, tri

        # Second call: tri(20, 10)
        addi    a0, x0, 20
        addi    a1, x0, 10
        jal     ra, tri

        # Exit program
        addi    a0, x0, 0
        addi    a7, x0, LX_EXIT
        ecall


# Data section

.data
star:     .ascii "*"
newline:  .ascii "\n"
