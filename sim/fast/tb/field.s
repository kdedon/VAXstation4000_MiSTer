; field.s - EXTV, EXTZV, CMPV, CMPZV: literal and computed positions and sizes,
; registers and memory at every byte, results used at once

DAT	= ^x9000

	.org	^x1000
start:	movl	#^x100000, sp
	movl	#DAT, r6
	movl	#1, r7
	movl	#200, r8
f:	mull2	#69069, r7
	incl	r7
	movl	r7, (r6)+
	sobgtr	r8, f
	movl	#4, r10
loop:	movl	#DAT, r6
	movl	#3, r9
	movl	r7, 2(r6)
	cmpzv	#0, #32, 7(r6), #0
	beql	b1
	incl	r7
b1:
	movl	#0, r2
	mull2	#69069, r7
	cmpv	r2, #16, r7, r0
	bneq	b2
	incl	r7
b2:
	addl3	#0, #1, r3
	extv	#31, r3, r5, ^x40(r6)
	addl2	^x40(r6), r7
	movl	#31, r2
	movl	#1, r3
	cmpzv	#21, #6, (r6)[r9], r5
	beql	b3
	incl	r7
b3:
	mull2	#69069, r7
	extzv	#31, #1, r7, r0
	addl2	r0, r7
	bgtr	b4
	xorl2	#^x55, r7
b4:
	movl	#31, r2
	mull2	#69069, r7
	extv	r2, #1, r7, r2
	addl2	r2, r7
	bgtr	b5
	xorl2	#^x55, r7
b5:
	addl3	#10, #10, r3
	extv	#0, r3, 9(r6)[r9], r7
	addl2	r7, r7
	bgtr	b6
	xorl2	#^x55, r7
b6:
	movl	#30, r2
	movl	#1, r3
	mull2	#69069, r7
	extv	r2, r3, r7, r2
	addl2	r2, r7
	bgtr	b7
	xorl2	#^x55, r7
b7:
	extzv	#0, #27, 11(r6)[r9], ^x40(r6)
	addl2	^x40(r6), r7
	movl	#31, r2
	extzv	#44, #17, 7(r6)[r9], r2
	addl2	r2, r7
	bgtr	b8
	xorl2	#^x55, r7
b8:
	addl3	#12, #12, r3
	mull2	#69069, r7
	cmpzv	#0, r3, r7, #0
	bneq	b9
	incl	r7
b9:
	movl	#13, r2
	movl	#5, r3
	mull2	#69069, r7
	extzv	r2, r3, r7, r2
	addl2	r2, r7
	bgtr	b10
	xorl2	#^x55, r7
b10:
	cmpzv	#5, #10, (r6)[r9], r5
	bneq	b11
	incl	r7
b11:
	movl	#5, r2
	extzv	r2, #28, r5, r7
	addl2	r7, r7
	bgtr	b12
	xorl2	#^x55, r7
b12:
	addl3	#7, #7, r3
	cmpzv	#16, r3, r5, #0
	blss	b13
	incl	r7
b13:
	movl	#31, r2
	movl	#1, r3
	movl	r7, 2(r6)
	cmpv	#55, #12, (r6)[r9], #0
	bneq	b14
	incl	r7
b14:
	extv	#31, #1, @#DAT+15, r5
	addl2	r5, r7
	bgtr	b15
	xorl2	#^x55, r7
b15:
	movl	#30, r2
	mull2	#69069, r7
	extv	r2, #1, r7, r5
	addl2	r5, r7
	bgtr	b16
	xorl2	#^x55, r7
b16:
	addl3	#3, #3, r3
	cmpzv	#11, r3, @#DAT+15, r5
	blss	b17
	incl	r7
b17:
	movl	#2, r2
	movl	#18, r3
	mull2	#69069, r7
	extv	r2, r3, r7, r5
	addl2	r5, r7
	bgtr	b18
	xorl2	#^x55, r7
b18:
	extv	#31, #1, r1, ^x40(r6)
	addl2	^x40(r6), r7
	movl	#17, r2
	extv	#44, #24, @#DAT+11, r5
	addl2	r5, r7
	bgtr	b19
	xorl2	#^x55, r7
b19:
	addl3	#5, #6, r3
	extv	#11, r3, r5, ^x40(r6)
	addl2	^x40(r6), r7
	movl	#23, r2
	movl	#5, r3
	mull2	#69069, r7
	extzv	r2, r3, r7, r7
	addl2	r7, r7
	bgtr	b20
	xorl2	#^x55, r7
