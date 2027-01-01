; BBS to BBCC with the position in memory: every address form, just stored, stepped
; pointers, the base the same register or stepped by it, RET and calls close by
	.org	^x1000
start:	movl	#^x100000, sp
	movl	#^x01234567, r8
	movl	#^x9000, r6
	movl	#200, r7
f1:	mull2	#69069, r8
	incl	r8
	movl	r8, (r6)+
	sobgtr	r7, f1
	movl	#60, @#^x8000
	moval	@#^x8100, r11
	movl	#^x9100, r6
loop:
	mull2	#69069, r8
	incl	r8
	ashl	#-13, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	bbcs	22(r11), r8, b0
	addl2	#34, r5
b0:
	addl2	r7, r5
	addl2	4(r6), r5
	bbc	@#^x8104, (r6), b1
	addl2	#57, r5
b1:
	addl2	r7, r5
	moval	4(r11), r7
	bbsc	(r7)+, ^x100(r7), b2
	addl2	#49, r5
b2:
	bbc	@#^x8109, r5, b3
	addl2	#52, r5
b3:
	addl2	r7, r5
	addl2	2(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	moval	8(r11), r7
	bbcc	(r7)+, ^x100(r7), b4
	addl2	#53, r5
b4:
	bbsc	9(r11), r8, b5
	addl2	#29, r5
b5:
	addl2	r7, r5
	movl	r2, 9(r11)
	movl	#1, r7
	bbss	-4(r11)[r7], (r6), b6
	addl2	#20, r5
b6:
	addl2	3(r6), r5
	moval	8(r11), r7
	bbss	(r7)+, (r6), b7
	addl2	#5, r5
b7:
	addl2	r7, r5
	addl2	4(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	bbsc	4(r11), (r6), b8
	addl2	#40, r5
b8:
	bbs	@32(r11), (r6), b9
	addl2	#50, r5
b9:
	addl2	r7, r5
	calls	#0, sub1
	bbss	@36(r11), r5, b10
	addl2	#36, r5
b10:
	bbs	@#^x8109, r8, b11
	addl2	#56, r5
b11:
	addl2	7(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbsc	@#^x8109, r5, b12
	addl2	#44, r5
b12:
	bbs	@#^x8109, r8, b13
	addl2	#56, r5
b13:
	bbc	@36(r11), r5, b14
	addl2	#26, r5
b14:
	addl2	r7, r5
	addl2	7(r6), r5
	bbs	(r11), (r6), b15
	addl2	#40, r5
b15:
	mull2	#69069, r8
	incl	r8
	ashl	#-3, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	addl3	#1, r3, (r11)
	bbc	@#^x8109, r5, b16
	addl2	#45, r5
b16:
	bbc	@36(r11), (r6), b17
	addl2	#36, r5
b17:
	addl3	#1, r3, (r11)
	bbs	9(r11), r8, b18
	addl2	#25, r5
b18:
	bbss	22(r11), r5, b19
	addl2	#36, r5
b19:
	addl2	r7, r5
	mull2	#69069, r8
	incl	r8
	ashl	#-5, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	#1, r7
	bbss	-4(r11)[r7], (r6), b20
	addl2	#49, r5
b20:
	addl3	#1, r3, (r11)
	bbc	9(r11), r8, b21
	addl2	#32, r5
b21:
	addl2	r7, r5
	bbs	22(r11), r8, b22
	addl2	#18, r5
b22:
	bbss	9(r11), r5, b23
	addl2	#2, r5
b23:
	addl2	r7, r5
	addl2	1(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	addl3	#1, r3, (r11)
	moval	0(r11), r7
	bbc	(r7)+, -17(r6), b24
	addl2	#39, r5
b24:
	addl2	r7, r5
	bbc	@#^x8109, r5, b25
	addl2	#3, r5
b25:
	bbs	4(r11), -57(r6), b26
	addl2	#12, r5
b26:
	addl2	r7, r5
	movl	r2, 9(r11)
	bbcc	22(r11), r5, b27
	addl2	#34, r5
b27:
	mull2	#69069, r8
	incl	r8
	ashl	#-12, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbc	22(r11), r5, b28
	addl2	#59, r5
b28:
	addl2	r7, r5
	bbs	9(r11), (r6), b29
	addl2	#56, r5
b29:
	movl	r2, 9(r11)
	bbcs	@36(r11), (r6), b30
	addl2	#7, r5
b30:
	bbc	@#^x8109, r5, b31
	addl2	#16, r5
b31:
	addl2	1(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-13, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	moval	4(r11), r7
	bbs	-(r7), (r6), b32
	addl2	#36, r5
b32:
	bbss	@36(r11), r5, b33
	addl2	#54, r5
b33:
	movl	#1, r7
	bbcs	(r11)[r7], -58(r6), b34
	addl2	#11, r5
b34:
	addl2	2(r6), r5
	movl	r2, 9(r11)
	bbcs	@36(r11), r8, b35
	addl2	#35, r5
b35:
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	bbs	@#^x8104, @#^x9164, b36
	addl2	#59, r5
b36:
	addl3	#1, r3, (r11)
	moval	32(r11), r7
	bbc	@(r7)+, @#^x91ec, b37
	addl2	#29, r5
b37:
	calls	#0, sub0
	moval	4(r11), r7
	bbss	-(r7), (r6), b38
	addl2	#53, r5
b38:
	moval	8(r11), r7
	bbcc	(r7)+, ^x100(r7), b39
	addl2	#38, r5
b39:
	addl2	r7, r5
	mull2	#69069, r8
	incl	r8
	ashl	#-15, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbcs	@#^x8109, r5, b40
	addl2	#53, r5
b40:
	movl	r2, 9(r11)
	movl	#1, r7
	bbss	-4(r11)[r7], @#^x918c, b41
	addl2	#38, r5
b41:
	addl2	r7, r5
	movl	r2, 9(r11)
	addl3	#1, r3, (r11)
	bbss	@#^x8104, (r6), b42
	addl2	#51, r5
b42:
	addl2	r7, r5
	addl2	7(r6), r5
	addl3	#1, r3, (r11)
	bbc	@#^x8104, (r6), b43
	addl2	#44, r5
b43:
	addl2	r7, r5
	mull2	#69069, r8
	incl	r8
	ashl	#-5, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	moval	0(r11), r7
	bbc	(r7)+, 32(r6), b44
	addl2	#8, r5
b44:
	moval	32(r11), r7
	bbcs	@(r7)+, @#^x91fc, b45
	addl2	#49, r5
b45:
	addl2	r7, r5
	moval	4(r11), r7
	bbsc	-(r7), 42(r6), b46
	addl2	#41, r5
b46:
	movl	r2, 9(r11)
	bbc	9(r11), r5, b47
	addl2	#21, r5
b47:
	mull2	#69069, r8
	incl	r8
	ashl	#-15, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	addl3	#1, r3, (r11)
	bbcc	@32(r11), (r6), b48
	addl2	#12, r5
b48:
	moval	32(r11), r7
	bbcc	@(r7)+, ^x100(r7), b49
	addl2	#7, r5
b49:
	addl3	#1, r3, (r11)
	bbss	@#^x8104, (r6), b50
	addl2	#12, r5
b50:
	bbcc	@36(r11), (r6), b51
	addl2	#54, r5
b51:
	mull2	#69069, r8
	incl	r8
	ashl	#-8, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbcc	@#^x8109, r5, b52
	addl2	#24, r5
b52:
	addl2	3(r6), r5
	bbs	22(r11), r5, b53
	addl2	#24, r5
b53:
	bbc	22(r11), r8, b54
	addl2	#55, r5
b54:
	addl2	7(r6), r5
	movl	r2, 9(r11)
	bbss	9(r11), -49(r6), b55
	addl2	#48, r5
b55:
	addl2	r7, r5
	addl2	7(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-11, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbss	(r11), (r6), b56
	addl2	#8, r5
b56:
	addl2	r7, r5
	moval	8(r11), r7
	bbc	(r7)+, ^x100(r7), b57
	addl2	#53, r5
b57:
	addl2	r7, r5
	movl	#1, r7
	bbss	(r11)[r7], @#^x9196, b58
	addl2	#14, r5
b58:
	addl2	7(r6), r5
	addl3	#1, r3, (r11)
	bbc	@#^x8109, r5, b59
	addl2	#29, r5
b59:
	calls	#0, sub1
	mull2	#69069, r8
	incl	r8
	ashl	#-12, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbss	@36(r11), r5, b60
	addl2	#51, r5
b60:
	movl	r2, 9(r11)
	bbcs	@#^x8104, @#^x9184, b61
	addl2	#15, r5
b61:
	bbs	22(r11), r8, b62
	addl2	#21, r5
b62:
	bbss	4(r11), 22(r6), b63
	addl2	#50, r5
b63:
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbsc	@#^x8109, r5, b64
	addl2	#38, r5
b64:
	addl2	r7, r5
	moval	4(r11), r7
	bbss	-(r7), @#^x91bf, b65
	addl2	#14, r5
b65:
	movl	#1, r7
	bbss	-4(r11)[r7], 40(r6), b66
	addl2	#47, r5
b66:
	movl	r2, 9(r11)
	bbc	(r11), (r6), b67
	addl2	#58, r5
b67:
	addl2	r7, r5
	addl2	7(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	addl3	#1, r3, (r11)
	bbc	9(r11), (r6), b68
	addl2	#22, r5
b68:
	addl2	1(r6), r5
	calls	#0, sub1
	bbs	9(r11), (r6), b69
	addl2	#42, r5
b69:
	bbss	9(r11), 55(r6), b70
	addl2	#29, r5
b70:
	addl2	r7, r5
	addl3	#1, r3, (r11)
	bbcs	@#^x8109, r5, b71
	addl2	#32, r5
b71:
	mull2	#69069, r8
	incl	r8
	ashl	#-12, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbc	@#^x8109, r5, b72
	addl2	#45, r5
b72:
	addl2	3(r6), r5
	addl3	#1, r3, (r11)
	bbss	@36(r11), r5, b73
	addl2	#6, r5
b73:
	bbc	4(r11), 48(r6), b74
	addl2	#35, r5
b74:
	addl2	r7, r5
	bbss	@#^x8109, r5, b75
	addl2	#51, r5
b75:
	addl2	4(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	moval	0(r11), r7
	bbcc	(r7)+, (r6), b76
	addl2	#19, r5
b76:
	bbs	22(r11), r5, b77
	addl2	#43, r5
b77:
	addl2	r7, r5
	movl	r2, 9(r11)
	bbsc	@#^x8109, r8, b78
	addl2	#5, r5
b78:
	addl2	r7, r5
	bbc	4(r11), (r6), b79
	addl2	#22, r5
b79:
	addl2	r7, r5
	mull2	#69069, r8
	incl	r8
	ashl	#-6, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	#1, r7
	bbc	(r11)[r7], -43(r6), b80
	addl2	#41, r5
b80:
	bbcs	@32(r11), (r6), b81
	addl2	#46, r5
b81:
	bbs	@#^x8104, (r6), b82
	addl2	#9, r5
b82:
	addl3	#1, r3, (r11)
	bbss	@36(r11), (r6), b83
	addl2	#8, r5
b83:
	addl2	r7, r5
	mull2	#69069, r8
	incl	r8
	ashl	#-5, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	movl	#1, r7
	bbcs	(r11)[r7], @#^x917c, b84
	addl2	#51, r5
b84:
	addl2	r7, r5
	bbcc	@#^x8104, (r6), b85
	addl2	#4, r5
b85:
	bbc	@#^x8109, r5, b86
	addl2	#17, r5
b86:
	bbcs	(r11), (r6), b87
	addl2	#46, r5
b87:
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	#1, r7
	bbss	-4(r11)[r7], @#^x915f, b88
	addl2	#46, r5
b88:
	addl2	r7, r5
	movl	r2, 9(r11)
	bbs	@#^x8109, r5, b89
	addl2	#27, r5
b89:
	bbss	9(r11), @#^x9171, b90
	addl2	#35, r5
b90:
	addl2	6(r6), r5
	bbcs	9(r11), (r6), b91
	addl2	#34, r5
b91:
	mull2	#69069, r8
	incl	r8
	ashl	#-13, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	#1, r7
	bbsc	(r11)[r7], (r6), b92
	addl2	#2, r5
b92:
	addl2	1(r6), r5
	movl	r2, 9(r11)
	bbcs	9(r11), (r6), b93
	addl2	#49, r5
b93:
	addl2	7(r6), r5
	bbcs	@32(r11), @#^x918c, b94
	addl2	#37, r5
b94:
	addl2	r7, r5
	movl	r2, 9(r11)
	bbss	@32(r11), @#^x912d, b95
	addl2	#7, r5
b95:
	mull2	#69069, r8
	incl	r8
	ashl	#-12, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbsc	@36(r11), r5, b96
	addl2	#25, r5
b96:
	addl2	r7, r5
	movl	r2, 9(r11)
	bbcc	@#^x8104, (r6), b97
	addl2	#14, r5
b97:
	bbc	@36(r11), r8, b98
	addl2	#8, r5
b98:
	addl2	r7, r5
	bbss	@#^x8104, (r6), b99
	addl2	#27, r5
b99:
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	bbs	9(r11), (r6), b100
	addl2	#26, r5
b100:
	moval	4(r11), r7
	bbs	-(r7), @#^x9153, b101
	addl2	#33, r5
b101:
	movl	r2, 9(r11)
	addl3	#1, r3, (r11)
	moval	32(r11), r7
	bbs	@(r7)+, @#^x91f4, b102
	addl2	#47, r5
b102:
	addl2	r7, r5
	bbc	@36(r11), 21(r6), b103
	addl2	#33, r5
b103:
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbs	(r11), (r6), b104
	addl2	#42, r5
b104:
	addl2	r7, r5
	bbc	@#^x8109, r5, b105
	addl2	#28, r5
b105:
	bbs	22(r11), r5, b106
	addl2	#40, r5
b106:
	calls	#0, sub1
	bbcc	@#^x8109, r5, b107
	addl2	#43, r5
b107:
	addl2	3(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-10, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbc	@32(r11), 44(r6), b108
	addl2	#4, r5
b108:
	addl2	5(r6), r5
	moval	8(r11), r7
	bbsc	(r7)+, ^x100(r7), b109
	addl2	#39, r5
b109:
	movl	r2, 9(r11)
	bbcs	(r11), -45(r6), b110
	addl2	#7, r5
b110:
	bbs	(r11), @#^x9170, b111
	addl2	#24, r5
b111:
	mull2	#69069, r8
	incl	r8
	ashl	#-14, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbs	9(r11), r8, b112
	addl2	#49, r5
b112:
	bbss	9(r11), r5, b113
	addl2	#29, r5
b113:
	bbss	22(r11), r8, b114
	addl2	#1, r5
b114:
	moval	32(r11), r7
	bbs	@(r7)+, @#^x9155, b115
	addl2	#27, r5
b115:
	mull2	#69069, r8
	incl	r8
	ashl	#-10, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	#1, r7
	bbcc	-4(r11)[r7], (r6), b116
	addl2	#27, r5
b116:
	addl2	r7, r5
	movl	#1, r7
	bbs	-4(r11)[r7], (r6), b117
	addl2	#46, r5
b117:
	addl2	2(r6), r5
	calls	#0, sub0
	movl	r2, 9(r11)
	bbcc	@36(r11), @#^x91c2, b118
	addl2	#19, r5
b118:
	calls	#0, sub0
	bbcs	9(r11), r5, b119
	addl2	#10, r5
b119:
	calls	#0, sub1
	mull2	#69069, r8
	incl	r8
	ashl	#-13, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbcs	@#^x8109, r5, b120
	addl2	#5, r5
b120:
	moval	4(r11), r7
	bbs	(r7)+, -2(r6), b121
	addl2	#54, r5
b121:
	bbcc	@#^x8109, r5, b122
	addl2	#28, r5
b122:
	movl	r2, 9(r11)
	bbc	9(r11), (r6), b123
	addl2	#9, r5
b123:
	addl2	r7, r5
	mull2	#69069, r8
	incl	r8
	ashl	#-5, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	addl3	#1, r3, (r11)
	moval	8(r11), r7
	bbss	(r7)+, ^x100(r7), b124
	addl2	#55, r5
b124:
	addl2	5(r6), r5
	bbsc	9(r11), r8, b125
	addl2	#10, r5
b125:
	bbc	@#^x8109, r5, b126
	addl2	#29, r5
b126:
	calls	#0, sub0
	movl	r2, 9(r11)
	moval	4(r11), r7
	bbcc	-(r7), (r6), b127
	addl2	#8, r5
b127:
	addl2	0(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-14, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbc	9(r11), (r6), b128
	addl2	#34, r5
b128:
	addl2	r7, r5
	bbc	9(r11), r5, b129
	addl2	#3, r5
b129:
	bbsc	@32(r11), @#^x9147, b130
	addl2	#23, r5
b130:
	calls	#0, sub0
	movl	r2, 9(r11)
	addl3	#1, r3, (r11)
	moval	4(r11), r7
	bbsc	(r7)+, @#^x917f, b131
	addl2	#32, r5
b131:
	mull2	#69069, r8
	incl	r8
	ashl	#-10, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	bbcs	22(r11), r5, b132
	addl2	#27, r5
b132:
	addl2	r7, r5
	bbs	@#^x8109, r5, b133
	addl2	#44, r5
b133:
	movl	#1, r7
	bbs	(r11)[r7], (r6), b134
	addl2	#5, r5
b134:
	addl2	r7, r5
	bbss	4(r11), @#^x910f, b135
	addl2	#15, r5
b135:
	addl2	r7, r5
	mull2	#69069, r8
	incl	r8
	ashl	#-10, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	bbss	@36(r11), r8, b136
	addl2	#58, r5
b136:
	bbcc	4(r11), -29(r6), b137
	addl2	#22, r5
b137:
	addl2	r7, r5
	movl	r2, 9(r11)
	bbsc	22(r11), r8, b138
	addl2	#1, r5
b138:
	moval	0(r11), r7
	bbs	(r7)+, @#^x9185, b139
	addl2	#16, r5
b139:
	addl2	r7, r5
	mull2	#69069, r8
	incl	r8
	ashl	#-10, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	addl3	#1, r3, (r11)
	bbcc	22(r11), r5, b140
	addl2	#18, r5
b140:
	addl2	r7, r5
	moval	4(r11), r7
	bbsc	-(r7), -32(r6), b141
	addl2	#12, r5
b141:
	addl2	r7, r5
	movl	#1, r7
	bbs	-4(r11)[r7], (r6), b142
	addl2	#16, r5
b142:
	bbss	@#^x8104, (r6), b143
	addl2	#10, r5
b143:
	addl2	r7, r5
	calls	#0, sub0
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	bbc	@32(r11), 43(r6), b144
	addl2	#32, r5
b144:
	bbcc	@#^x8104, -58(r6), b145
	addl2	#29, r5
b145:
	addl2	r7, r5
	bbsc	9(r11), r5, b146
	addl2	#42, r5
b146:
	calls	#0, sub0
	movl	#1, r7
	bbcs	(r11)[r7], (r6), b147
	addl2	#55, r5
b147:
	addl2	r7, r5
	mull2	#69069, r8
	incl	r8
	ashl	#-15, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r3, (r11)
	movl	r4, 4(r11)
	movl	r2, 9(r11)
	movl	r2, 22(r11)
	moval	(r11), 32(r11)
	moval	9(r11), 36(r11)
	movl	r2, 9(r11)
	bbs	@32(r11), (r6), b148
	addl2	#13, r5
b148:
	addl2	r7, r5
	movl	r2, 9(r11)
	movl	#1, r7
	bbs	(r11)[r7], @#^x915e, b149
	addl2	#59, r5
b149:
	addl2	0(r6), r5
	movl	r5, @#^xA800
	decl	@#^x8000
	bleq	fin
	brw	loop
fin:	halt
sub0:	.word	4
	clrl	r2
	bbs	4(r11), (r6), e1
	incl	r5
e1:	ret
sub1:	.word	0
	ret
