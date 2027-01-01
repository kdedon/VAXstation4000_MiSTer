; t134_mwait - first writes to pages, whose entries were just changed, by stores that cross
; into a second such page, behind more stores than the queue holds, by a multiply, and on
; the wrong side of a branch: that page must stay unmodified.
;@ dump=12100:20 dump=8000:4 dump=81F0:8 dump=B000:4
	.include "mmsetup.inc"
SW	= ^x00200000
test:	movl	#S0+P0PT+^x100, r4		; PTE of page 40
	movl	#^x8000, r6
	movl	#S0+^x19000, r7
	movl	#^x12345678, r2
	movl	#^x0ABCDEF1, r3
	tstl	(r6)
	tstl	512(r6)
	movab	64(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	movl	r2, 510(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movab	64(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	movq	r2, 508(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movab	64(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	movw	r3, 511(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movab	64(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	mull3	r2, r3, 509(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movab	64(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	addl3	r2, r3, 2(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movl	r2, 0(r7)
	movl	r2, 64(r7)
	movl	r2, 128(r7)
	movab	192(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	movl	r2, 510(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movl	r2, 0(r7)
	movl	r2, 64(r7)
	movl	r2, 128(r7)
	movab	192(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	movq	r2, 508(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movl	r2, 0(r7)
	movl	r2, 64(r7)
	movl	r2, 128(r7)
	movab	192(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	movw	r3, 511(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movl	r2, 0(r7)
	movl	r2, 64(r7)
	movl	r2, 128(r7)
	movab	192(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	mull3	r2, r3, 509(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movl	r2, 0(r7)
	movl	r2, 64(r7)
	movl	r2, 128(r7)
	movab	192(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	addl3	r2, r3, 2(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movl	r2, 0(r7)
	movl	r2, 64(r7)
	movl	r2, 128(r7)
	movl	r2, 192(r7)
	movl	r2, 256(r7)
	movl	r2, 320(r7)
	movl	r2, 384(r7)
	movl	r2, 448(r7)
	movl	r2, 512(r7)
	movl	r2, 576(r7)
	movl	r2, 640(r7)
	movl	r2, 704(r7)
	movl	r2, 768(r7)
	movl	r2, 832(r7)
	movl	r2, 896(r7)
	movl	r2, 960(r7)
	movl	r2, 1024(r7)
	movl	r2, 1088(r7)
	movl	r2, 1152(r7)
	movl	r2, 1216(r7)
	movab	1280(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	movl	r2, 510(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movl	r2, 0(r7)
	movl	r2, 64(r7)
	movl	r2, 128(r7)
	movl	r2, 192(r7)
	movl	r2, 256(r7)
	movl	r2, 320(r7)
	movl	r2, 384(r7)
	movl	r2, 448(r7)
	movl	r2, 512(r7)
	movl	r2, 576(r7)
	movl	r2, 640(r7)
	movl	r2, 704(r7)
	movl	r2, 768(r7)
	movl	r2, 832(r7)
	movl	r2, 896(r7)
	movl	r2, 960(r7)
	movl	r2, 1024(r7)
	movl	r2, 1088(r7)
	movl	r2, 1152(r7)
	movl	r2, 1216(r7)
	movab	1280(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	movq	r2, 508(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movl	r2, 0(r7)
	movl	r2, 64(r7)
	movl	r2, 128(r7)
	movl	r2, 192(r7)
	movl	r2, 256(r7)
	movl	r2, 320(r7)
	movl	r2, 384(r7)
	movl	r2, 448(r7)
	movl	r2, 512(r7)
	movl	r2, 576(r7)
	movl	r2, 640(r7)
	movl	r2, 704(r7)
	movl	r2, 768(r7)
	movl	r2, 832(r7)
	movl	r2, 896(r7)
	movl	r2, 960(r7)
	movl	r2, 1024(r7)
	movl	r2, 1088(r7)
	movl	r2, 1152(r7)
	movl	r2, 1216(r7)
	movab	1280(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	movw	r3, 511(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movl	r2, 0(r7)
	movl	r2, 64(r7)
	movl	r2, 128(r7)
	movl	r2, 192(r7)
	movl	r2, 256(r7)
	movl	r2, 320(r7)
	movl	r2, 384(r7)
	movl	r2, 448(r7)
	movl	r2, 512(r7)
	movl	r2, 576(r7)
	movl	r2, 640(r7)
	movl	r2, 704(r7)
	movl	r2, 768(r7)
	movl	r2, 832(r7)
	movl	r2, 896(r7)
	movl	r2, 960(r7)
	movl	r2, 1024(r7)
	movl	r2, 1088(r7)
	movl	r2, 1152(r7)
	movl	r2, 1216(r7)
	movab	1280(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	mull3	r2, r3, 509(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	tstl	(r6)
	tstl	512(r6)
	movl	r2, 0(r7)
	movl	r2, 64(r7)
	movl	r2, 128(r7)
	movl	r2, 192(r7)
	movl	r2, 256(r7)
	movl	r2, 320(r7)
	movl	r2, 384(r7)
	movl	r2, 448(r7)
	movl	r2, 512(r7)
	movl	r2, 576(r7)
	movl	r2, 640(r7)
	movl	r2, 704(r7)
	movl	r2, 768(r7)
	movl	r2, 832(r7)
	movl	r2, 896(r7)
	movl	r2, 960(r7)
	movl	r2, 1024(r7)
	movl	r2, 1088(r7)
	movl	r2, 1152(r7)
	movl	r2, 1216(r7)
	movab	1280(r7), r7
	bisl2	#SW, (r4)
	bisl2	#SW, 4(r4)
	addl3	r2, r3, 2(r6)
	addl2	#8, r4
	movab	1024(r6), r6
	movl	#7, r8
	movl	#S0+P0PT+^x178, r4		; page 5E, never written
	movl	#^xBC00, r6
	tstl	(r6)
wrong:	movl	r8, (r7)+
	bisl2	#SW, (r4)
	tstl	r8
	bneq	over
	movl	r2, (r6)
over:	sobgtr	r8, wrong
	halt