b20:
	cmpv	#10, #20, 8(r6), r0
	blssu	b21
	incl	r7
b21:
	movl	#31, r2
	mull2	#69069, r7
	cmpzv	r2, #1, r7, (r6)
	blssu	b22
	incl	r7
b22:
	addl3	#16, #16, r3
	extzv	#0, r3, r5, r5
	addl2	r5, r7
	bgtr	b23
	xorl2	#^x55, r7
b23:
	movl	#26, r2
	movl	#3, r3
	addl3	#2, r6, r11
	extzv	#26, #8, (r11), r7
	addl2	r7, r7
	bgtr	b24
	xorl2	#^x55, r7
b24:
	extv	#22, #5, r1, r0
	addl2	r0, r7
	bgtr	b25
	xorl2	#^x55, r7
b25:
	movl	#23, r2
	mull2	#69069, r7
	cmpzv	r2, #2, r7, r5
	bgtru	b26
	incl	r7
b26:
	addl3	#7, #7, r3
	movl	r7, 2(r6)
	extv	#8, r3, (r6)[r9], ^x40(r6)
	addl2	^x40(r6), r7
	movl	#31, r2
	movl	#1, r3
	mull2	#69069, r7
	cmpv	r2, r3, r7, #0
	bneq	b27
	incl	r7
b27:
	extzv	#20, #11, 12(r6)[r9], r5
	addl2	r5, r7
	bgtr	b28
	xorl2	#^x55, r7
b28:
	movl	#18, r2
	extzv	#33, #24, (r6)[r9], r2
	addl2	r2, r7
	bgtr	b29
	xorl2	#^x55, r7
b29:
	addl3	#10, #11, r3
	mull2	#69069, r7
	cmpv	#0, r3, r7, (r6)
	beql	b30
	incl	r7
b30:
	movl	#0, r2
	movl	#29, r3
	extzv	r2, r3, r5, r2
	addl2	r2, r7
	bgtr	b31
	xorl2	#^x55, r7
b31:
	extzv	#0, #31, 7(r6)[r9], r0
	addl2	r0, r7
	bgtr	b32
	xorl2	#^x55, r7
b32:
	movl	#31, r2
	mull2	#69069, r7
	extzv	r2, #1, r7, r5
	addl2	r5, r7
	bgtr	b33
	xorl2	#^x55, r7
b33:
	addl3	#4, #5, r3
	mull2	#69069, r7
	cmpzv	#0, r3, r7, r5
	bgtru	b34
	incl	r7
b34:
	movl	#1, r2
	movl	#32, r3
	extv	#0, #9, 4(r6), ^x40(r6)
	addl2	^x40(r6), r7
	addl3	#13, r6, r11
	movl	r7, 7(r6)
	cmpv	#0, #28, (r11), (r6)
	bneq	b35
	incl	r7
b35:
	movl	#18, r2
	mull2	#69069, r7
	cmpv	r2, #14, r7, r5
	blss	b36
	incl	r7
b36:
	addl3	#1, #2, r3
	addl3	#15, r6, r11
	cmpv	#18, r3, (r11), (r6)
	beql	b37
	incl	r7
b37:
	movl	#0, r2
	movl	#5, r3
	cmpzv	r2, r3, r5, r5
	blss	b38
	incl	r7
b38:
	extzv	#21, #2, r1, r7
	addl2	r7, r7
	bgtr	b39
	xorl2	#^x55, r7
b39:
	movl	#0, r2
	movl	r7, 2(r6)
	cmpv	#56, #5, @#DAT+4, r0
	bneq	b40
	incl	r7
b40:
	addl3	#3, #4, r3
	extzv	#0, r3, r1, r7
	addl2	r7, r7
	bgtr	b41
	xorl2	#^x55, r7
b41:
	movl	#0, r2
	movl	#26, r3
	extzv	r2, r3, r5, r0
	addl2	r0, r7
	bgtr	b42
	xorl2	#^x55, r7
b42:
	cmpv	#20, #8, @#DAT+11, #0
	blssu	b43
	incl	r7
b43:
	movl	#31, r2
	mull2	#69069, r7
	extv	r2, #1, r7, ^x40(r6)
	addl2	^x40(r6), r7
	addl3	#0, #1, r3
	mull2	#69069, r7
	extzv	#31, r3, r7, r5
	addl2	r5, r7
	bgtr	b44
	xorl2	#^x55, r7
