; dmabell - the program fills a buffer, stores a byte in each of 20 lines that
; are not in the cache, more than the cache's ring takes, and at once tells a
; device to read (tb_join.cpp): BELL=1, by a write of NICR; BELL=2, by a flag in
; memory that the device polls. It reads the last byte first and must find
; everything, then writes the block's number at 40000. Eight buffers are on one
; place of the cache: all lines go out and in.
	.org	^x1000
start:	movl	#^xE000, sp
	movl	#1, r11
block:	extzv	#0, #3, r11, r6
	ashl	#16, r6, r6
	addl2	#^x103000, r6			; the buffer
	movab	^x5000, r2			; longword i is number * 65536 + i
	tstl	r2
	ashl	#16, r11, r3
	movl	#16, r4
src:	movl	r3, (r2)+
	incl	r3
	sobgtr	r4, src
	movab	^x5000, r2
	movl	r6, r7
	blbs	r11, long
	movl	#8, r4
quad:	movq	(r2)+, (r7)+
	sobgtr	r4, quad
	brb	last
long:	bbs	#1, r11, micro
	movl	#16, r4
copy:	movl	(r2)+, (r7)+
	sobgtr	r4, copy
	brb	last
micro:	movc3	#64, (r2), (r7)
last:
	movb	r11, ^x842(r6)
	movb	r11, ^x882(r6)
	movb	r11, ^x8C2(r6)
	movb	r11, ^x902(r6)
	movb	r11, ^x942(r6)
	movb	r11, ^x982(r6)
	movb	r11, ^x9C2(r6)
	movb	r11, ^xA02(r6)
	movb	r11, ^xA42(r6)
	movb	r11, ^xA82(r6)
	movb	r11, ^xAC2(r6)
	movb	r11, ^xB02(r6)
	movb	r11, ^xB42(r6)
	movb	r11, ^xB82(r6)
	movb	r11, ^xBC2(r6)
	movb	r11, ^xC02(r6)
	movb	r11, ^xC42(r6)
	movb	r11, ^xC82(r6)
	movb	r11, ^xCC2(r6)
	movb	r11, ^xD02(r6)
	movl	r11, @#^x40004			; go, BELL=2: overtakes the bytes in the cache
	movl	r11, @#^x21000064		; go, BELL=1
wait:	cmpl	@#^x40000, r11
	bneq	wait
	incl	r11
	cmpl	r11, #400
	bgtr	done
	brw	block
done:
	halt
