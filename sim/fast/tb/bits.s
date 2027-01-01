; BBSS, BBCS, BBSC, BBCC: bits in registers and memory, the position a literal, in a
; register, negative or far, two in a row on one byte, read back and stored just before,
; neighbours of the byte kept; the branch taken and not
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
	ashl	#-10, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbsc	r2, @#^x9103, b0
	addl2	#58, r5
b0:
	movb	r8, 1(r6)
	bbcs	r4, -3(r6), b1
	addl2	#9, r5
b1:
	bbss	#37, (r6), b2
	addl2	#59, r5
	incl	r7
b2:
	addl2	0(r6), r5
	bbss	#37, (r6), c2
	incl	r5
c2:
	movw	r8, 1(r6)
	bbcc	#31, r5, b3
	addl2	#39, r5
	incl	r7
b3:
	bbcs	#31, r5, c3
	incl	r5
c3:
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbss	#5, r8, b4
	addl2	#59, r5
	incl	r7
b4:
	addl2	3(r6), r5
	blss	d4
	incl	r5
d4:
	bbcs	#5, -54(r6), b5
	addl2	#48, r5
b5:
	bbcc	#5, -54(r6), c5
	incl	r5
c5:
	bbss	r2, r8, b6
	addl2	#34, r5
b6:
	bbsc	r2, r8, c6
	incl	r5
c6:
	bbsc	r3, -34(r6), b7
	addl2	#37, r5
b7:
	blss	d7
	incl	r5
d7:
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcc	r2, r8, b8
	addl2	#6, r5
b8:
	addl2	0(r6), r5
	bbcc	r2, r8, c8
	incl	r5
c8:
	bbcs	r4, (r6), b9
	addl2	#7, r5
b9:
	bbsc	#21, (r6), b10
	addl2	#52, r5
	incl	r7
b10:
	bbss	#28, r5, b11
	addl2	#19, r5
b11:
	mull2	#69069, r8
	incl	r8
	ashl	#-11, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbss	r2, r8, b12
	addl2	#5, r5
b12:
	addl2	6(r6), r5
	movb	r8, 4(r6)
	bbsc	r4, @#^x91fd, b13
	addl2	#34, r5
	incl	r7
b13:
	bbss	r2, (r6), b14
	addl2	#35, r5
b14:
	addl2	7(r6), r5
	bbss	#27, r8, b15
	addl2	#34, r5
b15:
	bbsc	#27, r8, c15
	incl	r5
c15:
	blss	d15
	incl	r5
d15:
	mull2	#69069, r8
	incl	r8
	ashl	#-6, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r8, 0(r6)
	bbss	r2, (r6), b16
	addl2	#44, r5
b16:
	bbcc	r2, (r6), b17
	addl2	#27, r5
b17:
	addl2	0(r6), r5
	bbsc	#30, r8, b18
	addl2	#2, r5
b18:
	addl2	1(r6), r5
	blss	d18
	incl	r5
d18:
	movl	r6, 4(r11)
	bbcs	r3, @4(r11), b19
	addl2	#54, r5
	incl	r7
b19:
	mull2	#69069, r8
	incl	r8
	ashl	#-5, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movb	r8, 1(r6)
	bbcs	#6, r5, b20
	addl2	#24, r5
	incl	r7
b20:
	addl2	3(r6), r5
	movw	r8, 0(r6)
	bbsc	r2, r7, b21
	addl2	#7, r5
b21:
	bbcs	r2, r5, b22
	addl2	#9, r5
b22:
	bbss	r3, (r6), b23
	addl2	#16, r5
b23:
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbss	#35, 29(r6)[r2], b24
	addl2	#12, r5
b24:
	addl2	1(r6), r5
	bbss	#35, 29(r6)[r2], c24
	incl	r5
c24:
	bbcs	r4, (r6), b25
	addl2	#39, r5
b25:
	bbsc	#9, -58(r6), b26
	addl2	#21, r5
b26:
	movw	r8, 0(r6)
	bbcs	#4, r5, b27
	addl2	#6, r5
	incl	r7
