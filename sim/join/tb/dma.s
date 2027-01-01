; dma - a device (tb_join.cpp, BOX=1) writes a block, two bytes in each longword
; of a line the program also writes, and a literal in the program's code, then
; the block's number behind them. The program waits for the number while it
; reads the block, checks everything and answers. R8 counts what was wrong.
; Start at 1000: physical; at 1800: with mapping on (P0 onto itself); at 1900:
; mapped, but pages 200 to 210 are frames 80 MB higher (BOXAT=5000000).
	.org	^x1000
start:	movl	#^xE000, sp
	clrl	r8
	clrl	r9
	movl	#1, r11
block:	incb	@#^x40081			; ours: bytes 1 and 3
	incb	@#^x4008B
	movl	#^x40040, r2
wait:	addl2	(r2)+, r10
	cmpl	r2, #^x40080
	blss	same
	movl	#^x40040, r2
same:	cmpl	@#^x40000, r11
	bneq	wait
	movl	#^x40040, r2			; longword i is number * 65536 + i
	ashl	#16, r11, r3
check:	cmpl	(r2)+, r3
	beql	good
	incl	r8
good:	incl	r3
	cmpl	r2, #^x40080
	blss	check
	cmpb	@#^x40080, r11			; the device's bytes 0 and 2
	beql	b1
	incl	r8
b1:	cmpb	@#^x4008A, r11
	beql	b2
	incl	r8
b2:	cmpb	@#^x40081, r11			; ours
	beql	b3
	incl	r8
b3:	cmpb	@#^x4008B, r11
	beql	b4
	incl	r8
b4:	pushl	#^x041F0000
	pushab	new
	rei
new:	clrl	r6
	jsb	@#^x42000
	cmpl	r6, r11
	beql	b5
	incl	r8
b5:	movl	r11, @#^x40004
	incl	r9
	incl	r11
	cmpl	r11, #300
	bgtr	end
	brw	block
end:	halt
	.org	^x1800
	movl	#^x50000, r0
	movl	#^xA0000000, r1
fill:	movl	r1, (r0)+
	incl	r1
	cmpl	r0, #^x51000
	blss	fill
	brw	on
	.org	^x1900
	movl	#^x50000, r0
	movl	#^xA0000000, r1
filh:	movl	r1, (r0)+
	incl	r1
	cmpl	r0, #^x51000
	blss	filh
	movl	#^x50800, r0
	movl	#^xA0028200, r1
high:	movl	r1, (r0)+
	incl	r1
	cmpl	r0, #^x50844
	blss	high
	movl	@#^x42000, @#^x5042000		; 42004 may have been written already
	movq	@#^x42008, @#^x5042008
on:	mtpr	#^x50000, #12
	mtpr	#^x400, #13
	mtpr	#^x80050000, #8
	mtpr	#^x400, #9
	mtpr	#^x200000, #11
	mtpr	#1, #56
	jmp	@#start
	.org	^x42000				; longword 42004 is the device's
	nop
	nop
	movl	#^x11111111, r6
	rsb
