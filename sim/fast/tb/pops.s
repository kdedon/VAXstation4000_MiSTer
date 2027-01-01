; pops.s - the second register of a pair used as a base right after a string
; instruction or RET has written it, at every distance and alignment

DAT	= ^x9000

	.org	^x1000
start:	movl	#^x100000, sp
	movl	#DAT, r6
	movl	#DAT+^x100, r7
	movl	#^x9000, DAT+^x0
	movl	#^x10a111, DAT+^x4
	movl	#^x20b222, DAT+^x8
	movl	#^x30c333, DAT+^xc
	movl	#^x40d444, DAT+^x10
	movl	#^x50e555, DAT+^x14
	movl	#^x60f666, DAT+^x18
	movl	#^x700777, DAT+^x1c
	movl	#^x801888, DAT+^x20
	movl	#^x902999, DAT+^x24
	movl	#^xa03aaa, DAT+^x28
	movl	#^xb04bbb, DAT+^x2c
	movl	#^xc05ccc, DAT+^x30
	movl	#^xd06ddd, DAT+^x34
	movl	#^xe07eee, DAT+^x38
	movl	#^xf08fff, DAT+^x3c
	movl	#^x100a110, DAT+^x40
	movl	#^x110b221, DAT+^x44
	movl	#^x120c332, DAT+^x48
	movl	#^x130d443, DAT+^x4c
	movl	#^x140e554, DAT+^x50
	movl	#^x150f665, DAT+^x54
	movl	#^x1600776, DAT+^x58
	movl	#^x1701887, DAT+^x5c
	movl	#^x1802998, DAT+^x60
	movl	#^x1903aa9, DAT+^x64
	movl	#^x1a04bba, DAT+^x68
	movl	#^x1b05ccb, DAT+^x6c
	movl	#^x1c06ddc, DAT+^x70
	movl	#^x1d07eed, DAT+^x74
	movl	#^x1e08ffe, DAT+^x78
	movl	#^x1f0a10f, DAT+^x7c
	movl	#3, r10
loop:
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#0, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#4, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#8, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	(r1), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	(r3), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^x44, r1
	movl	#DAT+^x48, r3
	movl	#^x28, r5
	movc3	#13, (r6), (r7)
	nop
	nop
	nop
	nop
	movl	DAT+16(r5), r8
	addl2	r8, r9
	movl	#DAT+^xc, r3
	calls	#0, proc
	movl	(r3), r0
	addl2	r0, r1
	movl	#DAT+^x10, r3
	calls	#0, proc
	nop
	movl	(r3), r0
	addl2	r0, r1
	movl	#DAT+^x14, r3
	calls	#0, proc
	nop
	nop
	movl	(r3), r0
	addl2	r0, r1
	movl	#DAT+^x18, r3
	calls	#0, proc
	nop
	nop
	nop
	movl	(r3), r0
	addl2	r0, r1
	movl	#DAT+^x1c, r3
	calls	#0, proc
	nop
	nop
	nop
	nop
	movl	(r3), r0
	addl2	r0, r1
	movl	#DAT+^x14, r5
	calls	#0, proc
	movl	(r5), r0
	addl2	r0, r1
	movl	#DAT+^x18, r5
	calls	#0, proc
	nop
	movl	(r5), r0
	addl2	r0, r1
	movl	#DAT+^x1c, r5
	calls	#0, proc
	nop
	nop
	movl	(r5), r0
	addl2	r0, r1
	movl	#DAT+^x20, r5
	calls	#0, proc
	nop
	nop
	nop
	movl	(r5), r0
	addl2	r0, r1
	movl	#DAT+^x24, r5
	calls	#0, proc
	nop
	nop
	nop
	nop
	movl	(r5), r0
	addl2	r0, r1
	movl	#DAT+^x1c, r7
	calls	#0, proc
	movl	(r7), r0
	addl2	r0, r1
	movl	#DAT+^x100, r7
	movl	#DAT+^x20, r7
	calls	#0, proc
	nop
	movl	(r7), r0
	addl2	r0, r1
	movl	#DAT+^x100, r7
	movl	#DAT+^x24, r7
	calls	#0, proc
	nop
	nop
	movl	(r7), r0
	addl2	r0, r1
	movl	#DAT+^x100, r7
	movl	#DAT+^x28, r7
	calls	#0, proc
	nop
	nop
	nop
	movl	(r7), r0
	addl2	r0, r1
	movl	#DAT+^x100, r7
	movl	#DAT+^x2c, r7
	calls	#0, proc
	nop
	nop
	nop
	nop
	movl	(r7), r0
	addl2	r0, r1
	movl	#DAT+^x100, r7
	movl	#DAT+^x24, r9
	calls	#0, proc
	movl	(r9), r0
	addl2	r0, r1
	movl	#DAT+^x28, r9
	calls	#0, proc
	nop
	movl	(r9), r0
	addl2	r0, r1
	movl	#DAT+^x2c, r9
	calls	#0, proc
	nop
	nop
	movl	(r9), r0
	addl2	r0, r1
	movl	#DAT+^x30, r9
	calls	#0, proc
	nop
	nop
	nop
	movl	(r9), r0
	addl2	r0, r1
	movl	#DAT+^x34, r9
	calls	#0, proc
	nop
	nop
	nop
	nop
	movl	(r9), r0
	addl2	r0, r1
	movl	#DAT+^x2c, r11
	calls	#0, proc
	movl	(r11), r0
	addl2	r0, r1
	movl	#DAT+^x30, r11
	calls	#0, proc
	nop
	movl	(r11), r0
	addl2	r0, r1
	movl	#DAT+^x34, r11
	calls	#0, proc
	nop
	nop
	movl	(r11), r0
	addl2	r0, r1
	movl	#DAT+^x38, r11
	calls	#0, proc
	nop
	nop
	nop
	movl	(r11), r0
	addl2	r0, r1
	movl	#DAT+^x3c, r11
	calls	#0, proc
	nop
	nop
	nop
	nop
	movl	(r11), r0
	addl2	r0, r1
	decl	r10
	bleq	done
	jmp	loop
done:	halt
	.align	2
proc:	.word	^x0FFC
	clrl	r2
	clrl	r3
	clrl	r4
	clrl	r5
	clrl	r6
	clrl	r7
	clrl	r8
	clrl	r9
	clrl	r10
	clrl	r11
	ret
