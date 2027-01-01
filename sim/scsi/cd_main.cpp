// Main's CD module (support/dec) for the benches: its files and its HPS bus.
//   cdm_mount: a disc by its path, "" ejects; the size the core is told, 0 if it is none
//   cdm_get, cdm_put: block, answered or to answer; cdm_request: 1 read, 2 write
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include "user_io.h"
#include "file_io.h"
#include "spi.h"
#include "support/dec/dec_cd.h"

uint8_t cdm_block[16384];
static fileTYPE image;

fileTYPE::fileTYPE() { memset((void *)this, 0, sizeof(*this)); }
fileTYPE::~fileTYPE() {}
int fileTYPE::opened() { return filp != 0; }
int FileOpen(fileTYPE *f, const char *name, char) {
	if (!(f->filp = fopen(name, "r"))) return 0;
	fseeko(f->filp, 0, SEEK_END);
	f->size = ftello(f->filp);
	rewind(f->filp);
	return 1;
}
int FileClose(fileTYPE *f) { if (f->filp) fclose(f->filp); f->filp = 0; return 1; }
int FileExists(const char *name, int) { return !access(name, F_OK); }
int FileSeek(fileTYPE *f, __off64_t o, int w) { return f->filp && !fseeko(f->filp, o, w); }
int FileReadAdv(fileTYPE *f, void *p, int n, int) { return fread(p, 1, n, f->filp); }
int FileLoad(const char *name, void *p, int n) {
	FILE *h = fopen(name, "r");
	if (!h) return 0;
	int r = fread(p, 1, n, h);
	fclose(h);
	return r;
}
const char *getFullPath(const char *name) { return name; }
int  user_io_get_width() { return 1; }
void diskled_on() {}
void EnableIO() {}
void DisableIO() {}
uint16_t fpga_spi(uint16_t) { return 0; }
void spi_block_read(uint8_t *a, int, int n) { memcpy(a, cdm_block, n); }
void spi_block_write(const uint8_t *a, int, int n) { memcpy(cdm_block, a, n); }

uint64_t cdm_mount(const char *path) {
	FileClose(&image);
	dec_cd_close();
	image.size = 0;
	if (!*path || !FileOpen(&image, path, 0) || !dec_cd_mount(path, &image)) return 0;
	return image.size;
}
void cdm_request(int op, uint32_t lba, int sz) {
	if (dec_cd_service(op, lba, sz, 0)) return;
	memset(cdm_block, 0, sz);                      // the image itself
	if (op == 1 && FileSeek(&image, (__off64_t)lba * 512, SEEK_SET)) FileReadAdv(&image, cdm_block, sz, 0);
}