b44:
	movl	#0, r2
	movl	#22, r3
	cmpv	#15, #17, 1(r6), (r6)
	blssu	b45
	incl	r7
b45:
	mull2	#69069, r7
	cmpv	#29, #4, r7, (r6)
	blss	b46
	incl	r7
b46:
	movl	#0, r2
	extzv	r2, #6, r1, r0
	addl2	r0, r7
	bgtr	b47
	xorl2	#^x55, r7
b47:
	addl3	#0, #1, r3
	extzv	#31, r3, 11(r6)[r9], r5
	addl2	r5, r7
	bgtr	b48
	xorl2	#^x55, r7
b48:
	movl	#18, r2
	movl	#14, r3
	mull2	#69069, r7
	extzv	r2, r3, r7, ^x40(r6)
	addl2	^x40(r6), r7
	extzv	#11, #3, 3(r6), r0
	addl2	r0, r7
	bgtr	b49
	xorl2	#^x55, r7
b49:
	movl	#0, r2
	extzv	#54, #16, 11(r6), r2
	addl2	r2, r7
	bgtr	b50
	xorl2	#^x55, r7
b50:
	addl3	#4, #4, r3
	mull2	#69069, r7
	cmpzv	#20, r3, r7, r0
	blssu	b51
	incl	r7
b51:
	movl	#23, r2
	movl	#8, r3
	extzv	r2, r3, r5, ^x40(r6)
	addl2	^x40(r6), r7
	movl	r7, 0(r6)
	extv	#31, #1, 1(r6)[r9], r2
	addl2	r2, r7
	bgtr	b52
	xorl2	#^x55, r7
b52:
	movl	#0, r2
	extv	r2, #30, r1, r0
	addl2	r0, r7
	bgtr	b53
	xorl2	#^x55, r7
b53:
	addl3	#5, #6, r3
	extzv	#18, r3, r5, r7
	addl2	r7, r7
	bgtr	b54
	xorl2	#^x55, r7
b54:
	movl	#0, r2
	movl	#15, r3
	extzv	#39, #6, @#DAT+12, r5
	addl2	r5, r7
	bgtr	b55
	xorl2	#^x55, r7
b55:
	extv	#4, #6, (r6)[r9], r7
	addl2	r7, r7
	bgtr	b56
	xorl2	#^x55, r7
b56:
	movl	#2, r2
	extzv	r2, #31, r1, r0
	addl2	r0, r7
	bgtr	b57
	xorl2	#^x55, r7
b57:
	addl3	#1, #2, r3
	cmpv	#0, r3, 3(r6), r0
	bneq	b58
	incl	r7
b58:
	movl	#31, r2
	movl	#1, r3
	extzv	r2, r3, r1, r5
	addl2	r5, r7
	bgtr	b59
	xorl2	#^x55, r7
b59:
	mull2	#69069, r7
	extzv	#16, #15, r7, r7
	addl2	r7, r7
	bgtr	b60
	xorl2	#^x55, r7
b60:
	movl	#31, r2
	extzv	#40, #4, 7(r6), r0
	addl2	r0, r7
	bgtr	b61
	xorl2	#^x55, r7
b61:
	addl3	#0, #1, r3
	cmpzv	#31, r3, r1, r5
	bneq	b62
	incl	r7
b62:
	movl	#0, r2
	movl	#20, r3
	cmpv	r2, r3, r1, r0
	bgtru	b63
	incl	r7
b63:
	extzv	#19, #2, 8(r6)[r9], r2
	addl2	r2, r7
	bgtr	b64
	xorl2	#^x55, r7
b64:
	movl	#5, r2
	mull2	#69069, r7
	extzv	r2, #8, r7, r5
	addl2	r5, r7
	bgtr	b65
	xorl2	#^x55, r7
b65:
	addl3	#16, #16, r3
	cmpzv	#0, r3, r5, #0
	blssu	b66
	incl	r7
b66:
	movl	#0, r2
	movl	#27, r3
	addl3	#12, r6, r11
	movl	r7, 2(r6)
	extv	#0, #10, (r11), ^x40(r6)
	addl2	^x40(r6), r7
	extzv	#0, #4, r1, r2
	addl2	r2, r7
	bgtr	b67
	xorl2	#^x55, r7
b67:
	movl	#24, r2
	mull2	#69069, r7
	extzv	r2, #2, r7, r0
	addl2	r0, r7
	bgtr	b68
	xorl2	#^x55, r7
