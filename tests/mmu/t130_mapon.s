; t130_mapon - mapping turned on, then off, while the prefetch of the next line is on the
; bus and slow: the code is out of the cache each time, the MTPR at each place in its line.
; Runs at P0 addresses that are the physical ones
;@ dump=18000:4 dump=8000:20 dma=100
	.include "mmsetup.inc"
BUF	= ^x8000
SZ	= ^x20000			; so far apart are lines that share a place in the cache
test:	jmp	@#low
low:	movl	#^x9000, sp
	mtpr	#0, #MAPEN
	clrl	r2				; the place
	clrl	r3				; the times that it came back
	clrl	r4
loop:	movl	#BUF, r0
fill:	movl	#^x01010101, (r0)+		; NOP
	cmpl	r0, #BUF+124
	blss	fill
	movl	#^x05010101, (r0)		; RSB
	movb	#^xDA, BUF[r2]			; MTPR #1, #MAPEN
	movb	#1, BUF+1[r2]
	movb	#MAPEN, BUF+2[r2]
	movb	#^xDA, BUF+64[r2]		; MTPR #0, #MAPEN
	movb	#0, BUF+65[r2]
	movb	#MAPEN, BUF+66[r2]
	movl	#3, r5
again:	clrl	r0
evict:	addl2	BUF+SZ(r0), r4
	addl2	BUF+<2*SZ>(r0), r4
	addl2	#16, r0
	cmpl	r0, #128
	blss	evict
	blbc	r5, go
	addl2	@#P0PT+SZ, r4			; and the page tables' lines
	addl2	@#SPT+^x240+SZ, r4
go:	jsb	@#BUF
	incl	r3
	sobgtr	r5, again
	incl	r2
	cmpl	r2, #60
	bgeq	done
	brw	loop
done:	movl	r3, @#LOG
	movl	r2, @#LOG+4
	halt