b27:
	addl2	1(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcc	r3, @#^x9145, b28
	addl2	#18, r5
	incl	r7
b28:
	bbcs	r4, @#^x9104, b29
	addl2	#2, r5
	incl	r7
b29:
	movl	r6, 4(r11)
	movl	r8, 7(r6)
	bbss	r3, @4(r11), b30
	addl2	#31, r5
b30:
	addl2	5(r6), r5
	bbsc	r3, @4(r11), c30
	incl	r5
c30:
	bbsc	#22, r5, b31
	addl2	#35, r5
b31:
	bbcs	#22, r5, c31
	incl	r5
c31:
	mull2	#69069, r8
	incl	r8
	ashl	#-14, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r8, 0(r6)
	bbcc	#27, 36(r6)[r2], b32
	addl2	#50, r5
b32:
	bbcc	#27, 36(r6)[r2], c32
	incl	r5
c32:
	bbcs	#12, (r6), b33
	addl2	#17, r5
b33:
	bbsc	#28, -38(r6), b34
	addl2	#22, r5
	incl	r7
b34:
	addl2	4(r6), r5
	blss	d34
	incl	r5
d34:
	movb	r8, 3(r6)
	bbcs	r3, @#^x9115, b35
	addl2	#41, r5
b35:
	mull2	#69069, r8
	incl	r8
	ashl	#-15, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movw	r8, 2(r6)
	bbcs	r3, -56(r6), b36
	addl2	#54, r5
b36:
	bbcc	r3, -56(r6), c36
	incl	r5
c36:
	bbsc	r2, r5, b37
	addl2	#48, r5
	incl	r7
b37:
	bbss	r2, r7, b38
	addl2	#8, r5
	incl	r7
b38:
	addl2	0(r6), r5
	bbcc	r2, r7, c38
	incl	r5
c38:
	movb	r8, 1(r6)
	bbsc	#41, (r6), b39
	addl2	#4, r5
	incl	r7
b39:
	addl2	7(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-14, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r8, 2(r6)
	bbss	r4, -8(r6), b40
	addl2	#33, r5
b40:
	bbcc	r2, @#^x91a0, b41
	addl2	#19, r5
b41:
	movw	r8, 5(r6)
	bbsc	#14, r7, b42
	addl2	#5, r5
b42:
	bbss	#20, r7, b43
	addl2	#20, r5
b43:
	mull2	#69069, r8
	incl	r8
	ashl	#-10, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbss	#15, r7, b44
	addl2	#34, r5
	incl	r7
b44:
	movl	r8, 6(r6)
	bbsc	#23, @#^x9125, b45
	addl2	#57, r5
	incl	r7
b45:
	bbsc	r4, (r6), b46
	addl2	#41, r5
b46:
	bbsc	r4, (r6), c46
	incl	r5
c46:
	blss	d46
	incl	r5
d46:
	bbcs	#62, 34(r6)[r2], b47
	addl2	#37, r5
b47:
	mull2	#69069, r8
	incl	r8
	ashl	#-12, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	r3, (r6), b48
	addl2	#50, r5
b48:
	bbsc	r3, (r6), c48
	incl	r5
c48:
	bbcc	r2, r5, b49
	addl2	#21, r5
b49:
	addl2	1(r6), r5
	movw	r8, 6(r6)
	bbcc	r3, (r6), b50
	addl2	#29, r5
b50:
	bbss	r3, (r6), c50
	incl	r5
c50:
	bbsc	#0, r7, b51
	addl2	#50, r5
	incl	r7
b51:
	bbss	#0, r7, c51
	incl	r5
c51:
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	#16, r8, b52
	addl2	#15, r5
	incl	r7
b52:
	bbcs	#52, 31(r6), b53
	addl2	#6, r5
	incl	r7
b53:
	bbcc	#8, r7, b54
	addl2	#39, r5
	incl	r7
b54:
	bbcs	r2, r8, b55
	addl2	#16, r5
b55:
	bbss	r2, r8, c55
	incl	r5
c55:
	blss	d55
	incl	r5
d55:
	mull2	#69069, r8
	incl	r8
	ashl	#-12, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbsc	#28, (r6), b56
	addl2	#17, r5
b56:
	bbcs	r2, r5, b57
	addl2	#8, r5
	incl	r7
b57:
	blss	d57
	incl	r5
d57:
	bbss	r4, 56(r6), b58
	addl2	#46, r5
b58:
	bbcs	r2, r7, b59
	addl2	#17, r5
	incl	r7
b59:
	bbsc	r2, r7, c59
	incl	r5
c59:
	mull2	#69069, r8
	incl	r8
	ashl	#-3, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcc	r2, r7, b60
	addl2	#55, r5
b60:
	bbsc	r2, r7, c60
	incl	r5
c60:
	bbss	r2, (r6), b61
	addl2	#2, r5
b61:
	bbcs	r2, (r6), c61
	incl	r5
c61:
	bbsc	r4, -51(r6), b62
	addl2	#33, r5
	incl	r7
b62:
	addl2	3(r6), r5
	bbsc	r4, @#^x9132, b63
	addl2	#17, r5
	incl	r7
b63:
	addl2	1(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-14, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movb	r8, 6(r6)
	bbsc	#15, r5, b64
	addl2	#1, r5
b64:
	bbcs	#15, r5, c64
	incl	r5
c64:
	bbcc	r4, (r6), b65
	addl2	#15, r5
	incl	r7
b65:
	bbcc	r2, r7, b66
	addl2	#28, r5
b66:
	addl2	7(r6), r5
	bbsc	#4, r7, b67
	addl2	#17, r5
	incl	r7
b67:
	addl2	6(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcc	r2, r8, b68
	addl2	#13, r5
	incl	r7
b68:
	addl2	0(r6), r5
	bbcc	r3, (r6), b69
	addl2	#12, r5
b69:
	movw	r8, 1(r6)
	bbcc	r2, (r6), b70
	addl2	#21, r5
	incl	r7
b70:
	blss	d70
	incl	r5
d70:
	movw	r8, 6(r6)
	bbsc	#31, 10(r6)[r2], b71
	addl2	#26, r5
b71:
	mull2	#69069, r8
	incl	r8
	ashl	#-14, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcc	#2, (r6), b72
	addl2	#23, r5
b72:
	bbcc	#2, (r6), c72
	incl	r5
c72:
	bbcs	r3, 55(r6), b73
	addl2	#54, r5
b73:
	blss	d73
	incl	r5
d73:
	bbsc	#59, 12(r6), b74
	addl2	#21, r5
b74:
	bbss	#28, r7, b75
	addl2	#58, r5
	incl	r7
b75:
	mull2	#69069, r8
	incl	r8
	ashl	#-13, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movb	r8, 2(r6)
	bbsc	r2, r5, b76
	addl2	#58, r5
	incl	r7
b76:
	bbcc	r2, (r6), b77
	addl2	#47, r5
b77:
	movb	r8, 0(r6)
	bbsc	r2, r8, b78
	addl2	#21, r5
b78:
	blss	d78
	incl	r5
d78:
	bbcs	#19, r5, b79
	addl2	#48, r5
	incl	r7
b79:
	mull2	#69069, r8
	incl	r8
	ashl	#-8, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbss	#49, @#^x914b, b80
	addl2	#35, r5
	incl	r7
b80:
	bbss	#6, r8, b81
	addl2	#22, r5
	incl	r7
b81:
	addl2	2(r6), r5
	movb	r8, 7(r6)
	bbcs	#33, (r6), b82
	addl2	#6, r5
b82:
	addl2	3(r6), r5
	bbss	#36, (r6), b83
	addl2	#21, r5
b83:
	blss	d83
	incl	r5
d83:
	mull2	#69069, r8
	incl	r8
	ashl	#-3, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r8, 2(r6)
	bbss	r3, (r6), b84
	addl2	#5, r5
b84:
	bbss	r3, (r6), c84
	incl	r5
c84:
	bbcc	#0, r5, b85
	addl2	#20, r5
b85:
	movl	r6, 4(r11)
	bbss	r3, @4(r11), b86
	addl2	#22, r5
b86:
	bbcs	#31, r7, b87
	addl2	#38, r5
	incl	r7
b87:
	bbcc	#31, r7, c87
	incl	r5
c87:
	blss	d87
	incl	r5
d87:
	mull2	#69069, r8
	incl	r8
	ashl	#-11, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movb	r8, 3(r6)
	bbcc	#1, r7, b88
	addl2	#33, r5
b88:
	bbsc	#20, r8, b89
	addl2	#10, r5
	incl	r7
b89:
	bbcc	#20, r8, c89
	incl	r5
c89:
	bbcc	r4, (r6), b90
	addl2	#23, r5
b90:
	bbcc	r3, 52(r6), b91
	addl2	#47, r5
b91:
	addl2	2(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-14, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	#18, (r6), b92
	addl2	#28, r5
	incl	r7
b92:
	addl2	6(r6), r5
	movl	r8, 7(r6)
	bbcs	r4, (r6), b93
	addl2	#3, r5
	incl	r7
b93:
	movb	r8, 5(r6)
	bbss	r3, @#^x91cd, b94
	addl2	#50, r5
	incl	r7
b94:
	bbsc	#15, 22(r6)[r2], b95
	addl2	#33, r5
b95:
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r6, 4(r11)
	bbcs	r4, @4(r11), b96
	addl2	#22, r5
	incl	r7
b96:
	bbcs	#58, 2(r6)[r2], b97
	addl2	#37, r5
b97:
	bbss	#58, 2(r6)[r2], c97
	incl	r5
c97:
	movl	r8, 7(r6)
	bbss	r3, (r6), b98
	addl2	#30, r5
b98:
	addl2	3(r6), r5
	movl	r8, 5(r6)
	bbcc	r3, (r6), b99
	addl2	#55, r5
b99:
	mull2	#69069, r8
	incl	r8
	ashl	#-11, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcc	r3, @#^x912d, b100
	addl2	#29, r5
	incl	r7
b100:
	addl2	2(r6), r5
	bbsc	r2, (r6), b101
	addl2	#16, r5
b101:
	blss	d101
	incl	r5
d101:
	bbss	r2, r5, b102
	addl2	#48, r5
b102:
	bbcs	r3, (r6), b103
	addl2	#29, r5
	incl	r7
b103:
	addl2	7(r6), r5
	bbsc	r3, (r6), c103
	incl	r5
c103:
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	#16, r7, b104
	addl2	#52, r5
b104:
	addl2	7(r6), r5
	bbss	r3, (r6), b105
	addl2	#20, r5
b105:
	bbcc	r3, (r6), c105
	incl	r5
c105:
	blss	d105
	incl	r5
d105:
	bbcc	r2, r5, b106
	addl2	#57, r5
b106:
	blss	d106
	incl	r5
d106:
	bbcs	r4, 26(r6), b107
	addl2	#46, r5
b107:
	mull2	#69069, r8
	incl	r8
	ashl	#-13, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	#18, r7, b108
	addl2	#26, r5
b108:
	addl2	3(r6), r5
	bbcc	#18, r7, c108
	incl	r5
c108:
	bbss	#5, @#^x9153, b109
	addl2	#34, r5
b109:
	addl2	0(r6), r5
	movl	r8, 2(r6)
	bbss	r2, @#^x918b, b110
	addl2	#51, r5
b110:
	movb	r8, 1(r6)
	bbcc	#28, @#^x915e, b111
	addl2	#36, r5
b111:
	mull2	#69069, r8
	incl	r8
	ashl	#-12, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	#22, 23(r6)[r2], b112
	addl2	#48, r5
b112:
	movb	r8, 1(r6)
	bbsc	#25, 30(r6)[r2], b113
	addl2	#27, r5
b113:
	bbcc	#7, r5, b114
	addl2	#31, r5
	incl	r7
b114:
	addl2	5(r6), r5
	bbcc	r3, (r6), b115
	addl2	#12, r5
b115:
	mull2	#69069, r8
	incl	r8
	ashl	#-5, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r6, 4(r11)
	bbcs	r4, @4(r11), b116
	addl2	#45, r5
	incl	r7
b116:
	addl2	5(r6), r5
	bbsc	r4, 2(r6), b117
	addl2	#10, r5
b117:
	bbsc	r4, 2(r6), c117
	incl	r5
c117:
	bbss	r3, (r6), b118
	addl2	#15, r5
b118:
	bbcc	r3, (r6), c118
	incl	r5
c118:
	bbcc	r4, (r6), b119
	addl2	#11, r5
	incl	r7
b119:
	mull2	#69069, r8
	incl	r8
	ashl	#-15, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	#22, -35(r6), b120
	addl2	#37, r5
	incl	r7
b120:
	bbcc	#22, -35(r6), c120
	incl	r5
c120:
	bbsc	r2, 59(r6), b121
	addl2	#15, r5
	incl	r7
b121:
	addl2	5(r6), r5
	bbsc	r4, @#^x9146, b122
	addl2	#2, r5
	incl	r7
b122:
	bbcs	#25, @#^x9188, b123
	addl2	#42, r5
b123:
	addl2	0(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-11, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movw	r8, 3(r6)
	bbcs	#13, r8, b124
	addl2	#26, r5
b124:
	addl2	4(r6), r5
	bbss	#11, @#^x91a0, b125
	addl2	#42, r5
	incl	r7
b125:
	bbss	r4, (r6), b126
	addl2	#49, r5
	incl	r7
b126:
	bbcc	r4, (r6), b127
	addl2	#20, r5
	incl	r7
b127:
	mull2	#69069, r8
	incl	r8
	ashl	#-11, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movl	r8, 7(r6)
	bbsc	r2, @#^x91cf, b128
	addl2	#46, r5
b128:
	bbss	r4, @#^x9150, b129
	addl2	#45, r5
b129:
	bbsc	r4, @#^x9150, c129
	incl	r5
c129:
	bbsc	r3, 11(r6), b130
	addl2	#13, r5
b130:
	bbss	r2, r7, b131
	addl2	#11, r5
b131:
	mull2	#69069, r8
	incl	r8
	ashl	#-14, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbss	r2, r5, b132
	addl2	#47, r5
b132:
	blss	d132
	incl	r5
d132:
	bbsc	#27, r8, b133
	addl2	#9, r5
b133:
	bbcc	r3, -25(r6), b134
	addl2	#26, r5
	incl	r7
b134:
	movw	r8, 2(r6)
	bbsc	#62, (r6), b135
	addl2	#15, r5
b135:
	mull2	#69069, r8
	incl	r8
	ashl	#-7, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbss	#28, (r6), b136
	addl2	#20, r5
b136:
	blss	d136
	incl	r5
d136:
	bbcc	#56, 38(r6)[r2], b137
	addl2	#25, r5
b137:
	bbsc	r4, (r6), b138
	addl2	#31, r5
b138:
	addl2	0(r6), r5
	bbcs	r4, (r6), c138
	incl	r5
c138:
	bbsc	r2, (r6), b139
	addl2	#30, r5
	incl	r7
b139:
	addl2	2(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbss	#36, 31(r6)[r2], b140
	addl2	#55, r5
b140:
	addl2	7(r6), r5
	bbcs	#36, 31(r6)[r2], c140
	incl	r5
c140:
	movw	r8, 2(r6)
	bbsc	#59, @#^x910a, b141
	addl2	#59, r5
	incl	r7
b141:
	bbcs	#14, r5, b142
	addl2	#19, r5
b142:
	bbss	#14, r5, c142
	incl	r5
c142:
	bbcc	#36, (r6), b143
	addl2	#35, r5
b143:
	mull2	#69069, r8
	incl	r8
	ashl	#-5, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	r3, (r6), b144
	addl2	#23, r5
b144:
	bbss	r4, (r6), b145
	addl2	#49, r5
b145:
	addl2	7(r6), r5
	bbcs	r2, -27(r6), b146
	addl2	#54, r5
b146:
	bbss	r4, (r6), b147
	addl2	#45, r5
b147:
	bbsc	r4, (r6), c147
	incl	r5
c147:
	mull2	#69069, r8
	incl	r8
	ashl	#-15, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcc	r4, (r6), b148
	addl2	#29, r5
b148:
	bbss	r4, (r6), c148
	incl	r5
c148:
	bbcs	r2, r7, b149
	addl2	#38, r5
b149:
	addl2	5(r6), r5
	bbcc	r2, 3(r6), b150
	addl2	#48, r5
b150:
	addl2	5(r6), r5
	blss	d150
	incl	r5
d150:
	bbcc	r2, @#^x9139, b151
	addl2	#46, r5
b151:
	bbcs	r2, @#^x9139, c151
	incl	r5
c151:
	mull2	#69069, r8
	incl	r8
	ashl	#-8, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbsc	#38, 25(r6)[r2], b152
	addl2	#44, r5
b152:
	addl2	5(r6), r5
	bbcc	#38, 25(r6)[r2], c152
	incl	r5
c152:
	bbss	#2, r5, b153
	addl2	#17, r5
b153:
	bbsc	r3, (r6), b154
	addl2	#37, r5
b154:
	bbss	#3, r7, b155
	addl2	#40, r5
b155:
	mull2	#69069, r8
	incl	r8
	ashl	#-8, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	#11, (r6), b156
	addl2	#4, r5
b156:
	addl2	3(r6), r5
	bbss	#18, r8, b157
	addl2	#47, r5
b157:
	bbcs	#16, r8, b158
	addl2	#1, r5
b158:
	addl2	6(r6), r5
	bbss	#16, r8, c158
	incl	r5
c158:
	bbcc	#48, @#^x91bb, b159
	addl2	#24, r5
b159:
	mull2	#69069, r8
	incl	r8
	ashl	#-15, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbsc	r3, @#^x913a, b160
	addl2	#52, r5
b160:
	addl2	7(r6), r5
	bbcs	r3, (r6), b161
	addl2	#2, r5
b161:
	bbcc	r3, (r6), c161
	incl	r5
c161:
	movb	r8, 3(r6)
	bbcs	#31, 19(r6)[r2], b162
	addl2	#34, r5
	incl	r7
b162:
	bbcc	r4, (r6), b163
	addl2	#52, r5
b163:
	mull2	#69069, r8
	incl	r8
	ashl	#-5, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbss	r2, (r6), b164
	addl2	#28, r5
b164:
	addl2	6(r6), r5
	movw	r8, 1(r6)
	bbcc	r3, (r6), b165
	addl2	#48, r5
	incl	r7
b165:
	bbcc	r3, (r6), c165
	incl	r5
c165:
	bbcs	#36, -38(r6), b166
	addl2	#42, r5
	incl	r7
b166:
	bbsc	#36, -38(r6), c166
	incl	r5
c166:
	bbcc	#10, r5, b167
	addl2	#20, r5
b167:
	mull2	#69069, r8
	incl	r8
	ashl	#-3, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movw	r8, 4(r6)
	bbcc	r2, r7, b168
	addl2	#23, r5
	incl	r7
b168:
	bbcc	#36, -10(r6), b169
	addl2	#21, r5
b169:
	addl2	0(r6), r5
	bbcc	#25, r7, b170
	addl2	#40, r5
b170:
	bbss	#25, r7, c170
	incl	r5
c170:
	bbcs	r4, (r6), b171
	addl2	#56, r5
b171:
	mull2	#69069, r8
	incl	r8
	ashl	#-11, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbsc	r2, r8, b172
	addl2	#3, r5
	incl	r7
b172:
	movl	r6, 4(r11)
	movl	r8, 1(r6)
	bbcs	r2, @4(r11), b173
	addl2	#51, r5
	incl	r7
b173:
	movl	r6, 4(r11)
	bbsc	r4, @4(r11), b174
	addl2	#49, r5
b174:
	bbcs	#28, r8, b175
	addl2	#56, r5
	incl	r7
b175:
	addl2	3(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-6, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcc	r2, r7, b176
	addl2	#36, r5
	incl	r7
b176:
	addl2	0(r6), r5
	bbss	r3, (r6), b177
	addl2	#34, r5
b177:
	bbcc	#14, r7, b178
	addl2	#45, r5
	incl	r7
b178:
	bbcc	#14, r7, c178
	incl	r5
c178:
	bbcc	#4, r7, b179
	addl2	#38, r5
b179:
	mull2	#69069, r8
	incl	r8
	ashl	#-8, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	#9, r8, b180
	addl2	#7, r5
b180:
	addl2	1(r6), r5
	bbss	#9, r8, c180
	incl	r5
c180:
	bbcs	#36, 4(r6)[r2], b181
	addl2	#26, r5
b181:
	bbsc	#11, @#^x9177, b182
	addl2	#5, r5
b182:
	bbcs	#12, -6(r6), b183
	addl2	#39, r5
b183:
	bbsc	#12, -6(r6), c183
	incl	r5
c183:
	mull2	#69069, r8
	incl	r8
	ashl	#-11, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbss	r4, -1(r6), b184
	addl2	#46, r5
b184:
	bbcc	r4, -1(r6), c184
	incl	r5
c184:
	blss	d184
	incl	r5
d184:
	bbsc	r2, r5, b185
	addl2	#19, r5
	incl	r7
b185:
	bbcs	#48, (r6), b186
	addl2	#12, r5
b186:
	bbcs	#48, (r6), c186
	incl	r5
c186:
	movl	r8, 6(r6)
	bbcs	r3, @#^x9132, b187
	addl2	#55, r5
b187:
	addl2	1(r6), r5
	mull2	#69069, r8
	incl	r8
	ashl	#-4, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcc	r2, @#^x91a4, b188
	addl2	#49, r5
b188:
	addl2	4(r6), r5
	bbsc	r4, @#^x9140, b189
	addl2	#19, r5
b189:
	movl	r8, 4(r6)
	bbcs	r3, 56(r6), b190
	addl2	#15, r5
b190:
	bbsc	#17, 7(r6)[r2], b191
	addl2	#15, r5
b191:
	bbcc	#17, 7(r6)[r2], c191
	incl	r5
c191:
	mull2	#69069, r8
	incl	r8
	ashl	#-5, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	bbcs	r4, (r6), b192
	addl2	#43, r5
b192:
	bbss	#17, r8, b193
	addl2	#29, r5
	incl	r7
b193:
	addl2	4(r6), r5
	bbss	#17, r8, c193
	incl	r5
c193:
	movb	r8, 4(r6)
	bbcc	r3, 24(r6), b194
	addl2	#3, r5
	incl	r7
b194:
	movl	r8, 1(r6)
	bbcs	#35, (r6), b195
	addl2	#48, r5
	incl	r7
b195:
	mull2	#69069, r8
	incl	r8
	ashl	#-8, r8, r9
	bicl3	#^xFFFFFF00, r9, r3
	bicl3	#^xFFFFFFE0, r9, r2
	mnegl	r3, r4
	movb	r8, 1(r6)
	bbsc	#21, (r6), b196
	addl2	#13, r5
b196:
	bbcs	#62, 42(r6), b197
	addl2	#24, r5
b197:
	addl2	4(r6), r5
	movl	r8, 5(r6)
	bbcs	#3, r7, b198
	addl2	#12, r5
b198:
	addl2	5(r6), r5
	bbcc	#19, 23(r6), b199
	addl2	#22, r5
b199:
	movl	r5, @#^xA800
	decl	@#^x8000
	bleq	fin
	brw	loop
fin:	halt