b68:
	addl3	#8, #9, r3
	addl3	#2, r6, r11
	extzv	#16, r3, (r11), r7
	addl2	r7, r7
	bgtr	b69
	xorl2	#^x55, r7
b69:
	movl	#0, r2
	movl	#4, r3
	cmpzv	r2, r3, r5, r5
	bneq	b70
	incl	r7
b70:
	movl	r7, 5(r6)
	extv	#14, #5, (r6)[r9], r2
	addl2	r2, r7
	bgtr	b71
	xorl2	#^x55, r7
b71:
	movl	#0, r2
	extzv	#55, #14, 4(r6)[r9], r0
	addl2	r0, r7
	bgtr	b72
	xorl2	#^x55, r7
b72:
	addl3	#0, #1, r3
	extv	#31, r3, r1, r0
	addl2	r0, r7
	bgtr	b73
	xorl2	#^x55, r7
b73:
	movl	#10, r2
	movl	#16, r3
	mull2	#69069, r7
	cmpv	r2, r3, r7, #0
	blssu	b74
	incl	r7
b74:
	cmpv	#0, #3, @#DAT+15, (r6)
	bneq	b75
	incl	r7
b75:
	movl	#31, r2
	mull2	#69069, r7
	extzv	r2, #1, r7, r0
	addl2	r0, r7
	bgtr	b76
	xorl2	#^x55, r7
b76:
	addl3	#16, #16, r3
	extv	#0, r3, r1, r2
	addl2	r2, r7
	bgtr	b77
	xorl2	#^x55, r7
b77:
	movl	#15, r2
	movl	#13, r3
	extzv	#50, #4, (r6)[r9], r7
	addl2	r7, r7
	bgtr	b78
	xorl2	#^x55, r7
b78:
	addl3	#15, r6, r11
	extv	#20, #11, (r11), ^x40(r6)
	addl2	^x40(r6), r7
	movl	#0, r2
	extzv	r2, #7, r5, r5
	addl2	r5, r7
	bgtr	b79
	xorl2	#^x55, r7
b79:
	addl3	#4, #5, r3
	addl3	#15, r6, r11
	movl	r7, 6(r6)
	extzv	#20, r3, (r11), r5
	addl2	r5, r7
	bgtr	b80
	xorl2	#^x55, r7
b80:
	movl	#9, r2
	movl	#24, r3
	mull2	#69069, r7
	cmpzv	r2, r3, r7, r0
	beql	b81
	incl	r7
b81:
	extv	#0, #23, r1, r2
	addl2	r2, r7
	bgtr	b82
	xorl2	#^x55, r7
b82:
	movl	#0, r2
	extzv	#26, #16, @#DAT+9, ^x40(r6)
	addl2	^x40(r6), r7
	addl3	#9, #9, r3
	extzv	#7, r3, r1, r5
	addl2	r5, r7
	bgtr	b83
	xorl2	#^x55, r7
b83:
	movl	#31, r2
	movl	#1, r3
	mull2	#69069, r7
	extzv	r2, r3, r7, r5
	addl2	r5, r7
	bgtr	b84
	xorl2	#^x55, r7
b84:
	extv	#31, #1, @#DAT+6, r2
	addl2	r2, r7
	bgtr	b85
	xorl2	#^x55, r7
b85:
	movl	#0, r2
	extv	r2, #27, r5, r0
	addl2	r0, r7
	bgtr	b86
	xorl2	#^x55, r7
b86:
	addl3	#0, #1, r3
	extzv	#31, r3, r1, ^x40(r6)
	addl2	^x40(r6), r7
	movl	#19, r2
	movl	#5, r3
	cmpzv	#53, #1, (r6)[r9], r0
	blss	b87
	incl	r7
b87:
	mull2	#69069, r7
	extv	#31, #1, r7, r7
	addl2	r7, r7
	bgtr	b88
	xorl2	#^x55, r7
b88:
	movl	#3, r2
	mull2	#69069, r7
	extv	r2, #5, r7, r2
	addl2	r2, r7
	bgtr	b89
	xorl2	#^x55, r7
b89:
	addl3	#0, #1, r3
	extzv	#31, r3, (r6)[r9], r7
	addl2	r7, r7
	bgtr	b90
	xorl2	#^x55, r7
b90:
	movl	#7, r2
	movl	#5, r3
	mull2	#69069, r7
	extzv	r2, r3, r7, ^x40(r6)
	addl2	^x40(r6), r7
	extzv	#31, #2, 11(r6), r0
	addl2	r0, r7
	bgtr	b91
	xorl2	#^x55, r7
