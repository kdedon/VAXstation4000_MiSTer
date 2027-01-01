// vid_size: sizes in pixels only where 1280 x 1024 fits, ratios everywhere else.
#include "Vvid_size.h"
#include <cstdio>
int main() {
	Vvid_size d; int n = 0, bad = 0;
	const int out[][2] = {{1920,1080},{1920,1200},{2560,1440},{2048,1536},{1280,1024},{1280,720},{1366,768},{1279,1200},{1920,1023},{0,0}};
	for (auto &o : out) for (int ar = 0; ar < 4; ar++) for (int nrm = 0; nrm < 2; nrm++) {
		d.ar = ar; d.normal = nrm; d.hdmi_width = o[0]; d.hdmi_height = o[1]; d.eval();
		int x = 5, y = 4;
		if (ar) { x = ar - 1; y = 0; }
		else if (!nrm && o[0] >= 1280 && o[1] >= 1024) { x = 4096 + 1280; y = 4096 + 1024; }
		n++;
		if (d.arx != x || d.ary != y) { bad++; printf("FAIL %dx%d ar %d normal %d: %d %d\n", o[0], o[1], ar, nrm, d.arx, d.ary); }
	}
	printf("size: %d cases, %d wrong, %s\n", n, bad, bad || n != 80 ? "FAIL" : "PASS");
	return bad || n != 80;
}
