; t132_mwalk - a page table entry is changed and the page written at once, for the
; first time: the entry must keep the change (a software bit) and have PTE<M> as
; well. Before it, 0 to 7 stores to other lines, so that the change waits longer.
;@ dump=12100:20 dump=8000:4
	.include "mmsetup.inc"
SW	= ^x00200000
test:	movl	#S0+P0PT+^x100, r4
	movl	#^x8000, r6
	movl	#S0+^x19000, r7
	movl	#4, r8
again:	tstl	(r4)
	nop
	nop
	tstl	(r4)
	movl	r8, r5
	bisl2	#SW, (r4)+
	movl	r5, (r6)
	movab	512(r6), r6
	tstl	(r4)
	movl	r8, r5
	movl	r5, 512(r7)
	bisl2	#SW, (r4)+
	movl	r5, (r6)
	movab	512(r6), r6
	tstl	(r4)
	movl	r8, r5
	movl	r5, 1024(r7)
	movl	r5, 1088(r7)
	bisl2	#SW, (r4)+
	movl	r5, (r6)
	movab	512(r6), r6
	tstl	(r4)
	movl	r8, r5
	movl	r5, 1536(r7)
	movl	r5, 1600(r7)
	movl	r5, 1664(r7)
	bisl2	#SW, (r4)+
	movl	r5, (r6)
	movab	512(r6), r6
	tstl	(r4)
	movl	r8, r5
	movl	r5, 2048(r7)
	movl	r5, 2112(r7)
	movl	r5, 2176(r7)
	movl	r5, 2240(r7)
	bisl2	#SW, (r4)+
	movl	r5, (r6)
	movab	512(r6), r6
	tstl	(r4)
	movl	r8, r5
	movl	r5, 2560(r7)
	movl	r5, 2624(r7)
	movl	r5, 2688(r7)
	movl	r5, 2752(r7)
	movl	r5, 2816(r7)
	bisl2	#SW, (r4)+
	movl	r5, (r6)
	movab	512(r6), r6
	tstl	(r4)
	movl	r8, r5
	movl	r5, 3072(r7)
	movl	r5, 3136(r7)
	movl	r5, 3200(r7)
	movl	r5, 3264(r7)
	movl	r5, 3328(r7)
	movl	r5, 3392(r7)
	bisl2	#SW, (r4)+
	movl	r5, (r6)
	movab	512(r6), r6
	tstl	(r4)
	movl	r8, r5
	movl	r5, 3584(r7)
	movl	r5, 3648(r7)
	movl	r5, 3712(r7)
	movl	r5, 3776(r7)
	movl	r5, 3840(r7)
	movl	r5, 3904(r7)
	movl	r5, 3968(r7)
	bisl2	#SW, (r4)+
	movl	r5, (r6)
	movab	512(r6), r6
	movab	4096(r7), r7
	decl	r8
	beql	done
	brw	again
done:	halt