b91:
	movl	#13, r2
	movl	r7, 7(r6)
	extzv	#51, #18, (r6)[r9], r5
	addl2	r5, r7
	bgtr	b92
	xorl2	#^x55, r7
b92:
	addl3	#0, #1, r3
	extzv	#31, r3, r1, r5
	addl2	r5, r7
	bgtr	b93
	xorl2	#^x55, r7
b93:
	movl	#4, r2
	movl	#1, r3
	mull2	#69069, r7
	extv	r2, r3, r7, r5
	addl2	r5, r7
	bgtr	b94
	xorl2	#^x55, r7
b94:
	extv	#21, #3, 15(r6), ^x40(r6)
	addl2	^x40(r6), r7
	movl	#18, r2
	mull2	#69069, r7
	extzv	r2, #14, r7, ^x40(r6)
	addl2	^x40(r6), r7
	addl3	#4, #4, r3
	mull2	#69069, r7
	cmpv	#14, r3, r7, #0
	blssu	b95
	incl	r7
b95:
	movl	#30, r2
	movl	#1, r3
	extv	#57, #12, 7(r6), r0
	addl2	r0, r7
	bgtr	b96
	xorl2	#^x55, r7
b96:
	extzv	#0, #2, @#DAT+0, ^x40(r6)
	addl2	^x40(r6), r7
	movl	#0, r2
	cmpv	r2, #14, r5, (r6)
	blss	b97
	incl	r7
b97:
	addl3	#4, #5, r3
	cmpv	#17, r3, (r6)[r9], (r6)
	bgtru	b98
	incl	r7
b98:
	movl	#0, r2
	movl	#27, r3
	cmpv	r2, r3, r1, (r6)
	bneq	b99
	incl	r7
b99:
	extzv	#31, #1, r5, r5
	addl2	r5, r7
	bgtr	b100
	xorl2	#^x55, r7
b100:
	movl	#13, r2
	extzv	#60, #12, (r6)[r9], r2
	addl2	r2, r7
	bgtr	b101
	xorl2	#^x55, r7
b101:
	addl3	#1, #2, r3
	mull2	#69069, r7
	extzv	#10, r3, r7, r7
	addl2	r7, r7
	bgtr	b102
	xorl2	#^x55, r7
b102:
	movl	#31, r2
	movl	#1, r3
	mull2	#69069, r7
	cmpv	r2, r3, r7, (r6)
	beql	b103
	incl	r7
b103:
	movl	r7, 0(r6)
	cmpzv	#8, #8, @#DAT+2, #0
	blssu	b104
	incl	r7
b104:
	movl	#31, r2
	mull2	#69069, r7
	cmpv	r2, #1, r7, r0
	blssu	b105
	incl	r7
b105:
	addl3	#3, #4, r3
	extv	#0, r3, r1, r2
	addl2	r2, r7
	bgtr	b106
	xorl2	#^x55, r7
b106:
	movl	#30, r2
	movl	#1, r3
	extv	#1, #24, 8(r6), r5
	addl2	r5, r7
	bgtr	b107
	xorl2	#^x55, r7
b107:
	mull2	#69069, r7
	extzv	#0, #1, r7, r0
	addl2	r0, r7
	bgtr	b108
	xorl2	#^x55, r7
b108:
	movl	#14, r2
	cmpv	r2, #2, r5, #0
	bneq	b109
	incl	r7
b109:
	addl3	#4, #4, r3
	extv	#19, r3, @#DAT+3, ^x40(r6)
	addl2	^x40(r6), r7
	movl	#24, r2
	movl	#5, r3
	cmpzv	r2, r3, r5, #0
	bneq	b110
	incl	r7
b110:
	extzv	#0, #20, 11(r6)[r9], r0
	addl2	r0, r7
	bgtr	b111
	xorl2	#^x55, r7
b111:
	movl	#4, r2
	cmpv	#7, #24, 14(r6), #0
	blss	b112
	incl	r7
b112:
	extzv	#0, #0, r7, r0
	addl2	r0, r7
	bgtr	b113
	xorl2	#^x55, r7
b113:
	extv	#0, #0, r7, r0
	addl2	r0, r7
	bgtr	b114
	xorl2	#^x55, r7
b114:
	movl	#^x7fffffff, r1
	movl	#-1, r5
	decl	r10
	bleq	done
	jmp	loop
done:	halt
